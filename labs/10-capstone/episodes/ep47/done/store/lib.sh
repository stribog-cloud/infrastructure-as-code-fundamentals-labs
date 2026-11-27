# shellcheck shell=bash disable=SC2034
# store/lib.sh: the settings of the lab's state store, in one place. The other store/
# scripts load it. The store is Versity S3 Gateway (versitygw): a small server that
# speaks the S3 protocol (the way programs talk to Amazon's object storage) and keeps
# every object as a plain file in a folder on this machine. Everything that is special
# to this store is in this folder and in backend.tf.example. The rest of the lab only
# knows "an S3-compatible store at 127.0.0.1:7070".

VGW_VERSION=1.11.0
VGW_DEB=versitygw_${VGW_VERSION}_linux_amd64.deb
VGW_RELEASES=https://github.com/versity/versitygw/releases/download
VGW_URL=$VGW_RELEASES/v${VGW_VERSION}/${VGW_DEB}
# The sha256 of that file, from the release's checksums.txt: the download is refused if
# it does not match.
VGW_SHA256=93210fa3fb055ef27a9d5910cba97d6eb8b5a409bbe59fb824ecc4a55242e9d3

# the service is versitygw@lab; its settings are in /etc/versitygw.d/lab.conf
STORE_NAME=lab
STORE_CONF=/etc/versitygw.d/${STORE_NAME}.conf
# the data folder: bucket tfstate is the folder /srv/s3/tfstate
STORE_DATA=/srv/s3
# The first line of the settings file that store/start.sh writes. It marks the settings,
# and the data folder they name, as this store's: start.sh and remove.sh change nothing
# that does not carry it (a /srv/s3 or a lab.conf of your own is left alone).
CONF_MARK="# The lab's state store, made by store/start.sh."
ours() {   # ours [FILE]: the settings file is there, and store/start.sh made it
  local f=${1:-$STORE_CONF}
  sudo test -f "$f" && [ "$(sudo head -n 1 "$f")" = "$CONF_MARK" ]
}
# An empty settings file holds nothing of anyone's: an older start.sh, stopped half way,
# left one. start.sh writes over it and remove.sh deletes it.
empty_conf() { sudo test -f "$STORE_CONF" && ! sudo test -s "$STORE_CONF"; }
# this machine only: nothing outside it can reach the store
STORE_LISTEN=127.0.0.1:7070
# LAB SHORTCUT: plain http, no encryption, no versioning, throwaway keys: fine on one
# machine for a lab. A real store is encrypted, versioned and reached over https.
STORE_URL=http://${STORE_LISTEN}
# the bucket that holds the state (backend.tf says the same)
BUCKET=tfstate
# S3 always names a region; this store accepts any, and the backend needs one
REGION=us-east-1

# The keys live in store/.env, next to this file. It is made by store/start.sh, is not
# in git, and is never shown.
STORE_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
STORE_ENV=$STORE_DIR/.env

# s3 <method> <path> [curl options...]: one signed S3 request to the store. curl signs
# it itself (--aws-sigv4). The keys go to curl on its standard input, not on the command
# line, so they never show in a process list.
s3() {
  local method=$1 path=$2; shift 2
  # shellcheck disable=SC1090
  source "$STORE_ENV"
  printf 'user = "%s:%s"\n' "$AWS_ACCESS_KEY_ID" "$AWS_SECRET_ACCESS_KEY" |
    curl -sS -K - --aws-sigv4 "aws:amz:${REGION}:s3" -X "$method" "$@" \
      "${STORE_URL}/${path}"
}
