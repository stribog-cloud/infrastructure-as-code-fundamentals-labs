#!/usr/bin/env bash
# Usage: ./check.sh [--hint N]   The unit 4 practice check. Run it in your lab folder
# after the playbook has run with the new role. Read-only: it creates and changes
# nothing (the playbook runs with --check). One line PASS or FAIL per check, a "hint:"
# line under every FAIL (what was tested and where to look, never the answer), then
# RESULT. ./check.sh --hint 1 (or 2, 3) prints a hint of the ladder: open the next one
# only after you have tried for a while. The practice task: a second role named ncdu.
# It installs the package ncdu and puts a config file /etc/ncdu.conf on both VMs, with
# the VM's own name in it. site.yml runs it, and a second playbook run changes nothing.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder

hints=(
  "The check reads the role folder, site.yml, and each VM: the package, a config file
with the VM's own name, the nginx page. Before a real run, preview it with
ansible-playbook -i inventory.ini site.yml --check --diff: it applies nothing."
  "Look at the nginx role next to it: the apt module installs, the template module
writes a file; the VM's name is inventory_hostname."
  "The role has two tasks. Each is a name: and one module call with its arguments, in
the shape of the nginx role's tasks. The first task installs a package, the second
writes a file from a template. The template's first line is a comment that uses the
variable that holds the VM's own name."
)
if [ "${1:-}" = "--hint" ]; then
  n="${2:-}"
  case "$n" in
    1 | 2 | 3) h=${hints[$((n - 1))]}
      echo "hint $n: ${h//$'\n'/ }" | fold -s -w 86 | sed 's/ *$//'; exit 0 ;;
  esac
  echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2
fi
source ./vm.sh              # defines vm(): ssh to the VM, uses $ip
fail=0

check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" > /dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}
has_role() {
  [ -s ansible/roles/ncdu/tasks/main.yml ] &&
    grep -qE '^ *- +ncdu *(#.*)?$' ansible/site.yml
}
# Dry run: the playbook changes nothing on the VMs. Both VMs must report changed=0 and
# failed=0.
dry_run_clean() {
  local out
  out=$(cd ansible && ansible-playbook -i inventory.ini site.yml --check 2>&1) ||
    return 1
  [ "$(echo "$out" | grep -c 'changed=0 .*failed=0')" = 2 ]
}
# run on a VM
ncdu_installed() { vm dpkg -s ncdu | grep -q '^Status: install ok installed'; }
# run on a VM: $1 is the VM's name
conf_has_name() { vm grep -q "$1" /etc/ncdu.conf; }
page_says() { curl -fs --max-time 10 "http://$1" | grep -q "Hello from $2"; }

check "role ncdu exists and site.yml runs it" \
  "ansible/roles/ncdu/tasks/main.yml must exist; ansible/site.yml lists the role" \
  has_role
if [ ! -s ansible/inventory.ini ]; then
  echo "FAIL  ansible/inventory.ini exists"
  echo "hint: make it again: tofu output -raw ansible_inventory > ansible/inventory.ini"
  fail=1
else
  check "ansible-playbook --check: both VMs changed=0" \
    "run the playbook (from ansible/) until a second run changes nothing" \
    dry_run_clean
fi
for n in 1 2; do
  ip=$(tofu output -raw "web_${n}_ip" 2>/dev/null) || ip=""
  if [ -z "$ip" ]; then
    echo "FAIL  web-$n's address is in the outputs"
    echo "hint: run tofu apply: the VMs must exist"
    fail=1; continue
  fi
  check "web-$n: ncdu is installed" \
    "on the VM: dpkg -s ncdu; did the playbook run with the new role?" \
    ncdu_installed
  check "web-$n: /etc/ncdu.conf has the VM's name" \
    "on the VM: cat /etc/ncdu.conf; the name must be web-$n, not a fixed text" \
    conf_has_name "web-$n"
  check "web-$n: nginx still serves its own page" \
    "curl the VM's address: the nginx role must still work" \
    page_says "$ip" "web-$n"
done

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
