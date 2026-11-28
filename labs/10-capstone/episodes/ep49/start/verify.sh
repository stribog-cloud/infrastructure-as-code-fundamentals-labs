#!/usr/bin/env bash
# Usage: ./verify.sh   Checks the whole capstone, inside out: where the state is and
# that the code and the machines agree, that every disk starts from the golden image,
# which machine is on which network, that each machine runs only what its role switched
# on, and every machine by name from the load balancer. ./check.sh is the final
# assessment. Run it after ansible-playbook has run.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
source ./vm.sh              # defines vm(): ssh to a machine, by name (vm db <command>)
# the store's keys, for tofu and the store scripts (never printed)
[ -f store/.env ] && source store/.env
fail=0

check() { # check <label> <command...>
  # cloud-init status --wait prints dots while it waits: drop them (one very long line)
  local label=$1; shift
  if out=$("$@" 2>&1); then out=${out#"${out%%[!.]*}"}; echo "PASS  $label"
  [ -n "$out" ] && echo "$out" | sed 's/^/      /'
  else echo "FAIL  $label"; echo "$out" | sed 's/^/      /'; fail=1; fi
}

ips_json=$(tofu output -json ips) ||
  { echo "FAIL  tofu output ips (run tofu apply first)"; echo "RESULT: FAIL"; exit 1; }
names=$(echo "$ips_json" | jq -r 'keys[]')
webs=$(tofu output -json web_ips | jq -r 'keys[]')
count=$(echo "$names" | grep -c .)
echo "Machines: $count: $(echo $names)"
addr() { echo "$ips_json" | jq -r --arg n "$1" '.[$n]'; }
# cap-back: the prefix is cap
prefix=$(tofu output -raw back_network); prefix=${prefix%-back}
virsh() { command virsh -c qemu:///system "$@"; }

# The state: in the store, under this unit's key, and no drift.
backend() { jq -r "$1" .terraform/terraform.tfstate; }
backend_is_s3() {
  [ "$(backend .backend.type)" = s3 ] &&
    echo "backend s3, bucket $(backend .backend.config.bucket)," \
      "key $(backend .backend.config.key)"
}
store_has_it() { store/ls.sh | grep -E " $(backend .backend.config.key)\$"; }
all_running() {
  local n
  for n in $names; do [ "$(virsh domstate "$prefix-$n")" = running ] ||
    { echo "$n: $(virsh domstate "$prefix-$n")"; return 1; }; done
  echo "all $count VMs running"
}
no_drift() {
  tofu plan -detailed-exitcode -no-color > /dev/null &&
    echo "the code, the state and the VMs agree"
}
check "state: kept in the store (the S3 backend)"     backend_is_s3
check "state: the store lists the state object"       store_has_it
check "virsh: every VM is running"                    all_running
check "tofu plan: no changes (no drift)"              no_drift

# The networks: front has NAT, back has no forward (isolated).
check "virsh: $prefix-front is a NAT network" \
  bash -c "[ \"\$(virsh -c qemu:///system net-dumpxml $prefix-front \
    | grep -o \"<forward mode='nat'\")\" ] && echo nat"
check "virsh: $prefix-back is isolated (no forward)" \
  bash -c "! virsh -c qemu:///system net-dumpxml $prefix-back \
    | grep -q '<forward' && echo 'no forward'"

# Which machine is on which network: the networks of its cards, in order.
cards() {
  virsh domiflist "$prefix-$1" | awk 'NR > 2 && NF { print $3 }' | tr '\n' ' ' |
    sed 's/ $//'
}
# on_networks <name> <expected networks>
on_networks() { [ "$(cards "$1")" = "$2" ] && echo "$2"; }
check "lb: two cards, front and back" \
  on_networks lb "$prefix-front $prefix-back"
for n in $webs; do check "$n: back network only"     on_networks "$n" "$prefix-back"
done
check "db: back network only"                         on_networks db "$prefix-back"
check "lb: the reserved front address 10.20.10.10" \
  bash -c "[ '$(addr lb)' = 10.20.10.10 ] && echo 10.20.10.10"
check "db: the reserved back address 10.20.110.20" \
  bash -c "[ '$(addr db)' = 10.20.110.20 ] && echo 10.20.110.20"

# The golden image: every disk is a thin layer on top of it.
backing_of() {
  virsh vol-dumpxml "$prefix-$1-disk.qcow2" --pool default |
    sed -n '/<backingStore>/,/<\/backingStore>/s|.*<path>\(.*\)</path>.*|\1|p'
}
image=$(backing_of lb)
disks_on_image() {
  local n
  [[ "$(basename "$image")" == golden-ubuntu-*.qcow2 ]] ||
    { echo "lb: $image"; return 1; }
  for n in $names; do [ "$(backing_of "$n")" = "$image" ] ||
    { echo "$n: $(backing_of "$n")"; return 1; }; done
  echo "all $count disks start from $(basename "$image")"
}
check "virsh: every disk starts from the golden image" disks_on_image

# Ansible: every machine answers.
pongs() {
  [ "$(cd ansible && ansible all -i inventory.ini -m ansible.builtin.ping |
    grep -c pong)" -eq "$count" ] && echo "${count}x pong"
}
check "ansible ping: every machine answers pong"      pongs

# Each machine runs only what its role switched on (the image has nginx and PostgreSQL
# on every machine, switched off).
for n in $names; do for _ in $(seq 60); do vm "$n" true 2>/dev/null && break; sleep 5
done; done
# e.g. "active inactive"
active() {
  vm "$1" "systemctl is-active nginx postgresql | tr '\n' ' '" | sed 's/ $//'
}
# runs <name> "<nginx> <postgresql>"
runs() { local a; a=$(active "$1"); [ "$a" = "$2" ] && echo "nginx, postgresql: $a"; }
check "lb: nginx on, PostgreSQL off"                  runs lb "active inactive"
for n in $webs; do check "$n: nginx on, PostgreSQL off" runs "$n" "active inactive"
done
check "db: PostgreSQL on, nginx off"                  runs db "inactive active"
# Where PostgreSQL listens (ss: the sockets open for listening): its back address and
# localhost, never every address.
listens() {
  local l; l=$(vm db "ss -ltnH 'sport = :5432'" | awk '{ print $4 }' | tr '\n' ' ')
  echo "$l"
  [[ "$l" == *"10.20.110.20:5432"* ]] && [[ "$l" != *"0.0.0.0:"* ]] &&
    [[ "$l" != *"*:"* ]]
}
check "db: PostgreSQL listens on 10.20.110.20 (and localhost) only" listens

# From inside the load balancer: every machine by name, on the back network's DNS.
for n in $webs db; do
  check "lb: $n resolves to its back address" \
    bash -c "source ./vm.sh; vm lb getent hosts $n | grep '^$(addr "$n") '"
done
for n in $webs; do
  check "lb: $n's page, by name" \
    bash -c "source ./vm.sh; vm lb curl -fs http://$n | grep 'Hello from $n'"
done
check "lb: reaches the internet (front network, NAT)" \
  vm lb curl -sI --max-time 15 --retry 2 --retry-all-errors \
    -o /dev/null -w '%{http_code}\n' https://cloud-images.ubuntu.com

[ "$fail" -eq 0 ] ||
  echo "Something failed? TROUBLESHOOTING.md in the labs repo (section 5: no internet)."
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
