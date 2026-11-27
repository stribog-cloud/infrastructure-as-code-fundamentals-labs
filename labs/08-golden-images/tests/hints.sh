#!/usr/bin/env bash
# Usage: tests/hints.sh   check.sh carries its three hints itself (it must work in an
# empty folder, without the solutions folder). This proves that ./check.sh --hint N prints
# the same text as the N-th "## Hint N" section of solutions/<unit>/HINTS.md, ignoring
# line breaks. Prints PASS or FAIL for each hint, then RESULT. Read-only.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
f=$unit/../../solutions/$(basename "$unit")/HINTS.md
fail=0
squeeze() { tr '\n' ' ' | tr -s ' ' | sed 's/^ //; s/ $//'; }
for n in 1 2 3; do
  want=$(awk -v n="$n" '$0 == "## Hint " n {p=1; next} /^## /{p=0} p' "$f" | squeeze)
  got=$("$unit/check.sh" --hint "$n" | sed "1s/^hint $n: //" | squeeze)
  if [ -n "$want" ] && [ "$want" = "$got" ]; then echo "PASS  hint $n is the text of HINTS.md"
  else echo "FAIL  hint $n differs from HINTS.md"; fail=1; fi
done
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
