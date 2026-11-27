#!/usr/bin/env bash
# Usage: tests/long-lines.sh [WIDTH]   Every line of a file the learner sees on screen is
# at most WIDTH columns (default 88: the width of the course terminal, style guide
# S-06). Checked: .tf, .tftpl, .hcl, .pkrtpl, .yaml, .yml, .j2, .fill, .example and .sh files of
# labs/, solutions/ and setup/. Not checked: tests/ (maintainer tools), spec.env and
# expected.txt (captured tool output), README and other prose (rendered, not catted).
# One kind of line is exempt: a git module source (source = "git::https://..."). An HCL
# string cannot be split over two lines, and the address of a repository has no spaces.
# Static: no tofu, no libvirt. Prints every long line, then RESULT.
set -o pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
width=${1:-88}
cd "$repo" || exit 1
n=0
while IFS= read -r f; do
  while IFS=: read -r line len; do
    echo "FAIL  $f:$line is $len columns (max $width)"; n=$((n + 1))
  done < <(awk -v w="$width" 'length($0) > w && $0 !~ /^ *source *= *"git::/ \
    {print FNR ":" length($0)}' "$f")
done < <(git ls-files labs solutions setup 2> /dev/null | grep -E \
  '\.(tf|tftpl|hcl|pkrtpl|yaml|yml|j2|fill|sh|example)$' |
  grep -vE '(^|/)tests/|/error/|/negative\.sh$')
if [ "$n" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL ($n long lines)"; exit 1; fi
