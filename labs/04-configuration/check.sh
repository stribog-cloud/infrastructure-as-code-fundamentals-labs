#!/usr/bin/env bash
# Usage: ./check.sh   The unit 4 practice check. Run it in this folder after the second role is written.
# Read-only: it creates and changes nothing (the playbook runs with --check). Prints PASS or FAIL for each check, then RESULT.
# The practice task: a second role named tmux. It installs the package tmux and puts a config file
# /etc/tmux.conf on both VMs, with the VM's own name in it. site.yml runs it, and a second run changes nothing.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "      $out" | head -n 3; fail=1; fi
}
has_role() { [ -s ansible/roles/tmux/tasks/main.yml ] && grep -qE '^ *- +tmux *(#.*)?$' ansible/site.yml; }
# Dry run: the playbook changes nothing on the VMs. Both VMs must report changed=0 and failed=0.
dry_run_clean() {
  local out; out=$(cd ansible && ansible-playbook -i inventory.ini site.yml --check 2>&1) || { echo "$out" | tail -n 5; return 1; }
  [ "$(echo "$out" | grep -c 'changed=0 .*failed=0')" = 2 ]
}
tmux_installed() { vm dpkg -s tmux | grep -q '^Status: install ok installed'; }   # run on a VM
conf_has_name()  { vm grep -q "$1" /etc/tmux.conf; }                               # run on a VM: $1 is the VM's name

check "role tmux exists and site.yml runs it"                has_role
if [ ! -s ansible/inventory.ini ]; then
  echo "FAIL  ansible/inventory.ini exists (tofu output -raw ansible_inventory > ansible/inventory.ini)"; fail=1
else
  check "ansible-playbook --check: both VMs changed=0"       dry_run_clean
fi
for n in 1 2; do
  ip=$(tofu output -raw "web_${n}_ip" 2>/dev/null) || ip=""
  if [ -z "$ip" ]; then echo "FAIL  web-$n's address is in the outputs (run tofu apply first)"; fail=1; continue; fi
  check "web-$n: tmux is installed"                          tmux_installed
  check "web-$n: /etc/tmux.conf has the VM's name"           conf_has_name "web-$n"
  check "web-$n: nginx still serves its own page"            bash -c "curl -fs http://$ip | grep -q 'Hello from web-$n'"
done

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
