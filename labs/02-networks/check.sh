#!/usr/bin/env bash
# Usage: ./check.sh   The unit 2 practice check. Run it in this folder after `tofu apply`.
# Read-only: it creates and changes nothing. Prints PASS or FAIL for each check, then RESULT.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "      $out" | head -n 3; fail=1; fi
}
page() { vm curl -fs "http://$1" | grep -q "Hello from $1"; }   # run on a VM: fetch another VM's page by name

check "network networks-net is active"  bash -c "virsh -c qemu:///system net-info networks-net | grep -q '^Active: *yes'"
check "networks-web-1 is running"       bash -c "virsh -c qemu:///system domstate networks-web-1 | grep -q running"
check "networks-web-2 is running"       bash -c "virsh -c qemu:///system domstate networks-web-2 | grep -q running"

ip1=$(tofu output -raw web_1_ip 2>/dev/null) || ip1=""
ip2=$(tofu output -raw web_2_ip 2>/dev/null) || ip2=""
if [ -z "$ip1" ] || [ -z "$ip2" ]; then
  echo "FAIL  both VM addresses are in the outputs (run tofu apply first)"; fail=1
else
  ip=$ip1
  check "web-1 reaches web-2 by name (ping)" vm ping -c 2 -W 2 web-2
  check "web-1 gets web-2's page by name"    page web-2
  ip=$ip2
  check "web-2 reaches web-1 by name (ping)" vm ping -c 2 -W 2 web-1
  check "web-2 gets web-1's page by name"    page web-1
fi

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
