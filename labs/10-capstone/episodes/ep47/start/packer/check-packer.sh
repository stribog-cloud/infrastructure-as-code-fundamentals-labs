#!/usr/bin/env bash
# Unit 8: check that Packer is ready. Packer itself is installed (and held at this
# version) by setup/02-install.sh in episode 02, so there is one way to install it. This
# only checks the version and that your user can open /dev/kvm: Packer runs QEMU
# itself, as you, so it needs the kvm group. Unit 1's setup added it; a group takes
# effect at the next login, so if the check fails, log out and back in. Safe to run
# again.
set -euo pipefail
PACKER_VERSION=${PACKER_VERSION:-1.16.3}

have=$(packer version 2>&1 | head -n 1) || true
if [ "$have" != "Packer v$PACKER_VERSION" ]; then
  echo "Packer v$PACKER_VERSION is not installed (found: ${have:-nothing})." >&2
  echo "Run setup/02-install.sh from the top folder of this repo first." >&2
  exit 1
fi
echo "$have"

# Can your user use KVM? (r = read, w = write.)
if test -r /dev/kvm && test -w /dev/kvm; then
  echo "OK: you can use /dev/kvm"
else
  echo "You cannot open /dev/kvm yet. Check 'id -nG' lists kvm;" \
    "if it does, log out and back in." >&2
  exit 1
fi
