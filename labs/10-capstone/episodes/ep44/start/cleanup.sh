#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Puts this lab back to nothing: every object it made is
# removed, whatever state it is in (after a normal destroy, after an aborted apply, or
# after you deleted the state file by hand). It asks for "yes" unless you pass --yes.
#   1. it prints the exact objects it will remove (no pattern: the names this unit
#      creates, nothing that merely starts the same way);
#   2. if this lab has state, tofu destroy -auto-approve (.);
#   3. removes those libvirt objects if they are still there;
#   4. removes the files this lab generates: ansible/inventory.ini, ansible/db_password,
#      packer/output-3 and the golden image file golden-ubuntu-26.04-v3.qcow2 (sudo);
#   5. prints the leftover check and exits 1 if anything is left.
# It never touches the shared Ubuntu base image, your lab_key, or the state store and
# its data (store/stop.sh and store/remove.sh do that). Safe to run again.
set -o pipefail
cd "$(dirname "$0")" || exit 1   # the OpenTofu state lives in this folder
v() { virsh -c qemu:///system "$@"; }
images=/var/lib/libvirt/images

# The exact objects this unit creates: the default of var.name plus the names its code
# builds. Nothing else is touched, not even a VM or disk that merely starts the same
# way. (If you changed var.name or a machine name, tofu destroy still removes those;
# only the sweep below goes by this list.)
name=cap
domains=("$name-lb" "$name-db" "$name-report")
volumes=("default/$name-lb-disk.qcow2" "default/$name-lb-init.iso"
  "default/$name-db-disk.qcow2" "default/$name-db-init.iso"
  "default/$name-report-disk.qcow2" "default/$name-report-init.iso")
for m in web-1 web-2 web-3 web-4; do
  domains+=("$name-$m")
  volumes+=("default/$name-$m-disk.qcow2" "default/$name-$m-init.iso")
done
networks=("$name-front" "$name-back")
pools=()
files=(golden-ubuntu-26.04-v3.qcow2)
generated=(ansible/inventory.ini ansible/db_password packer/output-3)

present() {   # present KIND NAME [POOL]: does this exact object exist?
  case $1 in
    domain)  v dominfo "$2" > /dev/null 2>&1 ;;
    volume)  v vol-info "$2" --pool "$3" > /dev/null 2>&1 ;;
    network) v net-info "$2" > /dev/null 2>&1 ;;
    pool)    v pool-info "$2" > /dev/null 2>&1 ;;
  esac
}
have_file() { [ -e "$1" ] || sudo test -e "$1" 2> /dev/null; }
found() {   # one line for every object of the lists above that exists now
  local d pv n p f
  for d in "${domains[@]}"; do present domain "$d" && echo "VM        $d"; done
  for pv in "${volumes[@]}"; do
    present volume "${pv#*/}" "${pv%%/*}" && echo "volume    $pv"
  done
  for n in "${networks[@]}"; do present network "$n" && echo "network   $n"; done
  for p in "${pools[@]}"; do present pool "$p" && echo "pool      $p"; done
  for f in "${files[@]}"; do have_file "$images/$f" && echo "file      $images/$f"; done
  return 0
}
remove_pool() {   # remove_pool NAME: only the pool's own folder, and only that folder
  local p=$1 want="$images/$1" path
  path=$(v pool-dumpxml "$p" 2> /dev/null |
    sed -n 's|.*<path>\(.*\)</path>.*|\1|p' | head -n 1)
  v pool-destroy "$p" > /dev/null 2>&1 || true
  v pool-undefine "$p" > /dev/null 2>&1 || true
  if [ "$path" = "$want" ]; then
    sudo rm -rf -- "$want"
  else
    echo "pool $p has the path '$path', not $want: its folder is left alone"
  fi
  echo "removed pool $p"
}
sweep() {   # remove the objects of the lists above, in this order, if they exist
  local d pv n p f
  for d in "${domains[@]}"; do
    present domain "$d" || continue
    v destroy "$d" > /dev/null 2>&1 || true
    v undefine "$d" --nvram > /dev/null 2>&1 ||
      v undefine "$d" > /dev/null 2>&1 || true
    echo "removed VM $d"
  done
  for pv in "${volumes[@]}"; do
    present volume "${pv#*/}" "${pv%%/*}" || continue
    v vol-delete "${pv#*/}" --pool "${pv%%/*}" > /dev/null 2>&1 &&
      echo "removed volume $pv"
  done
  for n in "${networks[@]}"; do
    present network "$n" || continue
    v net-destroy "$n" > /dev/null 2>&1 || true
    v net-undefine "$n" > /dev/null 2>&1 && echo "removed network $n"
  done
  for p in "${pools[@]}"; do
    present pool "$p" && remove_pool "$p"
  done
  for f in "${files[@]}"; do
    have_file "$images/$f" || continue
    sudo rm -f -- "$images/$f" && echo "removed file $images/$f"
  done
  v pool-refresh default > /dev/null 2>&1 || true
}

echo "== what this will delete (exact names; nothing else is touched)"
list=$(found)
if [ -n "$list" ]; then echo "$list" | sed 's/^/  /'; else
  echo "  (no libvirt object or image file of this unit exists now)"; fi
if [ "${#generated[@]}" -gt 0 ]; then
  echo "  and the generated files, if present:"
  printf '    %s\n' "${generated[@]}"
fi
echo "  and: tofu destroy for the state in the store (store/.env is loaded)"
if [ "${1:-}" != "--yes" ]; then
  read -r -p "Type yes to delete all of this: " answer
  [ "$answer" = yes ] || { echo "nothing deleted"; exit 1; }
fi

if [ -f store/.env ]; then
  echo "== tofu destroy in ."
  (
    set -a; source store/.env; set +a
    [ -d .terraform ] || tofu init -input=false > /dev/null 2>&1
    tofu destroy -auto-approve -input=false
  ) || echo "tofu destroy did not finish: virsh cleans up next"
else
  echo "no store/.env: the store is not set up, so there is no state to destroy"
fi
echo "== exact libvirt objects of this unit"
sweep
echo "== generated files"
for f in "${generated[@]}"; do [ -e "$f" ] && rm -rf -- "$f" && echo "removed $f"; done
echo "== stale state"
if [ -f store/.env ] && [ -d .terraform ]; then
  while IFS= read -r addr; do
    [ -n "$addr" ] || continue
    ( set -a; source store/.env; set +a; tofu state rm "$addr" > /dev/null 2>&1 ) &&
      echo "removed from the state: $addr (the object is gone)"
  done < <(set -a; source store/.env; set +a; tofu state list 2> /dev/null || true)
fi

echo "== what is left (all of these must be empty)"
left=0
list=$(found)
[ -z "$list" ] || { echo "left in libvirt:"; echo "$list"; left=1; }
if [ -f store/.env ] && [ -d .terraform ]; then
  s=$(set -a; source store/.env; set +a; tofu state list 2> /dev/null || true)
  [ -z "$s" ] || { echo "left in tofu state list:"; echo "$s"; left=1; }
fi
if [ "$left" -eq 0 ]; then echo "Nothing this unit created is left."; else
  echo "NOT clean: see the lists above"; exit 1; fi
