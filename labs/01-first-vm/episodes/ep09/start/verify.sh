#!/usr/bin/env bash
# Usage: ./verify.sh <vm-ip>   Checks the VM from the outside.
set -uo pipefail
ip="${1:?usage: verify.sh <vm-ip>}"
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

# The VM boots before ssh answers: retry for up to 4 minutes.
for _ in $(seq 48); do vm true 2>/dev/null && break; sleep 5; done

check "cloud-init finished" vm cloud-init status --wait
check "nginx is active"     vm systemctl is-active nginx
check "web page says hello" \
  bash -c "curl -fs http://$ip | grep -o 'Hello from the first VM'"
check "the VM reaches the internet (NAT)" \
  vm curl -sI --max-time 15 --retry 2 --retry-all-errors \
    https://cloud-images.ubuntu.com

[ "$fail" -eq 0 ] ||
  echo "Something failed? TROUBLESHOOTING.md in the labs repo (section 5: no internet)."
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
