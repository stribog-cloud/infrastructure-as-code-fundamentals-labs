#!/usr/bin/env bash
# Usage: ./verify.sh   Checks both environments, dev and prod, whatever their settings
# are: every value is read from the environment's own tofu output (web_ips, settings),
# then compared with what libvirt, the store and the VMs really have. First the state
# (each environment has its own object in the store, and the code agrees with the VMs),
# then the settings (every VM has the memory and CPUs the settings say, the networks
# differ), then every VM and its page. Run it after both environments are applied.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, envs/ and store/ live in this folder
# defines vm(): ssh to a VM, by environment and name (vm dev web-1 <command>)
source ./vm.sh
# the store's keys, for tofu and the store scripts (never printed)
[ -f store/.env ] && source store/.env
fail=0
virsh() { command virsh -c qemu:///system "$@"; }

check() { # check <label> <command...>
  # cloud-init status --wait prints dots while it waits: drop them (one very long line)
  local label=$1; shift
  if out=$("$@" 2>&1); then
    out=${out#"${out%%[!.]*}"}
    echo "PASS  $label"
    [ -n "$out" ] && echo "      $out"
  else
    echo "FAIL  $label"; echo "      $out"; fail=1
  fi
}

envs="dev prod"
for e in $envs; do
  tofu -chdir=envs/$e output -json settings > /dev/null 2>&1 || {
    echo "FAIL  tofu output in envs/$e (apply the environment first)"
    echo "RESULT: FAIL"
    exit 1
  }
done
settings() { tofu -chdir=envs/$1 output -json settings | jq -r "$2"; }
ips() { tofu -chdir=envs/$1 output -json web_ips; }
echo "dev: $(settings dev '.web | length') VMs," \
  "prod: $(settings prod '.web | length') VMs"

# The state: each environment has its own object in the store, under its own key; no
# local state file is in use.
key_of() { jq -r .backend.config.key envs/$1/.terraform/terraform.tfstate; }
own_object() {
  store/ls.sh | grep -qE " $(key_of "$1")\$" && echo "key $(key_of "$1")"
}
different_keys() {
  [ "$(key_of dev)" != "$(key_of prod)" ] && echo "$(key_of dev) and $(key_of prod)"
}
# (.terraform/terraform.tfstate is not the state: it records which backend init set up,
# so that folder is skipped)
no_local_state() {
  [ -z "$(find envs -path '*/.terraform' -prune -o -name terraform.tfstate \
    -size +0 -print)" ] && echo "no terraform.tfstate with content under envs/"
}
# exit 0: no changes
no_drift() {
  tofu -chdir=envs/$1 plan -detailed-exitcode -no-color > /dev/null &&
    echo "the code, the state and the VMs agree"
}
for e in $envs; do
  check "$e: its state is an object in the store"       own_object $e
  check "$e: tofu plan: no changes (no drift)"          no_drift $e
done
check "dev and prod keep their state under different keys"   different_keys
check "no local state file in use"                           no_local_state

# The settings: what libvirt really has is what tofu says it asked for.
net_address() { virsh net-dumpxml "$1" | sed -n "s|.*<ip address='\([^']*\)'.*|\1|p"; }
# the network's host address is the first address of the environment's subnet
net_matches() {
  local want; want=$(settings "$1" .subnet | sed 's|\.0/24$|.1|')
  [ "$(net_address "$1-net")" = "$want" ] && echo "$1-net has address $want"
}
different_subnets() {
  [ "$(settings dev .subnet)" != "$(settings prod .subnet)" ] &&
    [ "$(net_address dev-net)" != "$(net_address prod-net)" ] &&
    echo "$(net_address dev-net) and $(net_address prod-net)"
}
sized() { # every VM of the environment has the memory and CPUs of its settings
  local e=$1 n mem cpu wm wc
  wm=$(settings "$e" .memory_mib); wc=$(settings "$e" .vcpu)
  for n in $(settings "$e" '.web[]'); do
    mem=$(virsh dominfo "$e-$n" | awk '/Max memory/ {print int($3 / 1024)}')
    cpu=$(virsh dominfo "$e-$n" | awk '/CPU\(s\)/ {print $2}')
    [ "$mem" = "$wm" ] && [ "$cpu" = "$wc" ] ||
      { echo "$e-$n: $mem MiB, $cpu vCPUs (wanted $wm MiB, $wc vCPUs)"; return 1; }
  done
  echo "every $e VM has $wm MiB and $wc vCPUs"
}
running() {
  local n
  for n in $(settings "$1" '.web[]'); do
    [ "$(virsh domstate "$1-$n")" = running ] ||
      { echo "$1-$n is not running"; return 1; }
  done
  echo "all $1 VMs running: $(virsh list --name | grep "^$1-" | tr '\n' ' ')"
}
# the VMs libvirt knows with the prefix are exactly the ones in the settings
only_its_own() {
  local have want; have=$(virsh list --all --name | grep "^$1-" | sort)
  want=$(settings "$1" '.web[]' | sed "s|^|$1-|" | sort)
  [ "$have" = "$want" ] && echo "$(echo "$have" | tr '\n' ' ')"
}
for e in $envs; do
  check "$e: the VMs libvirt has are the VMs of its settings"   only_its_own $e
  check "$e: every VM is running"                                running $e
  check "$e: the network follows its subnet"                     net_matches $e
  check "$e: every VM has the memory and CPUs of its settings"   sized $e
done
check "dev and prod use different subnets"                         different_subnets

# Every VM: cloud-init finishes (it installs nginx; the VM boots before ssh answers:
# retry for up to 4 minutes), and the page says its own name and its environment, from
# outside.
for e in $envs; do
  for n in $(settings $e '.web[]'); do
    for _ in $(seq 48); do vm $e "$n" true 2>/dev/null && break; sleep 5; done
    check "$e-$n: cloud-init finished"        vm $e "$n" cloud-init status --wait
    check "$e-$n: nginx is installed and enabled" \
      vm $e "$n" 'dpkg-query -W nginx && systemctl is-enabled nginx'
    check "$e-$n: page says hello (from outside)" \
      bash -c "curl -fs http://$(ips $e | jq -r --arg n "$n" '.[$n]') \
        | grep -o 'Hello from $n in $e'"
  done
done

[ "$fail" -eq 0 ] ||
  echo "Something failed? TROUBLESHOOTING.md in the labs repo (section 5: no internet)."
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
