#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Removes everything this lab created: the OpenTofu
# objects first (tofu destroy), then the libvirt objects of this unit that are still
# there, by exact name (the list is printed first), then the generated files. Asks for
# "yes" unless --yes. Safe to run twice. It never touches the Ubuntu base image, your
# lab_key, an object with another name or the other labs. When it ends it lists what is
# left and exits 1 if anything is.
set -o pipefail
cd "$(dirname "$0")" || exit 1   # the OpenTofu state lives in this folder
v() { virsh -c qemu:///system "$@"; }
images=/var/lib/libvirt/images

# The exact objects this unit creates: the default of var.name plus the names its code
# builds. Nothing else is touched, not even a VM or disk that merely starts the same
# way. (If you changed var.name or a machine name, tofu destroy still removes those;
# only the sweep below goes by this list.)
name=storage
domains=()
volumes=()
for m in web-1 web-2; do
  domains+=("$name-$m")
  volumes+=("default/$name-$m-disk.qcow2" "default/$name-$m-init.iso")
done
volumes+=("$name-data/$name-web-1-data.qcow2" "$name-data/$name-web-2-data.qcow2")
networks=("$name-net")
pools=("$name-data")     # its folder is /var/lib/libvirt/images/$name-data
files=()
# files this lab generates, relative to this folder
generated=(before.txt)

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
echo "  and: tofu destroy for the state in this folder, if there is one"
if [ "${1:-}" != "--yes" ]; then
  read -r -p "Type yes to delete all of this: " answer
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
echo "== tofu destroy"
tf_destroy

echo "== exact libvirt objects of this unit"
sweep

echo "== state, now that the objects are gone"
tf_destroy
echo "== generated files"
for f in "${generated[@]}"; do [ -e "$f" ] && rm -rf -- "$f" && echo "removed $f"; done

echo "== what is left (all of these must be empty)"
left=0
list=$(found)
[ -z "$list" ] || { echo "left in libvirt:"; echo "$list"; left=1; }
if [ -f terraform.tfstate ]; then
  s=$(tofu state list 2> /dev/null || true)
  [ -z "$s" ] || { echo "left in tofu state list:"; echo "$s"; left=1; }
fi
if [ "$left" -eq 0 ]; then echo "Nothing this unit created is left."; else
  echo "NOT clean: see the lists above"; exit 1; fi
