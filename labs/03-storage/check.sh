#!/usr/bin/env bash
# Usage: ./check.sh   The unit 3 practice check. Run it in this folder after `tofu apply`.
# Read-only: it creates and changes nothing. Prints PASS or FAIL for each check, then RESULT.
# It expects the proof file /data/proof.txt on web-1: write it yourself first (the lesson shows how, with sync).
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "      $out" | head -n 3; fail=1; fi
}
data_mounted() { [ "$(vm findmnt -n -o SOURCE /data)" = /dev/vdb ]; }       # run on a VM: the data disk is mounted
proof_file()   { [ -n "$(vm cat /data/proof.txt)" ]; }                       # run on a VM: the proof file is there

check "pool storage-data is active"                    bash -c "virsh -c qemu:///system pool-info storage-data | grep -q '^State: *running'"
check "volume storage-web-1-data.qcow2 is in the pool" bash -c "virsh -c qemu:///system vol-info storage-web-1-data.qcow2 --pool storage-data"
check "storage-web-1 is running"                       bash -c "virsh -c qemu:///system domstate storage-web-1 | grep -q running"
check "storage-web-1 has the data disk (vdb)"          bash -c "virsh -c qemu:///system domblklist storage-web-1 | grep -q storage-web-1-data.qcow2"

ip=$(tofu output -raw web_1_ip 2>/dev/null) || ip=""
if [ -z "$ip" ]; then
  echo "FAIL  web-1's address is in the outputs (run tofu apply first)"; fail=1
else
  check "web-1: the data disk is mounted at /data"     data_mounted
  check "web-1: the proof file is on the data disk"    proof_file
fi

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
