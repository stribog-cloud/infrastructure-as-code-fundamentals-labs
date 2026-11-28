#!/usr/bin/env bash
# Usage: ./verify.sh <web-1-ip> <web-2-ip>   Checks Ansible's view of both VMs, both
# pages from the outside, each VM from the inside, then web-1's data disk. Run it after
# the first ansible-playbook run: the pages come from the Ansible role, not from
# cloud-init.
set -uo pipefail
ip1="${1:?usage: verify.sh <web-1-ip> <web-2-ip>}"
ip2="${2:?usage: verify.sh <web-1-ip> <web-2-ip>}"
cd "$(dirname "$0")"        # vm.sh and lab_key live in this folder
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip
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

# Ansible: the inventory lists both VMs, both answer, and a dry run of the playbook has
# nothing left to change. (--check changes nothing on the VMs. The real second run is
# the lesson; this is its read-only version.)
dry_run_clean() {
  out=$(cd ansible && ansible-playbook -i inventory.ini site.yml --check 2>&1) ||
    { echo "$out" | tail -n 5; return 1; }
  [ "$(echo "$out" | grep -c 'changed=0 .*failed=0')" = 2 ] &&
    echo "both VMs: changed=0, failed=0"
}
check "ansible inventory lists web-1 and web-2" \
  bash -c "grep -c '^web-[12] ansible_host=' ansible/inventory.ini \
    | grep -qx 2 && echo ok"
check "ansible ping: both VMs answer pong" \
  bash -c "cd ansible && ansible web -i inventory.ini -m ansible.builtin.ping \
    | grep -c pong | grep -qx 2 && echo 2x pong"
check "ansible-playbook --check: nothing to change"  dry_run_clean

for n in 1 2; do
  ip=$ip1; [ "$n" = 2 ] && ip=$ip2
  # The VM boots before ssh answers: retry for up to 4 minutes.
  for _ in $(seq 48); do vm true 2>/dev/null && break; sleep 5; done
  check "web-$n: cloud-init finished" vm cloud-init status --wait
  check "web-$n: page says hello (from outside)" \
    bash -c "curl -fs http://$ip | grep -o 'Hello from web-$n'"
done

# From inside each VM: the other one, by name. The host itself cannot resolve these
# names.
ip=$ip1
check "web-1: web-2 resolves to its reserved address" vm getent hosts web-2
check "web-1: ping web-2 by name"                     vm ping -c 2 -W 2 web-2
check "web-1: web-2's page, by name"                  vm curl -fs http://web-2
check "web-1: reaches the internet (NAT)" \
  vm curl -sI --max-time 15 --retry 2 --retry-all-errors \
    https://cloud-images.ubuntu.com
ip=$ip2
check "web-2: web-1 resolves to its address"          vm getent hosts web-1
check "web-2: ping web-1 by name"                     vm ping -c 2 -W 2 web-1
check "web-2: web-1's page, by name"                  vm curl -fs http://web-1

# The data disk: a second disk (vdb) on web-1 only, formatted and mounted by cloud-init.
data_mounted() {
  [ "$(vm findmnt -n -o SOURCE /data)" = /dev/vdb ] &&
    echo "/dev/vdb is mounted at /data"
}
data_labelled() {
  vm lsblk -n -o FSTYPE,LABEL /dev/vdb | grep -qx 'ext4 *data' &&
    echo "ext4, label data"
}
data_writable() {
  vm sudo touch /data/.write-test && vm sudo rm /data/.write-test && echo "writable"
}
no_vdb() { ! vm test -b /dev/vdb; }
ip=$ip1
check "web-1: the data disk is mounted at /data"  data_mounted
check "web-1: the data disk is ext4, label data"  data_labelled
check "web-1: /data is writable (with sudo)"      data_writable
ip=$ip2
check "web-2: has no data disk"                   no_vdb

[ "$fail" -eq 0 ] ||
  echo "Something failed? TROUBLESHOOTING.md in the labs repo (section 5: no internet)."
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
