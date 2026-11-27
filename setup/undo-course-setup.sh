#!/usr/bin/env bash
# Usage: setup/undo-course-setup.sh [--packages] [--dry-run] [--yes]  (repo root)
# Puts your computer back the way it was before the course, one step at a time. Run it
# when you are done with the course (the capstone's destroy and cleanup come first). It
# LISTS what it will do, and does it only after you type yes (or pass --yes).
#   always:      the state store: its service, settings, package, data folder and keys
#                (store/remove.sh); the hold on tofu and packer (apt-mark unhold, so a
#                routine "sudo apt upgrade" moves them again); the lab's ssh key and the
#                Packer build key
#   --packages:  also OpenTofu and Packer themselves, and the OpenTofu and HashiCorp apt
#                sources and keys
#   --dry-run:   print the list and stop
# It never removes you from the libvirt or kvm group, and never removes QEMU or libvirt
# (other things may use them): the last lines say how to do those by hand. The Ubuntu
# cloud image and Ansible (pipx) stay too: they are listed at the end.
set -uo pipefail
# The state store, the keys and the packer key live in the capstone folder.
cd "$(dirname "$0")/../labs/10-capstone" || exit 1
packages=no dry=no yes=no
for a in "$@"; do
  case $a in
    --packages) packages=yes ;;
    --dry-run) dry=yes ;;
    --yes) yes=yes ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

echo "This will:"
echo "  1. remove the state store (store/remove.sh): service, package, data, keys"
echo "  2. let apt move tofu and packer again: sudo apt-mark unhold tofu packer"
echo "  3. remove the lab's ssh key (lab_key, lab_key.pub) and packer/build_key*"
if [ "$packages" = yes ]; then
  echo "  4. remove the packages tofu and packer, and the apt sources and keys of"
  echo "     OpenTofu and HashiCorp:"
  echo "       /etc/apt/sources.list.d/opentofu.list"
  echo "       /etc/apt/sources.list.d/hashicorp.list"
  echo "       /etc/apt/keyrings/opentofu.gpg, /etc/apt/keyrings/opentofu-repo.gpg"
  echo "       /usr/share/keyrings/hashicorp-archive-keyring.gpg"
fi
echo "It will not touch:"
echo "  - your libvirt and kvm group membership (to leave the groups yourself:"
echo "      sudo gpasswd -d \$USER libvirt; sudo gpasswd -d \$USER kvm)"
echo "  - QEMU, libvirt, git, xorriso and the other tools (sudo apt remove them"
echo "      yourself)"
echo "  - the Ubuntu cloud image in /var/lib/libvirt/images, and Ansible (pipx"
echo "      uninstall ansible-core)"
[ "$dry" = yes ] && { echo "Dry run: nothing done."; exit 0; }

if [ "$yes" != yes ]; then
  read -r -p "Type yes to do this: " answer
  [ "$answer" = yes ] || { echo "Nothing done."; exit 1; }
fi

echo "== 1. the state store"
if [ -f store/remove.sh ]; then echo yes | store/remove.sh; fi
echo "== 2. the version hold"
sudo apt-mark unhold tofu packer
echo "== 3. the ssh keys"
rm -f lab_key lab_key.pub packer/build_key packer/build_key.pub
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
