#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Puts this lab back to nothing: every object it made is
# removed, whatever state it is in (after a normal destroy, after an aborted apply, or
# after you deleted the state file by hand). It asks for "yes" unless you pass --yes.
#   1. if this lab has state, tofu destroy -auto-approve (envs/dev, envs/prod), and
#      the workspaces demo: every workspace destroyed, every workspace but default
#      deleted, the demo's state objects removed from the store;
#   2. removes every libvirt object that is still left and named dev-*, prod-*,
#      itest-* or ws-*: domains, volumes, networks and pools (with virsh);
#   3. removes the files this lab generates: envs/dev/*.plan, envs/prod/*.plan,
#      *.plan, modules/web_stack/.terraform, workspaces-demo/.terraform;
#   4. prints the leftover check and exits 1 if anything is left.
# It never touches the shared Ubuntu base image or your lab_key. Safe to run
# again.
set -uo pipefail
cd "$(dirname "$0")"
prefixes="dev- prod- itest- ws-"
REMOTE=1       # both states are in the store, not in local files
v() { virsh -c qemu:///system "$@"; }
tf() { ( set -a; source store/.env; set +a; tofu "$@" ); }   # tofu with the store keys

if [ "${1:-}" != "--yes" ]; then
  echo "This removes every object named ${prefixes}* (VMs, disks, networks) and the"
  echo "files this lab generates."
  read -r -p "Type yes to go on: " answer
  [ "$answer" = yes ] || { echo "Nothing done."; exit 1; }
fi

if [ -f envs/dev/terraform.tfstate ] || [ -n "${REMOTE:-}" ]; then
  echo "== tofu destroy in envs/dev"
  (
    cd envs/dev && { set -a; source ../../store/.env; set +a; } || exit 1
    [ -d .terraform ] || tofu init -input=false >/dev/null 2>&1
    tofu destroy -auto-approve -input=false
  ) || echo "tofu destroy did not finish: virsh cleans up next"
fi
if [ -f envs/prod/terraform.tfstate ] || [ -n "${REMOTE:-}" ]; then
  echo "== tofu destroy in envs/prod"
  (
    cd envs/prod && { set -a; source ../../store/.env; set +a; } || exit 1
    [ -d .terraform ] || tofu init -input=false >/dev/null 2>&1
    tofu destroy -auto-approve -input=false
  ) || echo "tofu destroy did not finish: virsh cleans up next"
fi
echo "== workspaces demo"
if [ -d workspaces-demo/.terraform ] && [ -f store/.env ]; then
  (
    cd workspaces-demo || exit 1
    for w in $(tf workspace list 2>/dev/null | tr -d '* ' | grep -v '^$'); do
      tf workspace select "$w" >/dev/null 2>&1
      tf destroy -auto-approve -input=false >/dev/null 2>&1 &&
        echo "destroyed the demo in workspace $w"
    done
    tf workspace select default >/dev/null 2>&1
    for w in $(tf workspace list 2>/dev/null | tr -d '* ' | grep -v '^default$'); do
      tf workspace delete -force "$w" >/dev/null 2>&1 && echo "deleted workspace $w"
    done
  )
fi
for prefix in $prefixes; do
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
done
echo "== demo state objects in the store"
if [ -f store/.env ] && store/ls.sh >/dev/null 2>&1; then
  for key in $(store/ls.sh | awk '/workspaces-demo/ {print $2}'); do
    ( source store/lib.sh; s3 DELETE "$BUCKET/$key" -o /dev/null ) &&
      echo "removed $key from the store"
  done
fi
echo "== generated files"
rm -rf envs/dev/*.plan
rm -rf envs/prod/*.plan
rm -rf *.plan
rm -rf modules/web_stack/.terraform workspaces-demo/.terraform
rm -f workspaces-demo/.terraform.lock.hcl
echo "== stale state"
if [ -f store/.env ]; then
  for e in dev prod; do
    while IFS= read -r addr; do
      [ -n "$addr" ] || continue
      tf -chdir=envs/$e state rm "$addr" >/dev/null 2>&1 &&
        echo "removed from the state of $e: $addr (the object is gone)"
    done < <(tf -chdir=envs/$e state list 2>/dev/null || true)
  done
fi
echo "== leftover check"
left=0
for prefix in $prefixes; do
  for what in "list --all" "net-list --all" "pool-list --all"; do
    out=$(v $what | grep "$prefix" || true)
    [ -z "$out" ] || { echo "left in virsh $what:"; echo "$out"; left=1; }
  done
  for p in $(v pool-list --all --name | grep -v '^$' || true); do
    out=$(v vol-list "$p" 2>/dev/null | grep "$prefix" || true)
    [ -z "$out" ] || { echo "left in virsh vol-list $p:"; echo "$out"; left=1; }
  done
done
if [ -f store/.env ]; then
  for e in dev prod; do
    s=$(tf -chdir=envs/$e state list 2>/dev/null || true)
    [ -z "$s" ] || { echo "left in the state of $e:"; echo "$s"; left=1; }
  done
fi
if [ -f store/.env ] && store/ls.sh >/dev/null 2>&1; then
  out=$(store/ls.sh | grep -E 'workspaces-demo|env:/' || true)
  [ -z "$out" ] || { echo "left in the store:"; echo "$out"; left=1; }
fi
if [ "$left" -eq 0 ]; then
  echo "Nothing named dev-*, prod-*, itest-* or ws-* is left."
else
  exit 1
fi
