#!/usr/bin/env bash
# Usage: tests/gitignore.sh   The state, the plugins, the store's keys and the lab's own
# generated files must never be committed. This copies this folder's .gitignore files
# (the folder's own and every one in a folder called store) into a throwaway git
# repository under /tmp, creates each sensitive file in it, and asks git (git
# check-ignore) about each one. Prints PASS or FAIL for each file, then RESULT.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d /tmp/gitignore.XXXXXX); trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
cp "$unit/.gitignore" "$tmp/.gitignore"
while IFS= read -r g; do
  rel=${g#"$unit"/}
  mkdir -p "$tmp/$(dirname "$rel")"; cp "$g" "$tmp/$rel"
done < <(find "$unit" -path '*/.terraform' -prune -o -path '*/episodes' -prune \
  -o -path '*/store/.gitignore' -print)
fail=0
files="terraform.tfstate terraform.tfstate.backup .terraform/x store/.env
  store/passphrase.backup lab_key envs/prod/prod.plan envs/dev/.terraform/x
  workspaces-demo/.terraform/environment"
for f in $files; do
  mkdir -p "$tmp/$(dirname "$f")"; : > "$tmp/$f"
  if git -C "$tmp" check-ignore -q "$f"; then echo "PASS  $f is ignored"
  else echo "FAIL  $f is not ignored"; fail=1; fi
done
# every folder called store in the lab, in the episode sets too
while IFS= read -r d; do
  rel=${d#"$unit"/}
  for f in .env passphrase.backup; do
    mkdir -p "$tmp/$rel"; : > "$tmp/$rel/$f"
    if git -C "$tmp" check-ignore -q "$rel/$f"; then echo "PASS  $rel/$f is ignored"
    else echo "FAIL  $rel/$f is not ignored"; fail=1; fi
  done
done < <(find "$unit" -path '*/.terraform' -prune -o -type d -name store -print)
# a file that must stay in git is not ignored
: > "$tmp/main.tf"
if git -C "$tmp" check-ignore -q main.tf; then echo "FAIL  main.tf is ignored"; fail=1
else echo "PASS  main.tf is not ignored"; fi
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
