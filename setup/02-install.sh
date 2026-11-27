#!/usr/bin/env bash
# Episode 02: install OpenTofu, Packer, QEMU, libvirt and the small tools the labs call
# on Ubuntu 26.04, create libvirt's default storage pool, and start its default
# network. Safe to run again.
# After it finishes, log out and back in so the new groups apply.
#
# Order for a new learner (the README has the same steps):
#   1. sudo apt install -y git        git comes first: you need it to get this folder
#   2. git clone <the labs repo>, then cd into it
#   3. bash setup/host-check.sh, then this script
# This script installs git again below. That does nothing if you did step 1, and it
# keeps the script complete for anyone who got the folder as a zip file.
set -euo pipefail

# Locked 2026-11-26. The labs require exactly these versions (required_version in
# every versions.tf and in packer/ubuntu.pkr.hcl), so change them here and in those
# files together.
OPENTOFU_VERSION=${OPENTOFU_VERSION:-1.13.10}
PACKER_VERSION=${PACKER_VERSION:-1.16.3}

# On a new desktop the updater can hold apt's lock for a few minutes after first
# boot. Wait for it (up to 5 minutes) instead of failing with "Could not get lock".
aptg() { sudo apt-get -o DPkg::Lock::Timeout=300 "$@"; }

# 1. Tools this script and the labs call that a fresh Ubuntu Desktop may not have:
#      git, curl, wget, gnupg, ca-certificates  fetch and verify the repositories
#      cloud-init                               the "cloud-init schema" check
#      cloud-image-utils, xorriso               make the small disks a VM boots from
#                                               (xorriso: Packer's build VM, unit 8)
#      openssl                                  the state store's throwaway keys
#    jq and pipx are not here on purpose: the unit that first needs them installs them
#    on screen (unit 4 for Ansible with pipx, unit 5 for jq).
aptg update
aptg install -y ca-certificates curl wget gnupg apt-transport-https git openssl \
  cloud-init cloud-image-utils xorriso

# 2. OpenTofu from its own apt repository, by the steps in the OpenTofu install docs
#    (https://opentofu.org/docs/intro/install/deb/). The docs' installer script has an
#    --opentofu-version option, but its deb method ignores it and installs the newest
#    version, so the repository is added by hand and the exact version is asked for.
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://get.opentofu.org/opentofu.gpg |
  sudo tee /etc/apt/keyrings/opentofu.gpg >/dev/null
curl -fsSL https://packages.opentofu.org/opentofu/tofu/gpgkey |
  sudo gpg --no-tty --batch --yes --dearmor -o /etc/apt/keyrings/opentofu-repo.gpg
sudo chmod a+r /etc/apt/keyrings/opentofu.gpg /etc/apt/keyrings/opentofu-repo.gpg
keys=/etc/apt/keyrings
signed="signed-by=$keys/opentofu.gpg,$keys/opentofu-repo.gpg"
repo=https://packages.opentofu.org/opentofu/tofu/any/
printf 'deb [%s] %s any main\ndeb-src [%s] %s any main\n' \
  "$signed" "$repo" "$signed" "$repo" |
  sudo tee /etc/apt/sources.list.d/opentofu.list >/dev/null
sudo chmod a+r /etc/apt/sources.list.d/opentofu.list

# 3. Packer from HashiCorp's apt repository, by the steps on
#    https://developer.hashicorp.com/packer/install (Ubuntu tab). Unit 8 uses it.
wget -qO - https://apt.releases.hashicorp.com/gpg |
  sudo gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
codename=$(grep -oP '(?<=UBUNTU_CODENAME=).*' /etc/os-release || lsb_release -cs)
echo "deb [arch=$(dpkg --print-architecture)" \
  "signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg]" \
  "https://apt.releases.hashicorp.com $codename main" |
  sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null

# 4. The exact versions, then held. "apt-mark hold" tells apt never to move these two
#    packages by itself. Without it a routine "sudo apt upgrade" (or the desktop's
#    Software Updater) would install the next patch release, and every lab would stop
#    at "Unsupported OpenTofu Core version", because the labs ask for exactly 1.13.10
#    (and Packer's template for exactly 1.16.3). Upgrade on purpose instead: change
#    the version above, run this script again, and re-run the lab. To lift the hold by
#    hand: sudo apt-mark unhold tofu packer
#    (unhold first, so that running this script again with a new version works.)
sudo apt-mark unhold tofu packer >/dev/null 2>&1 || true
aptg update
aptg install -y --allow-downgrades \
  qemu-system-x86 qemu-utils libvirt-daemon-system libvirt-clients ovmf \
  "tofu=$OPENTOFU_VERSION" "packer=$PACKER_VERSION-1"
sudo apt-mark hold tofu packer
# LAB SHORTCUT: membership of the libvirt group lets you start and stop VMs without
# sudo, and it is root-equivalent on this computer (a VM can be given any disk of the
# host). Fine on your own lab computer. On a real server the way is a separate admin
# account, or a role limited to the VMs it manages.
sudo usermod -aG libvirt,kvm "$USER"

# Fail loudly if the version on the machine is not the one the labs ask for. (The
# output goes into a variable first: grep -q would close the pipe early, and the
# program's last lines, such as Packer's "out of date" notice, would then fail the
# pipeline under pipefail.)
have=$(tofu version 2>&1) || true
grep -qx "OpenTofu v$OPENTOFU_VERSION" <<<"$have" ||
  { echo "tofu is not $OPENTOFU_VERSION: $(head -n 1 <<<"$have")" >&2; exit 1; }
have=$(packer version 2>&1) || true
grep -qx "Packer v$PACKER_VERSION" <<<"$have" ||
  { echo "packer is not $PACKER_VERSION: $(head -n 1 <<<"$have")" >&2; exit 1; }
echo "Held at these versions: $(apt-mark showhold | tr '\n' ' ')"

# 5. libvirt's default network and default storage pool.
vsh() { sudo virsh -c qemu:///system "$@"; }
grep -q '^Active: *yes' <<<"$(vsh net-info default)" || vsh net-start default
vsh net-autostart default
vsh pool-info default >/dev/null 2>&1 || {
  vsh pool-define-as default dir --target /var/lib/libvirt/images
  vsh pool-build default
}
grep -q '^State: *running' <<<"$(vsh pool-info default)" || vsh pool-start default
vsh pool-autostart default

echo "Done. Log out and back in so the libvirt and kvm groups apply."
