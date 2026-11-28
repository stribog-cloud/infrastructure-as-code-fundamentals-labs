#!/usr/bin/env bash
# Usage: ./verify.sh   Checks the whole fleet, however many VMs it has: the names and
# addresses come from tofu output web_ips. First where the state is (in the store, under
# this unit's key) and that the code and the VMs agree (no drift), then that every VM
# started from the golden image and is a proper clone of it (its own machine ID and host
# key), then Ansible's view of every VM, every page from the outside, then every VM by
# name from inside the first one. Run it after ansible-playbook has run on the web
# servers: the pages come from the Ansible role.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
# defines vm(): ssh to a VM, by name (vm web-3 <command>) or by $ip
source ./vm.sh
# the store's keys, for tofu and the store scripts (never printed)
[ -f store/.env ] && source store/.env
fail=0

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

ips_json=$(tofu output -json web_ips) || {
  echo "FAIL  tofu output web_ips (run tofu apply first)"
  echo "RESULT: FAIL"
  exit 1
}
names=$(echo "$ips_json" | jq -r 'keys[]')
count=$(echo "$names" | grep -c .)
echo "Fleet: $count VMs: $(echo $names)"
addr() { echo "$ips_json" | jq -r --arg n "$1" '.[$n]'; }

# The state: .terraform/terraform.tfstate is not the state, it records which backend
# init set up, and its settings.
backend() { jq -r "$1" .terraform/terraform.tfstate; }
backend_is_s3() {
  [ "$(backend .backend.type)" = s3 ] &&
    echo "backend s3, bucket $(backend .backend.config.bucket)," \
      "key $(backend .backend.config.key)"
}
store_has_it() { store/ls.sh | grep -E " $(backend .backend.config.key)\$"; }
no_local_state() {
  [ ! -s terraform.tfstate ] && echo "no terraform.tfstate with content in this folder"
}
# golden-net: the prefix is golden
prefix=$(tofu output -raw network_name); prefix=${prefix%-net}
all_running() {
  local n
  for n in $names; do
    [ "$(virsh -c qemu:///system domstate "$prefix-$n")" = running ] || return 1
  done
  echo "all $count VMs running"
}
# exit 0: no changes
no_drift() {
  tofu plan -detailed-exitcode -no-color > /dev/null &&
    echo "the code, the state and the VMs agree"
}
check "state: kept in the store (the S3 backend)"     backend_is_s3
check "state: the store lists the state object"       store_has_it
check "state: no local state file in use"             no_local_state
check "virsh: every VM is running"                    all_running
check "tofu plan: no changes (no drift)"              no_drift

# The golden image: every VM disk is a thin layer on top of it (its backing file), and
# the image is a standalone file.
backing_of() {
  virsh -c qemu:///system vol-dumpxml "$prefix-$1-disk.qcow2" --pool default |
    sed -n '/<backingStore>/,/<\/backingStore>/s|.*<path>\(.*\)</path>.*|\1|p'
}
# the image under the first VM's disk; every other disk must match
image=$(backing_of "$(echo "$names" | head -n 1)")
image_is_golden() {
  [[ "$(basename "$image")" == golden-ubuntu-*.qcow2 ]] && [ -r "$image" ] &&
    echo "$image"
}
image_standalone() {
  qemu-img info -U "$image" | grep -q 'file format: qcow2' &&
    ! qemu-img info -U "$image" | grep -q 'backing file' &&
    echo "qcow2, no backing file of its own"
}
disks_on_image() {
  local n
  for n in $names; do [ "$(backing_of "$n")" = "$image" ] ||
    { echo "$n: backing file $(backing_of "$n")"; return 1; }; done
  echo "all $count VM disks start from $(basename "$image")"
}
check "the image under the disks is a golden image"  image_is_golden
check "the golden image is one standalone file"       image_standalone
check "virsh: every VM disk starts from the image"    disks_on_image

# Ansible: the inventory lists every VM, every VM answers, and a dry run of the playbook
# has nothing left to change.
inventory_matches() {
  [ "$(grep -E '^[a-z0-9-]+ ansible_host=' ansible/inventory.ini |
    cut -d' ' -f1 | sort)" = "$names" ] && echo "same $count names as tofu output"
}
pongs() {
  [ "$(cd ansible && ansible web -i inventory.ini -m ansible.builtin.ping |
    grep -c pong)" -eq "$count" ] && echo "${count}x pong"
}
dry_run_clean() {
  out=$(cd ansible && ansible-playbook -i inventory.ini site.yml --check 2>&1) ||
    { echo "$out" | tail -n 5; return 1; }
  [ "$(echo "$out" | grep -c 'changed=0 .*failed=0')" -eq "$count" ] &&
    echo "all $count VMs: changed=0, failed=0"
}
check "ansible inventory lists every VM in web_ips"   inventory_matches
check "ansible ping: every VM answers pong"           pongs
check "ansible-playbook --check: nothing to change"   dry_run_clean

for n in $names; do
  # The VM boots before ssh answers: retry for up to 4 minutes.
  for _ in $(seq 48); do vm "$n" true 2>/dev/null && break; sleep 5; done
  check "$n: cloud-init finished"                  vm "$n" cloud-init status --wait
  check "$n: nginx is installed and enabled" \
    vm "$n" 'dpkg-query -W nginx && systemctl is-enabled nginx'
  check "$n: the build user packer is gone" \
    vm "$n" '! id packer 2>/dev/null && echo "no user packer"'
  check "$n: page says hello (from outside)" \
    bash -c "curl -fs http://$(addr "$n") | grep -o 'Hello from $n'"
done

# Clones of one image, but each its own machine: cloud-init clean in the image made
# every VM create a new machine ID and new ssh host keys on its first boot.
all_differ() { # all_differ <label> <command run on every VM>
  local n v vals=""
  for n in $names; do v=$(vm "$n" "$2") || return 1; vals+="$v"$'\n'; done
  [ "$(printf '%s' "$vals" | sort -u | grep -c .)" -eq "$count" ] &&
    echo "$count VMs, $count different $1"
}
check "every VM has its own machine ID" \
  all_differ "machine IDs" 'cat /etc/machine-id'
check "every VM has its own ssh host key" \
  all_differ "host keys" \
    'ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub | cut -d" " -f2'

# From inside the first VM: every other VM, by name. The host itself cannot resolve
# these names.
first=$(echo "$names" | head -n 1)
# resolves_to <name> <address>
resolves_to() { vm "$first" getent hosts "$1" | grep "^$2 "; }
for n in $names; do
  [ "$n" = "$first" ] && continue
  check "$first: $n resolves to its address"     resolves_to "$n" "$(addr "$n")"
  check "$first: ping $n by name"                vm "$first" ping -c 2 -W 2 "$n"
  check "$first: $n's page, by name"             vm "$first" curl -fs "http://$n"
done
check "$first: reaches the internet (NAT)" \
  vm "$first" curl -sI --max-time 15 --retry 2 --retry-all-errors \
    https://cloud-images.ubuntu.com

[ "$fail" -eq 0 ] ||
  echo "Something failed? TROUBLESHOOTING.md in the labs repo (section 5: no internet)."
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
