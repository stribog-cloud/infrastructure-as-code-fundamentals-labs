#!/usr/bin/env bash
# Usage: ./check.sh           The unit 6 practice check. Run it in this folder after
#        ./check.sh --hint N  the practice task is applied. --hint 1, 2 or 3 prints that
#                             (one at a time; the same text is in HINTS.md).
# Read-only: it creates and changes nothing (it only reads outputs, state and plans, and
# asks the VMs). Prints PASS or FAIL for each check, a "hint:" line under each FAIL,
# then RESULT. The practice task: add one more machine, jump, from the module, with
# 2048 MiB of memory (a second module block in main.tf: not a copy of the VM blocks),
# and add a module output hostname that the root module prints as the output
# jump_hostname. Apply it.
set -uo pipefail
cd "$(dirname "$0")"        # lab_key and the OpenTofu state live in this folder

if [ "${1:-}" = "--hint" ]; then
  case "${2:-}" in
    1) cat <<'EOF'
The check wants a second module call, a module output hostname, a root output,
and a VM with 2048 MiB.
EOF
      ;;
    2) cat <<'EOF'
Copy the module "web" block, drop the for_each, change the name and the memory;
outputs go in modules/vm/outputs.tf and the root outputs.tf.
EOF
      ;;
    3) cat <<'EOF'
name = "${var.name}-jump", hostname = "jump", memory_mib = 2048; the module
output hostname returns the hostname input; run tofu init first, because a new
module call needs it.
EOF
      ;;
    *) echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2 ;;
  esac
  exit 0
fi
fail=0

check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" >/dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}

# the libvirt name: the prefix mod, then the name of the machine
jump_name=mod-jump
jump_ip() {
  virsh -c qemu:///system domifaddr "$jump_name" --source lease |
    awk '/ipv4/ {sub("/.*","",$4); print $4; exit}'
}
# exit code 0: the code and the VMs agree, nothing to do
code_says_so() { tofu plan -detailed-exitcode -no-color >/dev/null; }
# web and jump
module_calls_vm() {
  [ "$(grep -cE '^[[:space:]]*source[[:space:]]*=[[:space:]]*"\./modules/vm"' \
    main.tf)" -ge 2 ]
}
root_has_no_vm_blocks() {
  ! grep -qE '^resource "libvirt_(domain|volume|cloudinit_disk)"' *.tf
}
module_has_no_provider() {
  ! grep -qE '^[[:space:]]*provider[[:space:]]+"' modules/vm/*.tf
}
jump_in_state() { [ "$(tofu state list | grep -c '^module\.jump\.libvirt_')" -eq 4 ]; }
# KiB
jump_memory() {
  [ "$(virsh -c qemu:///system dominfo "$jump_name" |
    awk '/^Max memory/ {print $3}')" -eq 2097152 ]
}
hostname_output() { grep -qE '^output "hostname"' modules/vm/outputs.tf; }
root_prints_it() { [ "$(tofu output -raw jump_hostname)" = jump ]; }
jump_answers() {
  local ip; ip=$(jump_ip); [ -n "$ip" ] || return 1
  # LAB SHORTCUT: no host-key check, no known_hosts file (as in vm.sh); never for real.
  [ "$(ssh -i lab_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10 \
    -o ConnectionAttempts=60 "learner@$ip" hostname)" = jump ]
}
web_untouched() {
  [ "$(tofu output -json web_ips | jq -c 'keys')" = '["web-1","web-2"]' ]
}

check "main.tf: module \"web\" and module \"jump\" both use ./modules/vm" \
  "tested: main.tf has two module blocks with source ./modules/vm; read main.tf" \
  module_calls_vm
check "the root module has no VM, disk or cloud-init blocks of its own" \
  "tested: no libvirt_domain, _volume or _cloudinit_disk resource in the root *.tf" \
  root_has_no_vm_blocks
check "modules/vm has no provider block" \
  "tested: no provider block in modules/vm/*.tf; read the files in modules/vm" \
  module_has_no_provider
check "modules/vm/outputs.tf: an output called hostname" \
  "tested: modules/vm/outputs.tf has an output named hostname; read that file" \
  hostname_output
check "state: jump is built by the module (4 objects)" \
  "tested: 4 objects under module.jump in the state; run tofu state list" \
  jump_in_state
check "jump: 2048 MiB of memory" \
  "tested: virsh -c qemu:///system dominfo mod-jump: max memory 2097152 KiB" \
  jump_memory
check "jump: answers over ssh, and its hostname is jump" \
  "tested: ssh to mod-jump prints its hostname; virsh domifaddr gives the address" \
  jump_answers
check "tofu output jump_hostname prints jump" \
  "tested: tofu output -raw jump_hostname prints jump; read outputs.tf in the root" \
  root_prints_it
check "web-1 and web-2 are still the two web servers" \
  "tested: tofu output web_ips has exactly web-1 and web-2; read main.tf" \
  web_untouched
check "tofu plan: No changes (the code and the VMs agree)" \
  "tested: tofu plan -detailed-exitcode exits 0; run tofu plan, read what is left" \
  code_says_so

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
