#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Puts this lab back to nothing: every object it made is
# removed, whatever state it is in (after a normal destroy, after an aborted apply, or
# after you deleted the state file by hand). It asks for "yes" unless you pass --yes.
#   1. if this lab has state, tofu destroy -auto-approve (., start);
#   2. removes every libvirt object that is still left and named mod-*: domains,
#      volumes, networks and pools (with virsh);
#   3. removes the files this lab generates: ansible/inventory.ini, pinned/.terraform,
#      pinned/.terraform.lock.hcl;
#   4. prints the leftover check and exits 1 if anything is left.
# It never touches the shared Ubuntu base image or your lab_key. Safe to run
# again.
set -uo pipefail
cd "$(dirname "$0")"
prefix=mod-
v() { virsh -c qemu:///system "$@"; }

if [ "${1:-}" != "--yes" ]; then
  echo "This removes every object named ${prefix}* (VMs, disks, networks) and the"
  echo "files this lab generates."
  read -r -p "Type yes to go on: " answer
  [ "$answer" = yes ] || { echo "Nothing done."; exit 1; }
fi

if [ -f ./terraform.tfstate ] || [ -n "${REMOTE:-}" ]; then
  echo "== tofu destroy in ."
  (
    cd . || exit 1
    [ -d .terraform ] || tofu init -input=false >/dev/null 2>&1
    tofu destroy -auto-approve -input=false
  ) || echo "tofu destroy did not finish: virsh cleans up next"
fi
if [ -f start/terraform.tfstate ] || [ -n "${REMOTE:-}" ]; then
  echo "== tofu destroy in start"
  (
    cd start || exit 1
    [ -d .terraform ] || tofu init -input=false >/dev/null 2>&1
    tofu destroy -auto-approve -input=false
  ) || echo "tofu destroy did not finish: virsh cleans up next"
fi
echo "== libvirt objects named ${prefix}*"
for d in $(v list --all --name | grep "^${prefix}" || true); do
  v destroy "$d" >/dev/null 2>&1 || true
  v undefine "$d" --nvram >/dev/null 2>&1 || v undefine "$d" >/dev/null 2>&1 || true
  echo "removed domain $d"
done
for p in $(v pool-list --all --name | grep -v '^$' || true); do
  vols=$(v vol-list "$p" 2>/dev/null | awk -v x="$prefix" '$1 ~ "^" x {print $1}')
  for vol in $vols; do
    v vol-delete "$vol" --pool "$p" >/dev/null 2>&1 &&
      echo "removed volume $vol in pool $p"
  done
done
for n in $(v net-list --all --name | grep "^${prefix}" || true); do
  v net-destroy "$n" >/dev/null 2>&1 || true
  v net-undefine "$n" >/dev/null 2>&1 && echo "removed network $n"
done
for p in $(v pool-list --all --name | grep "^${prefix}" || true); do
  v pool-destroy "$p" >/dev/null 2>&1 || true
  v pool-undefine "$p" >/dev/null 2>&1 && echo "removed pool $p"
done
echo "== generated files"
rm -rf ansible/inventory.ini
rm -rf pinned/.terraform
rm -rf pinned/.terraform.lock.hcl
echo "== stale state"
for d in . start; do
  if grep -qs '"type": "libvirt_' "$d/terraform.tfstate"; then
    rm -f "$d"/terraform.tfstate "$d"/terraform.tfstate.backup
    echo "removed the state in $d: it listed objects that are gone"
  fi
done
echo "== leftover check"
left=0
for what in "list --all" "net-list --all" "pool-list --all"; do
  out=$(v $what | grep "$prefix" || true)
  [ -z "$out" ] || { echo "left in virsh $what:"; echo "$out"; left=1; }
done
for p in $(v pool-list --all --name | grep -v '^$' || true); do
  out=$(v vol-list "$p" 2>/dev/null | grep "$prefix" || true)
  [ -z "$out" ] || { echo "left in virsh vol-list $p:"; echo "$out"; left=1; }
done

if [ "$left" -eq 0 ]; then echo "Nothing named ${prefix}* is left."; else exit 1; fi
