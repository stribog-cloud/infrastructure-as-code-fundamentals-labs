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
set -euo pipefail
RELEASE=release-20261108
SHA256=7b90593f5532b49b7e3fe3d2743f0d1f0d822e5b07cebcd8e00c0df8069ecab9
URL=https://cloud-images.ubuntu.com/releases/26.04/$RELEASE
IMG=ubuntu-26.04-server-cloudimg-amd64.img
DIR=/var/lib/libvirt/images

if [ -r "$DIR/$IMG" ] && [ "$(sha256sum "$DIR/$IMG" | awk '{print $1}')" = "$SHA256" ]
then
  echo "$IMG ($RELEASE) is already in $DIR and matches its SHA256."
  exit 0
fi

# Ubuntu's own list for that folder must agree with the checksum above.
cd "$(mktemp -d)"
curl -fsSL -o SHA256SUMS "$URL/SHA256SUMS"
want=$(awk -v f="*$IMG" '$2 == f {print $1}' SHA256SUMS)
[ "$want" = "$SHA256" ] || {
  echo "SHA256SUMS in $RELEASE lists '${want:-nothing}' for $IMG," >&2
  echo "this script expects $SHA256. Stop: do not use this image." >&2
  exit 1
}

curl -fL --progress-bar -o "$IMG" "$URL/$IMG"
echo "$SHA256  $IMG" | sha256sum -c -
sudo install -m 0644 "$IMG" "$DIR/$IMG"
echo "Installed $DIR/$IMG ($RELEASE)"
