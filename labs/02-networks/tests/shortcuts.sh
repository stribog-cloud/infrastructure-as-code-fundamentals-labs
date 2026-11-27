#!/usr/bin/env bash
# Usage: tests/shortcuts.sh   Every line of this unit that holds a lab shortcut (a habit
# that is fine in a throwaway lab and wrong on real servers) must have a comment that
# starts with "LAB SHORTCUT:" within two lines of it. Prints one PASS or FAIL per file
# and a RESULT. Static: no tofu, no libvirt.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
cd "$unit" || exit 1
fail=0
# the shortcut patterns of the style guide that can appear in a lab file
pat="NOPASSWD|StrictHostKeyChecking|UserKnownHostsFile|host_key_checking"
pat="$pat|ssh-keygen .*-N ''|ssh-keygen .*-N \"\""
files=0
while IFS= read -r f; do
  hits=$(grep -nE "$pat" "$f" | grep -v 'LAB SHORTCUT:' | cut -d: -f1) || true
  [ -z "$hits" ] && continue
  files=$((files + 1)); missing=""
  for n in $hits; do
    lo=$((n > 2 ? n - 2 : 1))
    sed -n "${lo},$((n + 2))p" "$f" | grep -q 'LAB SHORTCUT:' || missing="$missing $n"
  done
  if [ -z "$missing" ]; then echo "PASS  $f: every shortcut is tagged"
  else echo "FAIL  $f: no LAB SHORTCUT: tag near line(s)$missing"; fail=1; fi
done < <(find . -type f \( -name '*.tf' -o -name '*.yaml' -o -name '*.yml' \
  -o -name '*.sh' -o -name '*.tftpl' -o -name '*.md' -o -name '*.fill' -o -name '*.j2' \
  -o -name '*.hcl' -o -name '*.patch' \) \
  -not -path './tests/*' -not -path '*/.terraform/*' -not -path '*/error/*' \
  -not -path './solutions/*' | sort)
[ "$files" -gt 0 ] ||
  { echo "FAIL  no file with a shortcut found (pattern list broken?)"; fail=1; }
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
