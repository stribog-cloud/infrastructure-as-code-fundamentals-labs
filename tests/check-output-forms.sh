#!/usr/bin/env bash
# Usage: tests/check-output-forms.sh   A check script that reads saved tofu output must read it
# the way a learner has it, not the way a test run has it (D75, chained proof break B4). tofu
# prints a refusal inside a box (a "│ " in front of every line), with colour codes, also into a
# pipe as `tofu plan 2>&1 | tee lock.txt` makes it (a learner's lock.txt holds both), and
# plain with -no-color. Unit 7's check.sh reads lock.txt: lock_saved must pass the plain and the boxed refusal, and must still
# refuse a lock on the wrong key and a file that holds no lock at all. Needs no VM, no tofu.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
fix="$repo/tests/fixtures"
script="$repo/labs/07-state/check.sh"
fail=0
tmp=$(mktemp -d /tmp/check-forms.XXXXXX); trap 'rm -rf "$tmp"' EXIT
new_key=practice/terraform.tfstate
eval "$(sed -n '/^lock_saved() {/,/^}/p' "$script")" || { echo "FAIL  no lock_saved in $script"; exit 1; }
try() { # try <label> <want 0|1> <file>
  local label=$1 want=$2 f=$3 got
  ( cd "$tmp" && cp "$f" lock.txt && lock_saved ) >/dev/null 2>&1; got=$?
  if [ "$got" -eq "$want" ]; then echo "ok    $label"; else echo "FAIL  $label: lock_saved exit $got, wanted $want"; fail=1; fi
}
try "plain refusal passes" 0 "$fix/lock-plain.txt"
try "boxed refusal passes" 0 "$fix/lock-boxed.txt"
try "boxed refusal with the colours tofu writes into a pipe passes" 0 "$fix/lock-boxed-colour.txt"
sed 's|tfstate/practice/terraform.tfstate|tfstate/lab/terraform.tfstate|' "$fix/lock-boxed.txt" > "$tmp/wrong-key.txt"
try "a boxed lock on the old key is refused" 1 "$tmp/wrong-key.txt"
printf 'No changes. Your infrastructure matches the configuration.\n' > "$tmp/no-lock.txt"
try "a plan with no lock in it is refused" 1 "$tmp/no-lock.txt"
sed 's/^│ *ID: .*/│ ID: none/' "$fix/lock-boxed.txt" > "$tmp/no-id.txt"
try "a lock with no id is refused" 1 "$tmp/no-id.txt"
# the same file the learner's terminal makes: tee, no terminal, the box (when tofu is installed)
[ "$fail" -eq 0 ] && echo "ALL CHECK-OUTPUT-FORM TESTS PASS"
exit $fail
