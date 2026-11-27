#!/usr/bin/env bash
# Usage: tests/setup-shortcuts.sh   The setup scripts hold lab shortcuts too: a line that
# gives your user the libvirt group (root-equivalent on the computer) or turns off a
# check must have a comment that starts with "LAB SHORTCUT:" within six lines before
# it. The unit tests (tests/shortcuts.sh in each lab) only read the lab folders; this one
# reads setup/. Static: no tofu, no libvirt.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo" || exit 1
fail=0
pat='usermod -aG libvirt|NOPASSWD|StrictHostKeyChecking|UserKnownHostsFile|--no-check-certificate'
hits=0
for f in setup/*.sh; do
  while IFS=: read -r n _; do
    [ -n "$n" ] || continue
    hits=$((hits + 1))
    lo=$((n > 6 ? n - 6 : 1))
    if sed -n "${lo},${n}p" "$f" | grep -q 'LAB SHORTCUT:'; then
      echo "PASS  $f:$n is tagged"
    else echo "FAIL  $f:$n has no LAB SHORTCUT: comment"; fail=1; fi
  done < <(grep -nE "$pat" "$f" | grep -v '^[0-9]*: *#')
done
[ "$hits" -gt 0 ] || { echo "FAIL  no shortcut line found (pattern broken?)"; fail=1; }
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
