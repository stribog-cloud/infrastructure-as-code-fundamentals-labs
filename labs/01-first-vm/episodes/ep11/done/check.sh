#!/usr/bin/env bash
# Usage: ./check.sh [--hint N]   The unit 1 practice check. Run it in your lab folder
# after `tofu apply`. Read-only: it creates and changes nothing. One line PASS or FAIL
# per check, a "hint:" line under every FAIL (what was tested and where to look, never
# the answer), then RESULT. ./check.sh --hint 1 (or 2, 3) prints a hint of the ladder:
# open the next one only after you have tried for a while. The practice task: the VM's
# memory is 1536 MiB, set in variables.tf, and a new output vm_memory_mib shows it.
set -uo pipefail
cd "$(dirname "$0")"        # lab_key and the OpenTofu state live in this folder

hints=(
  "The check reads the VM's memory from libvirt and a new output from OpenTofu;
both must match what you changed."
  "The memory is the variable memory_mib in variables.tf; outputs live in outputs.tf;
apply, then read with tofu output."
  "Change the default to 1536. Add an output block named vm_memory_mib whose value is
the domain's memory."
)
if [ "${1:-}" = "--hint" ]; then
  n="${2:-}"
  case "$n" in
    1 | 2 | 3)
      h=${hints[$((n - 1))]}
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
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip
# A VM that was just applied or restarted needs a minute: wait for ssh, then cloud-init.
ip=$(tofu output -raw vm_ip 2> /dev/null) || ip=""
if [ -n "$ip" ]; then
  for _ in $(seq 48); do vm true 2> /dev/null && break; sleep 5; done
  vm cloud-init status --wait > /dev/null 2>&1
fi
v="virsh -c qemu:///system"
max_memory() {
  [ "$($v dominfo first-vm-web | awk '/^Max memory:/ {print $3}')" = 1572864 ]
}
default_is_1536() {
  awk '/variable "memory_mib"/ {f=1} f && /default/ {print $3; exit}' variables.tf |
    grep -qx 1536
}
output_is_1536() { [ "$(tofu output -raw vm_memory_mib)" = 1536 ]; }
no_changes() {
  tofu plan -detailed-exitcode -lock=false -input=false -no-color
  [ $? -eq 0 ]
}
page_answers() {
  local page
  page=$(curl -fs --max-time 10 "http://$(tofu output -raw vm_ip)") || return 1
  grep -q 'Hello from the first VM' <<< "$page"
}

check "VM first-vm-web is running" \
  "virsh -c qemu:///system domstate first-vm-web; run tofu apply if the VM is missing" \
  bash -c "$v domstate first-vm-web | grep -q running"
check "libvirt's maximum memory is 1572864 KiB" \
  "virsh -c qemu:///system dominfo first-vm-web shows Max memory; memory_mib sets it" \
  max_memory
check "the default of memory_mib in variables.tf is 1536" \
  "variables.tf: the default of the variable memory_mib, as the file says it" \
  default_is_1536
check "tofu output vm_memory_mib prints 1536" \
  "outputs.tf holds the outputs; tofu output -raw vm_memory_mib prints the value" \
  output_is_1536
check "tofu plan finds nothing to change" \
  "tofu plan: the files and the real VM must agree; did you run tofu apply?" \
  no_changes
check "tofu fmt -check passes" \
  "tofu fmt lists the files whose layout it would change" \
  tofu fmt -check
check "the web page answers" \
  "curl the address from tofu output -raw vm_ip; the VM may still be starting" \
  page_answers

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
