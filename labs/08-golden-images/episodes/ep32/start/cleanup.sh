#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Puts this lab back to nothing: every object it made is
# removed, whatever state it is in (after a normal destroy, after an aborted apply, or
# after you deleted the state file by hand). It asks for "yes" unless you pass --yes.
#   1. if this lab has state, tofu destroy -auto-approve (.);
#   2. removes every libvirt object that is still left and named golden-*: domains,
#      volumes, networks and pools (with virsh);
#   3. removes the files this lab generates: ansible/inventory.ini, packer/output-*, and
#      the images /var/lib/libvirt/images/golden-ubuntu-26.04-v*.qcow2 (with sudo);
#   4. prints the leftover check and exits 1 if anything is left.
# It never touches the shared Ubuntu base image or your lab_key. Safe to run
# again.
set -uo pipefail
cd "$(dirname "$0")"
prefix=golden-
REMOTE=1       # the state is in the store, not in a local file
v() { virsh -c qemu:///system "$@"; }

if [ "${1:-}" != "--yes" ]; then
  echo "This removes every object named ${prefix}* (VMs, disks, networks) and the"
  echo "files this lab generates."
  read -r -p "Type yes to go on: " answer
  [ "$answer" = yes ] || { echo "Nothing done."; exit 1; }
fi

if [ -f ./terraform.tfstate ] || [ -n "${REMOTE:-}" ]; then
  echo "== tofu destroy in ."
  log=$(mktemp)
  destroy_here() (
    cd . || exit 1
    set -a; source store/.env; set +a
    [ -d .terraform ] || tofu init -input=false >/dev/null 2>&1
    tofu destroy -auto-approve -input=false 2>&1 | tee "$log"
    exit "${PIPESTATUS[0]}"
  )
  if ! destroy_here; then
    id=$(sed -n 's/^ *ID: *\([0-9a-f-]*\).*/\1/p' "$log" | head -n 1)
    if grep -q 'Error acquiring the state lock' "$log" && [ -n "$id" ]; then
      echo "a killed run left the lock $id behind: releasing it"
      ( set -a; source store/.env; set +a
        tofu force-unlock -force "$id" ) >/dev/null 2>&1
      destroy_here || echo "tofu destroy did not finish: virsh cleans up next"
    else
      echo "tofu destroy did not finish: virsh cleans up next"
    fi
  fi
  rm -f "$log"
fi
v pool-refresh default >/dev/null 2>&1 || true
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
rm -rf packer/output-*
sudo find /var/lib/libvirt/images -maxdepth 1 -name 'golden-ubuntu-26.04-v*.qcow2' \
  -print -delete | sed 's/^/removed image /'
v pool-refresh default >/dev/null 2>&1 || true
echo "== stale state"
if [ -f store/.env ] && [ -d .terraform ]; then
  while IFS= read -r addr; do
    [ -n "$addr" ] || continue
    ( set -a; source store/.env; set +a; tofu state rm "$addr" >/dev/null 2>&1 ) &&
      echo "removed from the state: $addr (the object is gone)"
  done < <(set -a; source store/.env; set +a; tofu state list 2>/dev/null || true)
fi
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
if [ -f store/.env ] && [ -d .terraform ]; then
  s=$(set -a; source store/.env; set +a; tofu state list 2>/dev/null || true)
  [ -z "$s" ] || { echo "left in tofu state list:"; echo "$s"; left=1; }
fi
images=$(sudo ls /var/lib/libvirt/images 2>/dev/null | grep "^${prefix}" || true)
[ -z "$images" ] || { echo "left in /var/lib/libvirt/images:"; echo "$images"; left=1; }
if [ "$left" -eq 0 ]; then echo "Nothing named ${prefix}* is left."; else exit 1; fi
