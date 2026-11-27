#!/usr/bin/env bash
# Usage: tests/gitignore.sh   The state, the plugins, the store's keys and passphrase and
# the lab's own generated files must never be committed. This copies this lab folder into
# a throwaway git repository under /tmp (so only the .gitignore files that travel with the
# folder count), creates the secret files in every place they can appear (this folder's
# store/, and every store/ inside an episode's start and done sets), and asks git
# (git check-ignore) about each one. Prints PASS or FAIL for each file, then RESULT.
set -uo pipefail
unit=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d /tmp/gitignore.XXXXXX); trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
tar -C "$unit" --exclude=./.terraform --exclude='./terraform.tfstate*' --exclude=./lab_key \
  --exclude=./store/.env --exclude=./store/passphrase.backup -cf - . | tar -C "$tmp" -xf -
fail=0
isign() { # isign <path>: is it ignored in the copy?
  mkdir -p "$tmp/$(dirname "$1")"; : > "$tmp/$1"
  if git -C "$tmp" check-ignore -q "$1"; then echo "PASS  $1 is ignored"
  else echo "FAIL  $1 is not ignored"; fail=1; fi
}
for f in terraform.tfstate terraform.tfstate.backup .terraform/x lab_key lock.txt prod.plan \
  ansible/inventory.ini ansible/db_password envs/prod/prod.plan envs/dev/.terraform/x \
  workspaces-demo/.terraform/environment; do
  [ -f "$unit/.gitignore" ] || break
  isign "$f"
done
while IFS= read -r d; do
  isign "${d#./}/.env"
  isign "${d#./}/passphrase.backup"
done < <(cd "$tmp" && find . -type d -name store -not -path './.git/*')
# a file that must stay in git is not ignored
: > "$tmp/main.tf"
if git -C "$tmp" check-ignore -q main.tf; then echo "FAIL  main.tf is ignored"; fail=1
else echo "PASS  main.tf is not ignored"; fi
if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
