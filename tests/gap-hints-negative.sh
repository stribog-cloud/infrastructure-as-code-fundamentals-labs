#!/usr/bin/env bash
# Usage: tests/gap-hints-negative.sh   Proves that tests/gap-hints.py tells a good gap from
# a bad one: a throwaway lab under /tmp with one episode, tried four ways (a gap with a
# hint that keeps the block frame; a gap with no hint line; a gap that holds the block
# header; a gap that holds the closing brace). Only the first may pass. Static.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d /tmp/gaphints.XXXXXX); trap 'rm -rf "$tmp"' EXIT
fail=0
try() { # try <label> <expect 0|1> <start main.tf> <answer>
  local u="$tmp/$1"
  mkdir -p "$u/episodes/ep01/start" "$u/episodes/ep01/answers"
  printf '%s' "$3" > "$u/episodes/ep01/start/main.tf"
  printf '#-- gap 1\n%s' "$4" > "$u/episodes/ep01/answers/main.tf.fill"
  python3 -I "$repo/tests/gap-hints.py" "$u" > "$u.out" 2>&1
  local rc=$?
  if { [ "$2" = 0 ] && [ $rc -eq 0 ]; } || { [ "$2" = 1 ] && [ $rc -ne 0 ]; }; then
    echo "PASS  $1"
  else echo "FAIL  $1 (exit $rc)"; sed 's/^/      /' "$u.out"; fail=1; fi
}
try "a value gap with a hint passes" 0 \
  'output "ip" {
  # TYPE HERE (1): the value
  # values: value = local.ip
}
' '  value = local.ip
'
try "a gap with no hint line fails" 1 \
  'output "ip" {
  # TYPE HERE (1): the value
}
' '  value = local.ip
'
try "a gap that holds the block header fails" 1 \
  '# TYPE HERE (3): the output
# values: value = local.ip
' 'output "ip" {
  value = local.ip
}
'
try "a gap that holds the closing brace fails" 1 \
  'output "ip" {
  # TYPE HERE (2): the value and the end of the block
  # values: value = local.ip
' '  value = local.ip
}
'
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
