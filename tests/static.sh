#!/usr/bin/env bash
# Usage: tests/static.sh   Every test that needs no VM, no tofu and no libvirt, in one run:
# each lab's tests (skeleton --static, shortcuts, gitignore, cleanup, hints) and the
# repo's own (README paths, long lines, setup shortcuts, the undo script, the gap-hint
# check against bad gaps, the copies of shared files, the store guards), then gitleaks
# if it is installed. Exits 1 if any fails.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
fail=0
run() { # run <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "ok    $label"; else
    echo "FAIL  $label"; echo "$out" | grep -E "FAIL|rror" | head -8 | sed 's/^/      /'; fail=1; fi
}
for u in "$repo"/labs/[0-9]*; do
  n=$(basename "$u")
  for t in skeleton shortcuts gitignore cleanup hints; do
    [ -f "$u/tests/$t.sh" ] || continue
    a=""; [ "$t" = skeleton ] && a=--static
    run "$n $t" bash "$u/tests/$t.sh" $a
  done
done
for t in readme-paths long-lines gitignore-keys setup-shortcuts host-check-fail-text undo-course-setup \
  gap-hints-negative copies store-guards cloud-init-header catch-up check-output-forms cleanup-lock-id; do
  run "repo $t" bash "$repo/tests/$t.sh"
done
if command -v gitleaks > /dev/null 2>&1; then
  run "repo gitleaks" gitleaks detect --source "$repo" --no-banner --redact
fi
[ "$fail" -eq 0 ] && echo "ALL STATIC TESTS PASS" || echo "SOME STATIC TESTS FAIL"
exit $fail
