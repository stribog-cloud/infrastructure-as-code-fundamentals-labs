#!/usr/bin/env bash
# Usage: tests/gitignore.sh   The state, the plugins, the store's keys and the lab's own
# generated files must never be committed. This asks git (git check-ignore) about each of
# them, in a throwaway repository under /tmp made from this folder's .gitignore, so it
# works in a clone and anywhere else. Prints PASS or FAIL for each file, then RESULT.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d /tmp/gitignore.XXXXXX); trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
cp "$unit/.gitignore" "$tmp/.gitignore"
fail=0
for f in terraform.tfstate terraform.tfstate.backup terraform.tfstate.1.backup .terraform/x \
  store/.env store/passphrase.backup lab_key prod.plan lock.txt ansible/inventory.ini ansible/db_password; do
  mkdir -p "$tmp/$(dirname "$f")"; : > "$tmp/$f"
  if git -C "$tmp" check-ignore -q "$f"; then echo "PASS  $f is ignored"
  else echo "FAIL  $f is not ignored"; fail=1; fi
done
# a file that must stay in git is not ignored
: > "$tmp/main.tf"
if git -C "$tmp" check-ignore -q main.tf; then echo "FAIL  main.tf is ignored"; fail=1
else echo "PASS  main.tf is not ignored"; fi
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
