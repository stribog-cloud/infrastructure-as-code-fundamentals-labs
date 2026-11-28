#!/usr/bin/env bash
# Usage: tests/cloud-init-header.sh   Every cloud-init file of the labs (cloud-init*.yaml,
# start sets, finished sets and solutions; not the planned errors in error/) begins with
# the line "#cloud-config", which cloud-init needs to read the file at all, and, where
# python3 has its yaml module, every such file without template marks (${ or %{) and
# without TYPE HERE gaps is valid YAML. `tofu validate` checks neither: it only sees a
# file name. Static: no tofu, no libvirt.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo" || exit 1
fail=0
n=0
yaml=0
python3 -c 'import yaml' 2> /dev/null && yaml=1
while IFS= read -r f; do
  n=$((n + 1))
  if [ "$(head -n 1 "$f")" != "#cloud-config" ]; then
    echo "FAIL  $f: the first line is not #cloud-config"; fail=1; continue
  fi
  [ "$yaml" = 1 ] || continue
  grep -qE '\$\{|%\{|TYPE HERE' "$f" && continue
  if ! err=$(python3 -c 'import sys, yaml; yaml.safe_load(open(sys.argv[1]))' "$f" 2>&1); then
    echo "FAIL  $f: not valid YAML: $(echo "$err" | tail -n 1)"; fail=1
  fi
done < <(git ls-files labs solutions | grep -E '(^|/)cloud-init[^/]*\.yaml$' | grep -v '/error/')
[ "$n" -gt 0 ] || { echo "FAIL  no cloud-init file found (pattern broken?)"; fail=1; }
[ "$yaml" = 1 ] || echo "note  python3 has no yaml module: only the first lines were checked"
echo "$n cloud-init files checked"
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
