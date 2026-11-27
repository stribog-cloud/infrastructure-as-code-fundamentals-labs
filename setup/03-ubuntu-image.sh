#!/usr/bin/env bash
# Episode 03: download the Ubuntu 26.04 cloud image into libvirt's default pool and
# check it against Ubuntu's published SHA256SUMS. Safe to run again (skips a good
# image).
set -euo pipefail
URL=https://cloud-images.ubuntu.com/releases/26.04/release
IMG=ubuntu-26.04-server-cloudimg-amd64.img
DIR=/var/lib/libvirt/images

cd "$(mktemp -d)"
curl -fsSL -o SHA256SUMS "$URL/SHA256SUMS"
want=$(awk -v f="*$IMG" '$2 == f {print $1}' SHA256SUMS)
[ -n "$want" ] || { echo "No checksum for $IMG in SHA256SUMS" >&2; exit 1; }

if [ -r "$DIR/$IMG" ] && [ "$(sha256sum "$DIR/$IMG" | awk '{print $1}')" = "$want" ]
then
  echo "$IMG is already in $DIR and matches SHA256SUMS."
  exit 0
fi

curl -fL --progress-bar -o "$IMG" "$URL/$IMG"
echo "$want  $IMG" | sha256sum -c -
sudo install -m 0644 "$IMG" "$DIR/$IMG"
echo "Installed $DIR/$IMG"
