#!/usr/bin/env bash
# Usage: setup/undo-course-setup.sh [--packages] [--dry-run] [--yes] [FOLDER...]
# Puts your computer back the way it was before the course, one step at a time. Run it
# when you are done with the course (the capstone's destroy and cleanup come first). It
# LISTS what it will do, and does it only after you type yes (or pass --yes).
#   always:      the state store: its service, settings, package, data folder and keys
#                (store/remove.sh); the hold on tofu and packer (apt-mark unhold, so a
#                routine "sudo apt upgrade" moves them again); the lab keys, the Packer
#                build key, the store's keys and the state passphrase backup, in the
#                clone's lab folders and in the FOLDERs you name (your own work folder,
#                for example ~/capstone). Folders it finds by itself in your home folder
#                are listed, never touched, and no script is run from them.
#   --packages:  also OpenTofu and Packer themselves, and the OpenTofu and HashiCorp apt
#                sources and keys
#   --dry-run:   print the list and stop
# It never removes you from the libvirt or kvm group, and never removes QEMU or libvirt
# (other things may use them): the last lines say how to do those by hand. The Ubuntu
# cloud image and Ansible (pipx) stay too: they are listed at the end.
set -o pipefail
here=$(cd "$(dirname "$0")/.." && pwd)    # the top folder of the clone
packages=no dry=no yes=no
folders=()
for a in "$@"; do
  case $a in
    --packages) packages=yes ;;
    --dry-run) dry=yes ;;
    --yes) yes=yes ;;
    -*) echo "unknown option: $a" >&2; exit 2 ;;
    *) [ -d "$a" ] || { echo "not a folder: $a" >&2; exit 2; }
       folders+=("$(cd "$a" && pwd)") ;;
  esac
done
# Where the course left secrets: the clone's own lab folders and the folders you name on
# the command line (your own work folders, such as ~/capstone). Folders found by looking
# in your home folder are only reported: this script never deletes in, and never runs a
# script from, a folder it found by itself.
folders=("$here"/labs/*/ "${folders[@]}")
suggest=()
while IFS= read -r f; do
  case $f in
    */store/.env) suggest+=("${f%/store/.env}") ;;
    */packer/build_key) suggest+=("${f%/packer/build_key}") ;;
    *) suggest+=("${f%/lab_key}") ;;
  esac
done < <(find "$HOME" -maxdepth 5 -type f -not -path '*/.terraform/*' \
  \( -name lab_key -o -path '*/store/.env' -o -path '*/packer/build_key' \) \
  2> /dev/null)
secrets=(lab_key lab_key.pub packer/build_key packer/build_key.pub store/.env
  store/passphrase.backup ansible/db_password)
found=()    # the secret files that exist, with their folder
store_dirs=()   # named folders that hold a store/ copy: remove.sh deletes their .env
seen=" "
for d in "${folders[@]}"; do
  d=${d%/}
  case $seen in *" $d "*) continue ;; esac
  seen="$seen$d "
  for f in "${secrets[@]}"; do
    [ -e "$d/$f" ] && found+=("$d/$f")
  done
  case $d in "$here"/*) ;; *) [ -e "$d/store/.env" ] && store_dirs+=("$d/store") ;; esac
done
notnamed=()
for d in "${suggest[@]}"; do
  d=${d%/}
  case $seen in *" $d "*) continue ;; esac
  seen="$seen$d "
  notnamed+=("$d")
done

echo "This will:"
echo "  1. remove the state store, with the clone's own remove.sh"
echo "     (labs/10-capstone/store): service, package, data, and the keys of the"
echo "     store folders you named"
# the exact places remove.sh deletes, read from the store's own settings file
store_data=$(sed -n 's/^STORE_DATA=//p' "$here/labs/10-capstone/store/lib.sh")
store_conf=$(sed -n 's/^STORE_CONF=//p' "$here/labs/10-capstone/store/lib.sh")
store_name=$(sed -n 's/^STORE_NAME=//p' "$here/labs/10-capstone/store/lib.sh")
store_conf=${store_conf//\$\{STORE_NAME\}/$store_name}
echo "       the data folder $store_data (every object in the store, with rm -rf),"
echo "       only if the store's own settings file names it (else it is kept, or"
echo "       removed only when it is empty); the settings file $store_conf, only"
echo "       if store/start.sh made it (or it is empty); and the package versitygw"
if [ "${#store_dirs[@]}" -gt 0 ]; then
  printf '       also the keys in %s\n' "${store_dirs[@]}"
fi
echo "  2. let apt move tofu and packer again: sudo apt-mark unhold tofu packer"
echo "  3. remove these secret files (lab keys, the Packer build key, the store's keys,"
echo "     the state passphrase backup, the generated database password):"
if [ "${#found[@]}" -gt 0 ]; then printf '       %s\n' "${found[@]}"; else
  echo "       (none found)"; fi
if [ "$packages" = yes ]; then
  echo "  4. remove the packages tofu and packer, and the apt sources and keys of"
  echo "     OpenTofu and HashiCorp:"
  echo "       /etc/apt/sources.list.d/opentofu.list"
  echo "       /etc/apt/sources.list.d/hashicorp.list"
  echo "       /etc/apt/keyrings/opentofu.gpg, /etc/apt/keyrings/opentofu-repo.gpg"
  echo "       /usr/share/keyrings/hashicorp-archive-keyring.gpg"
fi
echo "It will not touch:"
# LAB SHORTCUT: the libvirt group (root-equivalent on this computer) came from
# setup/02-install.sh; leaving it is left to you, so it is only explained here.
echo "  - your libvirt and kvm group membership (to leave the groups yourself:"
echo "      sudo gpasswd -d \$USER libvirt; sudo gpasswd -d \$USER kvm)"
echo "  - QEMU, libvirt, git, xorriso and the other tools (sudo apt remove them"
echo "      yourself)"
echo "  - the Ubuntu cloud image in /var/lib/libvirt/images, and Ansible (pipx"
echo "      uninstall ansible-core)"
if [ "${#notnamed[@]}" -gt 0 ]; then
  echo "  - folders with a key that you did not name (found in your home folder):"
  printf '       %s\n' "${notnamed[@]}"
  echo "      to include one, name it: setup/undo-course-setup.sh ~/some-folder"
fi
[ "$dry" = yes ] && { echo "Dry run: nothing done."; exit 0; }

if [ "$yes" != yes ]; then
  read -r -p "Type yes to do this: " answer
  [ "$answer" = yes ] || { echo "Nothing done."; exit 1; }
fi

echo "== 1. the state store"
echo yes | "$here/labs/10-capstone/store/remove.sh" "${store_dirs[@]}"
echo "== 2. the version hold"
sudo apt-mark unhold tofu packer
echo "== 3. the secret files"
for f in "${found[@]}"; do rm -f -- "$f" && echo "removed $f"; done
if [ "$packages" = yes ]; then
  echo "== 4. the packages and apt sources"
  sudo apt-get remove -y tofu packer
  sudo rm -f /etc/apt/sources.list.d/opentofu.list
  sudo rm -f /etc/apt/sources.list.d/hashicorp.list
  sudo rm -f /etc/apt/keyrings/opentofu.gpg /etc/apt/keyrings/opentofu-repo.gpg
  sudo rm -f /usr/share/keyrings/hashicorp-archive-keyring.gpg
  sudo apt-get update
fi
echo "Done."
