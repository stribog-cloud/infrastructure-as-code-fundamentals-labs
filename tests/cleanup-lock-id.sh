#!/usr/bin/env bash
# Usage: tests/cleanup-lock-id.sh   The cleanup.sh of units 7 and 8 releases the lock a killed run left
# behind: it reads the lock's ID from the refusal that `tofu destroy` printed. tofu prints that refusal
# with colour codes and a "│ " box, also into a pipe (the per-unit proof of D75 found cleanup.sh no
# longer found the ID once -no-color was gone). The ID must be read from the plain, the boxed and the
# coloured, boxed form alike. Needs no VM, no tofu.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
fail=0
for unit in 07-state 08-golden-images; do
  snip=$(sed -n '/^    id=\$(sed/,/head -n 1)/p' "$repo/labs/$unit/cleanup.sh")
  [ -n "$snip" ] || { echo "FAIL  $unit: no lock-id line in cleanup.sh"; fail=1; continue; }
  for f in lock-plain lock-boxed lock-boxed-colour; do
    log="$repo/tests/fixtures/$f.txt"; id=""
    eval "$snip"
    if [ "$id" = 95ed9c00-bf12-906b-ca8c-ab9b48dd8f73 ]; then echo "ok    $unit reads the lock id from $f"
    else echo "FAIL  $unit: the id read from $f is '$id'"; fail=1; fi
  done
done
[ "$fail" -eq 0 ] && echo "ALL CLEANUP-LOCK-ID TESTS PASS"
exit $fail
