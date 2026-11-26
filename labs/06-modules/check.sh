#!/usr/bin/env bash
# Usage: ./check.sh   The unit 6 practice check. Run it in this folder after the practice task is applied.
# Read-only: it creates and changes nothing (it only reads outputs, state and plans, and asks the VMs). Prints PASS or FAIL for each check, then RESULT.
# The practice task: add one more machine, jump, from the module, with 2048 MiB of memory (a second module block
# in main.tf: not a copy of the VM blocks), and add a module output hostname that the root module prints as the
# output jump_hostname. Apply it.
set -uo pipefail
cd "$(dirname "$0")"        # lab_key and the OpenTofu state live in this folder
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "$out" | head -n 3 | sed 's/^/      /'; fail=1; fi
}

jump_name=mod-jump          # the libvirt name: the prefix mod, then the name of the machine
jump_ip() { virsh -c qemu:///system domifaddr "$jump_name" --source lease | awk '/ipv4/ {sub("/.*","",$4); print $4; exit}'; }
code_says_so() { tofu plan -detailed-exitcode -no-color >/dev/null; }    # exit code 0: the code and the VMs agree, nothing to do
module_calls_vm() { [ "$(grep -cE '^[[:space:]]*source[[:space:]]*=[[:space:]]*"\./modules/vm"' main.tf)" -ge 2 ]; }   # web and jump
root_has_no_vm_blocks() { ! grep -qE '^resource "libvirt_(domain|volume|cloudinit_disk)"' *.tf; }
module_has_no_provider() { ! grep -qE '^[[:space:]]*provider[[:space:]]+"' modules/vm/*.tf; }
jump_in_state() { [ "$(tofu state list | grep -c '^module\.jump\.libvirt_')" -eq 4 ]; }
jump_memory() { [ "$(virsh -c qemu:///system dominfo "$jump_name" | awk '/^Max memory/ {print $3}')" -eq 2097152 ]; }   # KiB
hostname_output() { grep -qE '^output "hostname"' modules/vm/outputs.tf; }
root_prints_it() { [ "$(tofu output -raw jump_hostname)" = jump ]; }
jump_answers() {
  local ip; ip=$(jump_ip); [ -n "$ip" ] || return 1
  [ "$(ssh -i lab_key -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10 -o ConnectionAttempts=60 "learner@$ip" hostname)" = jump ]
}
web_untouched() { [ "$(tofu output -json web_ips | jq -c 'keys')" = '["web-1","web-2"]' ]; }

check "main.tf: module \"web\" and module \"jump\" both use ./modules/vm"   module_calls_vm
check "the root module has no VM, disk or cloud-init blocks of its own"     root_has_no_vm_blocks
check "modules/vm has no provider block"                                    module_has_no_provider
check "modules/vm/outputs.tf: an output called hostname"                    hostname_output
check "state: jump is built by the module (4 objects)"                      jump_in_state
check "jump: 2048 MiB of memory"                                            jump_memory
check "jump: answers over ssh, and its hostname is jump"                    jump_answers
check "tofu output jump_hostname prints jump"                               root_prints_it
check "web-1 and web-2 are still the two web servers"                       web_untouched
check "tofu plan: No changes (the code and the VMs agree)"                  code_says_so

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
