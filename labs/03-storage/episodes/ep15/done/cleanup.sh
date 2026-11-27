#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Removes everything this lab created: the OpenTofu
# objects first (tofu destroy), then every libvirt object still named storage-* (VMs,
# volumes, networks, pools), then the generated files. Asks for "yes" unless --yes.
# Safe to run twice. It never touches the Ubuntu base image, your lab_key or the
# other labs. When it ends it lists what is left and exits 1 if anything is.
set -uo pipefail
cd "$(dirname "$0")"        # the OpenTofu state lives in this folder
prefix=storage-
v="virsh -c qemu:///system"
generated=(before.txt)     # files this lab generates, relative to this folder

if [ "${1:-}" != "--yes" ]; then
  read -r -p "Delete every ${prefix}* VM, disk, network and pool? Type yes: " answer
  [ "$answer" = yes ] || { echo "nothing deleted"; exit 1; }
fi

tf_destroy() {   # best effort: a half-built lab may not destroy cleanly
  # A leftover prevent_destroy (the episode 16 error beat) stops every destroy: remove
  # that line first, and say so.
  if grep -q '^ *prevent_destroy' storage.tf 2> /dev/null; then
    sed -i '/^ *prevent_destroy/d' storage.tf
    echo "removed the prevent_destroy line from storage.tf"
  fi
  [ -f terraform.tfstate ] || return 0
  tofu init -input=false -no-color > /dev/null 2>&1 || true
  tofu destroy -auto-approve -input=false -no-color 2>&1 | tail -n 3 || true
}
vols_of() { # the volumes of pool $1 whose names start with the prefix
  $v vol-list "$1" 2> /dev/null | awk 'NR>2 {print $1}' | grep "^$prefix" || true
}
echo "== tofu destroy"
tf_destroy

echo "== libvirt objects named ${prefix}*"
for d in $($v list --all --name | grep "^$prefix" || true); do
  $v destroy "$d" > /dev/null 2>&1 || true
  $v undefine "$d" --nvram > /dev/null 2>&1 || $v undefine "$d" > /dev/null 2>&1 || true
  echo "removed VM $d"
done
for p in $($v pool-list --all --name | grep -v '^$' || true); do
  for vol in $(vols_of "$p"); do
    $v vol-delete "$vol" --pool "$p" > /dev/null 2>&1 && echo "removed volume $p/$vol"
  done
done
for p in $($v pool-list --all --name | grep "^$prefix" || true); do
  path=$($v pool-dumpxml "$p" 2> /dev/null |
    sed -n 's|.*<path>\(.*\)</path>.*|\1|p' | head -n 1)
  $v pool-destroy "$p" > /dev/null 2>&1 || true
  $v pool-undefine "$p" > /dev/null 2>&1 || true
  [ -n "$path" ] && sudo rm -rf -- "$path"
  echo "removed pool $p"
done
for n in $($v net-list --all --name | grep "^$prefix" || true); do
  $v net-destroy "$n" > /dev/null 2>&1 || true
  $v net-undefine "$n" > /dev/null 2>&1 || true
  echo "removed network $n"
done

echo "== state, now that the objects are gone"
tf_destroy
echo "== generated files"
for f in "${generated[@]}"; do [ -e "$f" ] && rm -rf -- "$f" && echo "removed $f"; done
true

echo "== what is left (all of these must be empty)"
left=0
show() { # show <title> <lines>
  echo "--- $1"; [ -n "$2" ] && { echo "$2"; left=1; }; return 0
}
show "virsh list --all (${prefix}*)" "$($v list --all --name | grep "^$prefix" || true)"
vols=""
for p in $($v pool-list --all --name | grep -v '^$' || true); do
  vols="$vols$(vols_of "$p")"
done
show "virsh vol-list (${prefix}*)" "$vols"
nets=$($v net-list --all --name | grep "^$prefix" || true)
show "virsh net-list --all (${prefix}*)" "$nets"
pools=$($v pool-list --all --name | grep "^$prefix" || true)
show "virsh pool-list --all (${prefix}*)" "$pools"
if [ -f terraform.tfstate ]; then
  show "tofu state list" "$(tofu state list 2> /dev/null || true)"
fi
if [ "$left" -eq 0 ]; then echo "clean: nothing named ${prefix}* is left"; else
  echo "NOT clean: see the lists above"; exit 1; fi
