#!/usr/bin/env bash
# Usage: ./cleanup.sh [--yes]   Puts this lab back to nothing: every object it made is
# removed, whatever state it is in (after a normal destroy, after an aborted apply, or
# after you deleted the state file by hand). It asks for "yes". With --yes it does not
# ask, but it deletes only if OpenTofu's state knows every object of the list; if one
# is not in the state (an aborted apply, a deleted state file), it stops and deletes
# nothing: run it without --yes, read the list and type yes.
#   1. it prints the exact objects it will remove (no pattern: the names this unit
#      creates, nothing that merely starts the same way);
#   2. if this lab has state, tofu destroy -auto-approve (envs/dev, envs/prod), and
#      the workspaces demo: every workspace destroyed, every workspace but default
#      deleted, the demo's state objects removed from the store;
#   3. removes those libvirt objects if they are still there;
#   4. removes the files this lab generates: envs/dev/dev.plan, envs/prod/prod.plan,
#      modules/web_stack/.terraform, workspaces-demo/.terraform;
#   5. prints the leftover check and exits 1 if anything is left.
# It never touches the shared Ubuntu base image or your lab_key. Safe to run again.
set -o pipefail
cd "$(dirname "$0")" || exit 1   # the OpenTofu state lives in this folder
v() { virsh -c qemu:///system "$@"; }
images=/var/lib/libvirt/images

# The exact objects this unit creates: the default of var.name plus the names its code
# builds. Nothing else is touched, not even a VM or disk that merely starts the same
# way. (If you changed var.name or a machine name, tofu destroy still removes those;
# only the sweep below goes by this list.)
# dev and prod: the two environments; itest: the apply test of episode 39; ws-default
# and ws-test: the networks of the workspaces demo (episode 36).
domains=()
volumes=()
networks=(ws-default ws-test)
for e in dev prod itest; do
  networks+=("$e-net")
  for m in web-1 web-2 web-3 web-4; do
    domains+=("$e-$m")
    volumes+=("default/$e-$m-disk.qcow2" "default/$e-$m-init.iso")
  done
done
pools=()
files=()
generated=(envs/dev/dev.plan envs/prod/prod.plan modules/web_stack/.terraform
  workspaces-demo/.terraform workspaces-demo/.terraform.lock.hcl)
# the folders with OpenTofu state: --yes checks names there
state_dirs=(envs/dev envs/prod workspaces-demo)

present() {   # present KIND NAME [POOL]: does this exact object of this unit exist?
  case $1 in
    domain)  v dominfo "$2" > /dev/null 2>&1 ;;
    volume)  v vol-info "$2" --pool "$3" > /dev/null 2>&1 && own_pool "$3" ;;
    network) v net-info "$2" > /dev/null 2>&1 ;;
    pool)    v pool-info "$2" > /dev/null 2>&1 && own_pool "$2" ;;
  esac
}
pool_path() {   # pool_path NAME: the folder of a libvirt pool
  v pool-dumpxml "$1" 2> /dev/null | sed -n 's|.*<path>\(.*\)</path>.*|\1|p' | head -n 1
}
own_pool() {   # own_pool NAME: default, or a pool whose folder is its own folder
  [ "$1" = default ] || [ "$(pool_path "$1")" = "$images/$1" ]
}
have_file() { [ -e "$1" ] || sudo test -e "$1" 2> /dev/null; }
found() {   # one line for every object of the lists above that exists now
  local d pv n p f
  for d in "${domains[@]}"; do present domain "$d" && echo "VM        $d"; done
  for pv in "${volumes[@]}"; do
    present volume "${pv#*/}" "${pv%%/*}" && echo "volume    $pv"
  done
  for n in "${networks[@]}"; do present network "$n" && echo "network   $n"; done
  for p in "${pools[@]}"; do
    present pool "$p" || continue
    echo "pool      $p"
    echo "folder    $images/$p (the pool's folder, with rm -rf: every file in it)"
    others "$p"
  done
  for f in "${files[@]}"; do have_file "$images/$f" && echo "file      $images/$f"; done
  return 0
}
others() {   # others POOL: a file in this unit's own pool that is not on the list above
  local x pv listed
  v pool-refresh "$1" > /dev/null 2>&1 || true
  v vol-list "$1" 2> /dev/null | awk 'NR > 2 && NF { print $1 }' |
    while read -r x; do
      listed=no
      for pv in "${volumes[@]}"; do [ "$pv" = "$1/$x" ] && listed=yes; done
      [ "$listed" = yes ] || echo "other     $1/$x (in its folder, not on the list)"
    done
}
foreign() {   # a pool with this unit's name but another folder is not this unit's
  local p path
  for p in "${pools[@]}"; do
    v pool-info "$p" > /dev/null 2>&1 || continue
    path=$(pool_path "$p")
    [ "$path" = "$images/$p" ] && continue
    echo "pool $p has the folder '$path', not $images/$p: it is not this"
    echo "unit's, so the pool, its folder and its volumes are left alone"
  done
  return 0
}
known() {   # the names in the OpenTofu state of state_dirs, every workspace, one a line
  local d ws w
  for d in "${state_dirs[@]}"; do
    [ -f "$d/terraform.tfstate" ] || [ -d "$d/.terraform" ] || continue
    (
      cd "$d" || exit 0
      # shellcheck disable=SC1090
      if [ -f "$store_env" ]; then set -a; source "$store_env"; set +a; fi
      [ -d .terraform ] || tofu init -input=false > /dev/null 2>&1
      ws=$(tofu workspace list 2> /dev/null | tr -d '* ' | grep -v '^$')
      for w in ${ws:-default}; do
        TF_WORKSPACE=$w tofu show -json 2> /dev/null; echo
      done
    )
  done | grep -o '"name":"[^"]*"' | cut -d'"' -f4 | sort -u
}
remove_pool() {   # remove_pool NAME: a pool of this unit, and only its own folder
  own_pool "$1" || return 0
  v pool-destroy "$1" > /dev/null 2>&1 || true
  v pool-undefine "$1" > /dev/null 2>&1 || true
  sudo rm -rf -- "${images:?}/$1"
  echo "removed pool $1"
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

# --yes: no question, but only if every VM, volume, network and pool of the list is in
# this lab's OpenTofu state. One that is not (made by hand, by a stopped run, or by
# someone else with the same name) stops it before anything is deleted: then run it
# without --yes, read the list and type yes. So does a file in the folder of this unit's
# own pool that is not on the list ("other"): the pool's folder is removed with rm -rf.
# --list: print the list and stop (the host check uses it; no tofu, no sudo).
mode=ask
case ${1:-} in --yes) mode=yes ;; --list) mode=list; files=() ;; esac
store_env=$PWD/store/.env
echo "== what this will delete (exact names; nothing else is touched)"
list=$(found)
if [ -n "$list" ]; then echo "$list" | sed 's/^/  /'; else
  echo "  (no libvirt object or image file of this unit exists now)"; fi
foreign | sed 's/^/  /'
[ "$mode" = list ] && exit 0
unknown=""
if [ -n "$list" ]; then
  names=$(known)
  unknown=$(while IFS= read -r l; do
    case ${l%% *} in (file | folder) continue ;; (other) echo "$l"; continue ;; esac
    o=${l##* }; o=${o#*/}
    grep -qxF -- "$o" <<< "$names" || echo "$l"
  done <<< "$list")
fi
if [ -n "$unknown" ]; then
  echo "  not in this lab's OpenTofu state (made by hand, by a stopped run, or by"
  echo "  someone else): check that they are this lab's before you type yes"
  echo "$unknown" | sed 's/^/    /'
fi
if [ "${#generated[@]}" -gt 0 ]; then
  echo "  and the generated files, if present:"
  printf '    %s\n' "${generated[@]}"
fi
confirm() {   # after the unit's own last lines of the list: ask, or --yes
  if [ "$mode" = yes ] && [ -n "$unknown" ]; then
    echo "--yes deletes only what this lab's state knows, so it stops here: nothing"
    echo "was deleted. Read the list above, then run ./cleanup.sh and type yes."
    exit 1
  fi
  if [ "$mode" != yes ]; then
    read -r -p "Type yes to delete all of this: " answer
    [ "$answer" = yes ] || { echo "nothing deleted"; exit 1; }
  fi
}
# (end of the part that is the same in every unit's cleanup.sh)
echo "  and: tofu destroy for envs/dev, envs/prod and the workspaces demo"
confirm

tf() { ( set -a; source store/.env; set +a; tofu "$@" ); }   # tofu with the store keys
for e in dev prod; do
  if [ -d envs/$e ] && [ -f store/.env ]; then
    echo "== tofu destroy in envs/$e"
    (
      cd envs/$e && { set -a; source ../../store/.env; set +a; } || exit 1
      [ -d .terraform ] || tofu init -input=false > /dev/null 2>&1
      tofu destroy -auto-approve -input=false
    ) || echo "tofu destroy did not finish: virsh cleans up next"
  fi
done
echo "== workspaces demo"
if [ -x workspaces-demo/cleanup.sh ]; then
  workspaces-demo/cleanup.sh --yes
fi
echo "== exact libvirt objects of this unit"
sweep
echo "== generated files"
for f in "${generated[@]}"; do [ -e "$f" ] && rm -rf -- "$f" && echo "removed $f"; done
echo "== stale state"
if [ -f store/.env ]; then
  for e in dev prod; do
    while IFS= read -r addr; do
      [ -n "$addr" ] || continue
      tf -chdir=envs/$e state rm "$addr" > /dev/null 2>&1 &&
        echo "removed from the state of $e: $addr (the object is gone)"
    done < <(tf -chdir=envs/$e state list 2> /dev/null || true)
  done
fi

echo "== what is left (all of these must be empty)"
left=0
list=$(found)
[ -z "$list" ] || { echo "left in libvirt:"; echo "$list"; left=1; }
if [ -f store/.env ]; then
  for e in dev prod; do
    s=$(tf -chdir=envs/$e state list 2> /dev/null || true)
    [ -z "$s" ] || { echo "left in the state of $e:"; echo "$s"; left=1; }
  done
fi
if [ -f store/.env ] && store/ls.sh > /dev/null 2>&1; then
  out=$(store/ls.sh | grep -E 'workspaces-demo|env:/' || true)
  [ -z "$out" ] || { echo "left in the store:"; echo "$out"; left=1; }
fi
if [ "$left" -eq 0 ]; then echo "Nothing this unit created is left."; else
  echo "NOT clean: see the lists above"; exit 1; fi
