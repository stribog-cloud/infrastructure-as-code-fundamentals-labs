#!/usr/bin/env bash
# Usage: ./verify.sh <web-1-ip> <web-2-ip>   Checks both VMs from the outside, then each
# from the inside.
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

[ "$fail" -eq 0 ] ||
  echo "Something failed? TROUBLESHOOTING.md in the labs repo (section 5: no internet)."
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
