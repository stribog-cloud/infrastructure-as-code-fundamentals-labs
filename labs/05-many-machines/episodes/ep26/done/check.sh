#!/usr/bin/env bash
# Usage: ./check.sh [--hint N]   The unit 5 practice check. Run it in your lab folder
# after the practice task is applied. Read-only: it creates and changes nothing (it
# reads outputs, plans without applying, and asks the VMs). One line PASS or FAIL per
# check, a "hint:" line under every FAIL (what was tested and where to look, never the
# answer), then RESULT. ./check.sh --hint 1 (or 2, 3) prints a hint of the ladder: open
# the next one only after you have tried for a while.
# The practice task: change the fleet to three VMs named app-1, app-2 and app-3, through
# the variable only (its default, or a .tfvars file; main.tf stays as it is), lower the
# limit to three, add a second rule, on the variable memory_mib, that refuses a value
# outside 512 to 4096, apply it, make a new inventory, and run the playbook so that
# every VM serves its page.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key and the OpenTofu state live in this folder

hints=(
  "The check wants three machines named app-1 to app-3, a limit of three, and a rule
that refuses a memory outside 512 to 4096."
  "The web variable in variables.tf already has a validation block; the new rule is a
validation block of the same shape in the memory_mib variable."
  "The second rule has the shape of the first one: a condition that compares a value
with numbers (here the variable memory_mib, in its own validation block), and an
error_message that says what is wrong."
)
if [ "${1:-}" = "--hint" ]; then
  n="${2:-}"
  case "$n" in
    1 | 2 | 3) h=${hints[$((n - 1))]}
      echo "hint $n: ${h//$'\n'/ }" | fold -s -w 80 | sed 's/ *$//'; exit 0 ;;
  esac
  echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2
fi

source ./vm.sh              # defines vm(): ssh to a VM, by name
fail=0
# plans are saved here to be read, never applied; removed on exit
plan_file=$(mktemp)
trap 'rm -f "$plan_file"' EXIT
tp="tofu plan -no-color -lock=false -input=false"

check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" > /dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}

want='["app-1","app-2","app-3"]'
fleet_is_app() { [ "$(tofu output -json web_ips | jq -c 'keys')" = "$want" ]; }
# exit code 0: the code and the VMs agree, nothing to do
code_says_app() { $tp -detailed-exitcode; }
page_ok() {
  curl -fs --max-time 10 \
    "http://$(tofu output -json web_ips | jq -r --arg n "$1" '.[$n]')" |
    grep -q "Hello from $1"
}
# refused <names>: plan with these names stops at the validation rules
refused() {
  local out
  out=$($tp -var "web=$1" 2>&1) && return 1
  echo "$out" | grep -q 'Invalid value for variable'
}
fourth_refused() { refused '["app-1","app-2","app-3","app-4"]'; }
memory_refused() {
  local out
  out=$($tp -var memory_mib=8192 2>&1) && return 1
  echo "$out" | grep -q 'Invalid value for variable'
}
# Plan the fleet without app-2, and read the plan: every change must be a delete, of
# app-2's objects only.
only_app_2_goes() {
  $tp -out="$plan_file" -var 'web=["app-1","app-3"]' > /dev/null || return 1
  tofu show -json "$plan_file" | jq -e '
    [.resource_changes[] |
      select(.change.actions != ["no-op"] and .change.actions != ["read"])] as $c
    | ($c | length) == 4
      and all($c[];
        .change.actions == ["delete"] and
          (.address | contains("[\"app-2\"]")))' > /dev/null
}

check "tofu output web_ips: the fleet is app-1, app-2, app-3" \
  "tofu output -json web_ips lists the names; the variable web sets them" \
  fleet_is_app
check "tofu plan: No changes (the variable says app-1 to app-3)" \
  "tofu plan: the code and the VMs must agree; apply, then read the last line" \
  code_says_app
for n in app-1 app-2 app-3; do
  check "$n: answers over ssh by name (vm $n)" \
    "source vm.sh, then vm $n true; the name must be in tofu output web_ips" \
    vm "$n" true
  check "$n: page says Hello from $n" \
    "the page comes from the playbook: new inventory, then ansible-playbook" \
    page_ok "$n"
done
check "a fourth VM is refused by the validation rule" \
  "plan with four app- names: the rule on the number of names must stop it" \
  fourth_refused
check "without app-2: only app-2's 4 objects would be destroyed" \
  "plan with web=[app-1,app-3]: the fleet must be keyed by name; main.tf unchanged" \
  only_app_2_goes
check "a memory of 8192 MiB is refused by a second rule (512 to 4096)" \
  "plan with -var memory_mib=8192: a validation block on memory_mib must stop it" \
  memory_refused

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
