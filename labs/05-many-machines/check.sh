#!/usr/bin/env bash
# Usage: ./check.sh   The unit 5 practice check. Run it in this folder after the
# practice task is applied. Read-only: it creates and changes nothing (it only reads
# outputs, plans, and asks the VMs). Prints PASS or FAIL for each check, then RESULT.
# The practice task: change the fleet to three VMs named app-1, app-2 and app-3, through
# the variable only (its default, or a .tfvars file; main.tf stays as it is), and change
# the validation rule so that it refuses a fourth. Apply it, make a new inventory, and
# run the playbook so that every VM serves its page.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder
source ./vm.sh              # defines vm(): ssh to a VM, by name
fail=0
# plans are saved here to be read, never applied; removed on exit
plan_file=$(mktemp)
trap 'rm -f "$plan_file"' EXIT

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "$out" | head -n 3 | sed 's/^/      /'; fail=1; fi
}

want='["app-1","app-2","app-3"]'
fleet_is_app() { [ "$(tofu output -json web_ips | jq -c 'keys')" = "$want" ]; }
# exit code 0: the code and the VMs agree, nothing to do
code_says_app() { tofu plan -detailed-exitcode -no-color >/dev/null; }
page_ok() {
  curl -fs "http://$(tofu output -json web_ips | jq -r --arg n "$1" '.[$n]')" |
    grep -q "Hello from $1"
}
fourth_refused() {
  local out
  out=$(tofu plan -no-color -var 'web=["app-1","app-2","app-3","app-4"]' 2>&1) &&
    return 1
  echo "$out" | grep -q 'Invalid value for variable'
}
# Plan the fleet without app-2, and read the plan: every change must be a delete, of
# app-2's objects only.
only_app_2_goes() {
  tofu plan -no-color -out="$plan_file" -var 'web=["app-1","app-3"]' >/dev/null ||
    return 1
  tofu show -json "$plan_file" | jq -e '
    [.resource_changes[] |
      select(.change.actions != ["no-op"] and .change.actions != ["read"])] as $c
    | ($c | length) == 4
      and all($c[];
        .change.actions == ["delete"] and
          (.address | contains("[\"app-2\"]")))' >/dev/null
}

check "tofu output web_ips: the fleet is app-1, app-2, app-3"     fleet_is_app
check "tofu plan: No changes (the variable says app-1 to app-3)"   code_says_app
for n in app-1 app-2 app-3; do
  check "$n: answers over ssh by name (vm $n)"                     vm "$n" true
  check "$n: page says Hello from $n"                              page_ok "$n"
done
check "a fourth VM is refused by the validation rule"              fourth_refused
check "without app-2: only app-2's 4 objects would be destroyed"   only_app_2_goes

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
