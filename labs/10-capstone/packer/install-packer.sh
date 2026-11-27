#!/usr/bin/env bash
# Packer 1.16.3 comes with setup/02-install.sh (installed and held there). This script
# checks it, and only when it is missing installs it from HashiCorp's apt repository
# (the commands of https://developer.hashicorp.com/packer/install, Ubuntu tab). Then it
# checks that your user can open /dev/kvm. Safe to run again. Packer runs QEMU itself,
# as you, so it needs the kvm group. Unit 1's setup added it; a group takes effect at
# the next login, so if the check fails, log out and back in.
set -euo pipefail
# the latest stable version when this lab was built; apt picks the package "1.16.3-1"
PACKER_VERSION=${PACKER_VERSION:-1.16.3}

if ! command -v packer >/dev/null ||
  ! packer version | grep -q "Packer v$PACKER_VERSION"; then
  # The repository's signing key, then the repository itself, then the package.
  wget -O - https://apt.releases.hashicorp.com/gpg |
    sudo gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
  codename=$(grep -oP '(?<=UBUNTU_CODENAME=).*' /etc/os-release || lsb_release -cs)
  echo "deb [arch=$(dpkg --print-architecture)" \
    "signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg]" \
    "https://apt.releases.hashicorp.com $codename main" |
    sudo tee /etc/apt/sources.list.d/hashicorp.list
  sudo apt update
  sudo apt install -y "packer=$PACKER_VERSION-1"
fi
packer version

# Can your user use KVM? (r = read, w = write.)
if test -r /dev/kvm && test -w /dev/kvm; then
  echo "OK: you can use /dev/kvm"
else
  echo "You cannot open /dev/kvm yet. Check 'id -nG' lists kvm;" \
    "if it does, log out and back in." >&2
  exit 1
fi
