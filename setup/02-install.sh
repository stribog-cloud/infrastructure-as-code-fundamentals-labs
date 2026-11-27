#!/usr/bin/env bash
# Episode 02: install OpenTofu, QEMU and libvirt on Ubuntu 26.04, create libvirt's
# default storage pool, and start its default network. Safe to run again.
# After it finishes, log out and back in so the new groups apply.
set -euo pipefail
# Locked 2026-11-26. The labs require exactly this version (required_version in
# versions.tf), so change it here and in every versions.tf together.
OPENTOFU_VERSION=${OPENTOFU_VERSION:-1.13.10}

# OpenTofu: the project's own installer script, deb method.
curl --proto '=https' --tlsv1.2 -fsSL https://get.opentofu.org/install-opentofu.sh \
  -o /tmp/install-opentofu.sh
chmod +x /tmp/install-opentofu.sh
/tmp/install-opentofu.sh --install-method deb \
  ${OPENTOFU_VERSION:+--opentofu-version "$OPENTOFU_VERSION"}
rm -f /tmp/install-opentofu.sh

# QEMU, libvirt, UEFI firmware, git and the cloud-init tools.
sudo apt update
sudo apt install -y qemu-system-x86 qemu-utils libvirt-daemon-system libvirt-clients \
  ovmf git cloud-image-utils
sudo usermod -aG libvirt,kvm "$USER"

# libvirt's default network and default storage pool.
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
