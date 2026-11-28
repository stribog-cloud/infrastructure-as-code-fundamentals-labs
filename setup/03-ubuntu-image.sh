#!/usr/bin/env bash
# Episode 03: download the Ubuntu 26.04 cloud image into libvirt's default pool and
# check its SHA256. Safe to run again (skips a good image).
#
# The image comes from a DATED release folder, not from the moving "release/" folder.
# Ubuntu publishes a new build there every two to four weeks, so "release/" gives a
# different file next month. Same folder, same bytes, same result: that is the point
# of infrastructure as code. Packer's template (unit 8) names the same folder.
# Locked 2026-11-27 (release-20261108 was the current build). To move to a newer
# build on purpose: change RELEASE and SHA256 here, and in the Packer template.
# The file in libvirt's pool carries the build's serial in its name (the labs name that
# file in variables.tf), so a newer build is a new file next to the old one. Keep the
# old file until every lab that uses it is destroyed: a VM disk is a thin layer on top
# of its image, and deleting the image breaks it.
set -euo pipefail
RELEASE=release-20261108
SHA256=7b90593f5532b49b7e3fe3d2743f0d1f0d822e5b07cebcd8e00c0df8069ecab9
URL=https://cloud-images.ubuntu.com/releases/26.04/$RELEASE
IMG=ubuntu-26.04-server-cloudimg-amd64.img                        # its name at Ubuntu
LOCAL=ubuntu-26.04-cloudimg-${RELEASE#release-}.img                 # its name here
DIR=/var/lib/libvirt/images

# libvirt lists a pool's files from its own cache, which a file copied in behind its
# back does not update: without this, "virsh vol-list default" stays empty. Refresh
# tells the default pool to look again.
refresh_pool() {
  sudo virsh -c qemu:///system pool-refresh default >/dev/null ||
    echo "Could not refresh the default pool: run setup/02-install.sh first." >&2
}

if [ -r "$DIR/$LOCAL" ] &&
  [ "$(sha256sum "$DIR/$LOCAL" | awk '{print $1}')" = "$SHA256" ]; then
  echo "$LOCAL ($RELEASE) is already in $DIR and matches its SHA256."
  refresh_pool
  exit 0
fi

# Ubuntu's own list for that folder must agree with the checksum above.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT   # the download is about 600 MB: never leave it in /tmp
cd "$work"
curl -fsSL -o SHA256SUMS "$URL/SHA256SUMS"
want=$(awk -v f="*$IMG" '$2 == f {print $1}' SHA256SUMS)
[ "$want" = "$SHA256" ] || {
  echo "SHA256SUMS in $RELEASE lists '${want:-nothing}' for $IMG," >&2
  echo "this script expects $SHA256. Stop: do not use this image." >&2
  exit 1
}

curl -fL --progress-bar -o "$IMG" "$URL/$IMG"
echo "$SHA256  $IMG" | sha256sum -c -
sudo install -m 0644 "$IMG" "$DIR/$LOCAL"
refresh_pool
echo "Installed $DIR/$LOCAL ($RELEASE)"
