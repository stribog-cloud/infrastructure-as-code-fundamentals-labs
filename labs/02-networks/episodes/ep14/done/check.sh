#!/usr/bin/env bash
# Usage: ./check.sh [--hint N]   The unit 2 practice check. Run it in your lab folder
# after `tofu apply`. Read-only: it creates and changes nothing. One line PASS or FAIL
# per check, a "hint:" line under every FAIL (what was tested and where to look, never
# the answer), then RESULT. ./check.sh --hint 1 (or 2, 3) prints a hint of the ladder:
# open the next one only after you have tried for a while. The practice task: a third
# VM, web-3, on the same network, and the output web_3_ip. The three VMs reach each
# other by name.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip

hints=(
  "The check asks web-1 and web-3 to reach each other by name and reads the output
web_3_ip."
  "web-3 is the web-2 block with the names changed; the name comes from local-hostname
in its cloud-init settings; outputs go in outputs.tf. A reservation for web-3 would
replace the network under the running VMs: leave it out."
  "Copy the four web_2 resources and the data source; keep the same network; change
every web-2 to web-3; do not copy the mac line."
)
if [ "${1:-}" = "--hint" ]; then
  n="${2:-}"
  case "$n" in
    1 | 2 | 3) h=${hints[$((n - 1))]}
      echo "hint $n: ${h//$'\n'/ }" | fold -s -w 80 | sed 's/ *$//'; exit 0 ;;
  esac
  echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2
fi

fail=0
check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" > /dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}
v="virsh -c qemu:///system"
# (the output goes into a variable first: grep -q would close the pipe early, and
# pipefail would then report the writer as failed)
running() { local o; o=$($v domstate "$1") && grep -q running <<< "$o"; }
net_active() {
  local o; o=$($v net-info networks-net) && grep -q '^Active: *yes' <<< "$o"
}
# run on a VM: fetch another VM's page by name
page() { local o; o=$(vm curl -fs "http://$1") && grep -q "Hello from $1" <<< "$o"; }
no_changes() {
  tofu plan -detailed-exitcode -lock=false -input=false -no-color
  [ $? -eq 0 ]
}
has_output() {
  local o; o=$(tofu output -raw web_3_ip) && grep -qE '^[0-9]+(\.[0-9]+){3}$' <<< "$o"
}
addr() { tofu output -raw "$1" 2> /dev/null || true; }

# A VM that was just applied needs a minute: wait for ssh, then for cloud-init (nginx).
for o in web_1_ip web_2_ip web_3_ip; do
  ip=$(addr "$o"); [ -n "$ip" ] || continue
  for _ in $(seq 48); do vm true 2> /dev/null && break; sleep 5; done
  vm cloud-init status --wait > /dev/null 2>&1
done

check "network networks-net is active" \
  "virsh -c qemu:///system net-info networks-net; run tofu apply if it is missing" \
  net_active
check "networks-web-1 is running" \
  "virsh -c qemu:///system domstate networks-web-1" running networks-web-1
check "networks-web-2 is running" \
  "virsh -c qemu:///system domstate networks-web-2" running networks-web-2
check "networks-web-3 is running" \
  "virsh -c qemu:///system list --all: is there a networks-web-3? tofu apply" \
  running networks-web-3

ip1=$(addr web_1_ip); ip3=$(addr web_3_ip)
w1="web-1: the output web_1_ip is missing, run tofu apply"
w3="the output web_3_ip is missing: outputs.tf, then tofu apply"
if [ -z "$ip1" ]; then
  for l in "web-1 reaches web-2 by name (ping)" "web-1 gets web-2's page by name" \
    "web-1 reaches web-3 by name (ping)" "web-1 gets web-3's page by name"; do
    echo "FAIL  $l"; echo "hint: $w1"; fail=1
  done
else
  ip=$ip1
  check "web-1 reaches web-2 by name (ping)" \
    "from web-1: ping -c 2 web-2 (source vm.sh, ip=web-1's address)" \
    vm ping -c 2 -W 2 web-2
  check "web-1 gets web-2's page by name" \
    "from web-1: curl http://web-2" page web-2
  check "web-1 reaches web-3 by name (ping)" \
    "from web-1: ping -c 2 web-3; does web-3 tell the network its name?" \
    vm ping -c 2 -W 2 web-3
  check "web-1 gets web-3's page by name" \
    "from web-1: curl http://web-3; is web-3 on the same network?" page web-3
fi
if [ -z "$ip3" ]; then
  for l in "web-3 reaches web-1 by name (ping)" "web-3 gets web-1's page by name"; do
    echo "FAIL  $l"; echo "hint: $w3"; fail=1
  done
else
  ip=$ip3
  check "web-3 reaches web-1 by name (ping)" \
    "from web-3: ping -c 2 web-1; which network is web-3 on?" vm ping -c 2 -W 2 web-1
  check "web-3 gets web-1's page by name" \
    "from web-3: curl http://web-1" page web-1
fi
check "output web_3_ip exists" "$w3" has_output
check "tofu plan finds nothing to change" \
  "tofu plan: the files and the real VMs must agree; did you run tofu apply?" no_changes

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
