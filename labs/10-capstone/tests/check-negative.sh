#!/usr/bin/env bash
# Usage: tests/check-negative.sh   Proves that ./check.sh can fail and can pass. Run it in
# the unit's folder on a machine with libvirt, after the lab is applied as the practice
# starts (the "untouched" lab). It builds and changes VMs: it is a test of the lab, not
# something a learner runs. Three proofs, all printed with check.sh's own output:
#   1. the untouched lab: exit 1, and exactly the labels in solutions/<unit>/untouched.expect FAIL;
#   2. each wrong solution (solutions/<unit>/wrong/<name>.patch, run by <name>.run, the
#      expected labels in <name>.expect): exactly those labels FAIL;
#   3. the shipped solution: exit 0, no FAIL, RESULT: PASS.
# Every FAIL line is followed by a "hint:" line, and ./check.sh --hint 1, 2, 3 each print text.
# solutions/<unit>/negative.sh defines neg_baseline (bring the lab to the untouched, applied
# state) and neg_solve (apply the shipped solution, as its README says).
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
name=$(basename "$unit")
sol="$unit/../../solutions/$name"
cd "$unit" || exit 1
# shellcheck disable=SC1091
source "$sol/negative.sh"
ntmp=$(mktemp -d /tmp/neg.XXXXXX); trap 'rm -rf "$ntmp"' EXIT
bad=0
note() { echo "NEG  $*"; }

labels_ok() { # labels_ok <output file> <expect file>: the FAIL labels are exactly the listed ones
  local out=$1 exp=$2 f p ok=0
  while IFS= read -r f; do
    grep -qFf <(grep -v '^$' "$exp") <<<"$f" || { note "unexpected FAIL: $f"; ok=1; }
  done < <(grep '^FAIL  ' "$out")
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    grep '^FAIL  ' "$out" | grep -qF -- "$p" || { note "expected FAIL missing: $p"; ok=1; }
  done < "$exp"
  return $ok
}
hints_ok() { # every FAIL has a hint line under it
  awk '/^FAIL  /{if(w)exit 1; w=1; next} /^hint: /{w=0; next} END{exit w}' "$1"
}
run_check() { ./check.sh > "$1" 2>&1; echo $?; }

neg_baseline
echo "=== 1. untouched lab"
rc=$(run_check $ntmp/neg-untouched.txt); cat $ntmp/neg-untouched.txt
[ "$rc" -eq 1 ] || { note "exit code $rc, expected 1"; bad=1; }
labels_ok $ntmp/neg-untouched.txt "$sol/untouched.expect" || bad=1
hints_ok $ntmp/neg-untouched.txt || { note "a FAIL has no hint line"; bad=1; }
# ./check.sh --hint N prints the N-th section of solutions/<unit>/HINTS.md (the hints are in
# check.sh itself, so that it works in an empty folder): the same words, wrapped differently.
for n in 1 2 3; do
  want=$(awk -v n=$n '$0 == "## Hint " n {p=1; next} /^## /{p=0} p && NF' "$sol/HINTS.md" |
    tr '\n' ' ' | sed 's/ *$//')
  got=$(./check.sh --hint $n 2>&1 | sed "s/^hint $n: //" | tr '\n' ' ' | sed 's/ *$//')
  [ -n "$got" ] && [ "$want" = "$got" ] || { note "hint $n differs from HINTS.md"; bad=1; }
done

for patch in "$sol"/wrong/*.patch; do
  [ -e "$patch" ] || continue
  w=$(basename "$patch" .patch)
  echo "=== 2. wrong solution: $w"
  neg_baseline
  patch -p1 -s < "$patch" || { note "patch $w does not apply"; bad=1; continue; }
  [ ! -f "$sol/wrong/$w.run" ] || (set -e; source "$sol/wrong/$w.run")
  rc=$(run_check "$ntmp/neg-$w.txt"); cat "$ntmp/neg-$w.txt"
  [ "$rc" -eq 1 ] || { note "$w: exit code $rc, expected 1"; bad=1; }
  labels_ok "$ntmp/neg-$w.txt" "$sol/wrong/$w.expect" || bad=1
  hints_ok "$ntmp/neg-$w.txt" || { note "$w: a FAIL has no hint line"; bad=1; }
  patch -R -p1 -s < "$patch" || { note "cannot undo $w"; bad=1; }
done

echo "=== 3. the shipped solution"
neg_baseline
neg_solve
rc=$(run_check $ntmp/neg-solution.txt); cat $ntmp/neg-solution.txt
[ "$rc" -eq 0 ] || { note "exit code $rc, expected 0"; bad=1; }
! grep -q '^FAIL  ' $ntmp/neg-solution.txt || { note "a FAIL under the solution"; bad=1; }
grep -qx 'RESULT: PASS' $ntmp/neg-solution.txt || { note "no RESULT: PASS"; bad=1; }

if [ "$bad" -eq 0 ]; then echo "NEGATIVE: PASS"; else echo "NEGATIVE: FAIL"; exit 1; fi
