#!/usr/bin/env bash
# Usage: store/start.sh   Installs and starts the lab's state store, and makes the
# bucket for the state. Safe to run again. The store is not built by this lab's OpenTofu
# code: it holds that code's state, and a store cannot keep the state of the code that
# creates it (to build it, OpenTofu would first need the state that is inside it).
set -euo pipefail
source "$(dirname "$0")/lib.sh"

# 0. Change nothing that is not this store's: a settings file without the mark of
#    store/start.sh, or a data folder with files in it that no such settings name.
if sudo test -e "$STORE_CONF" && ! ours && ! empty_conf; then
  echo "$STORE_CONF is there, but store/start.sh did not make it: it is" >&2
  echo "left alone, and nothing was changed. Move it away, then run this again." >&2
  exit 1
fi
if ! ours && sudo test -d "$STORE_DATA" && [ -n "$(sudo ls -A "$STORE_DATA")" ]; then
  echo "$STORE_DATA is there with files in it, and this store did not make it: it" >&2
  echo "is left alone, and nothing was changed. Move it away, then run this again." >&2
  exit 1
fi

# 1. Install versitygw from its release package, only if this version is not installed
#    yet. The file is checked against its sha256 before it is installed.
if ! versitygw --version 2>/dev/null | grep -q "$VGW_VERSION"; then
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/$VGW_DEB" "$VGW_URL"
  echo "$VGW_SHA256  $tmp/$VGW_DEB" | sha256sum -c -
  sudo apt-get install -y "$tmp/$VGW_DEB"
  rm -rf "$tmp"
fi
# (sed, not grep -m1: grep would close the pipe early and pipefail would fail the run)
versitygw --version | grep Version | sed -n 1p

# 2. Throwaway keys for this lab, made once on this machine: a key ID (like a user name)
#    and a secret key (like a password). They are written to store/.env, readable by you
#    only, and never printed.
if [ ! -f "$STORE_ENV" ]; then
  (
    umask 077
    {
      echo "# Keys for the lab's state store, made by store/start.sh."
      echo "# Do not share, do not commit, do not show."
      echo "# Load them into a terminal with:  source store/.env"
      echo "export AWS_ACCESS_KEY_ID=lab-$(openssl rand -hex 6)"
      echo "export AWS_SECRET_ACCESS_KEY=$(openssl rand -hex 20)"
    } > "$STORE_ENV"
  )
  echo "keys: made, in store/.env (not shown)"
else
  echo "keys: already in store/.env (not shown)"
fi
source "$STORE_ENV"
# @if passphrase
# The passphrase that encrypts the state (episode 33; OpenTofu needs 16 characters or
# more), added if it is not in store/.env yet (a new file, or an older one).
# LAB SHORTCUT: the passphrase lives in store/.env, next to the store's keys
# (git-ignored, readable by you only, never shown). A real team keeps it in a
# secrets manager or a KMS.
if ! grep -q '^export TF_VAR_state_passphrase=' "$STORE_ENV"; then
  echo "export TF_VAR_state_passphrase=$(openssl rand -hex 16)" >> "$STORE_ENV"
  echo "passphrase: added to store/.env (not shown)"
fi
# A backup of the passphrase: without it the encrypted state cannot be read, ever. It is
# written once, readable by you only, and is in .gitignore.
# LAB SHORTCUT: a second copy in a local file. A real team keeps the passphrase in a
# secrets manager that is itself backed up.
if [ ! -f "$STORE_DIR/passphrase.backup" ]; then
  (
    umask 077
    sed -n 's/^export TF_VAR_state_passphrase=//p' "$STORE_ENV" \
      > "$STORE_DIR/passphrase.backup"
  )
  echo "passphrase backup: store/passphrase.backup (not shown). Without the"
  echo "passphrase the encrypted state cannot be read: keep a copy outside this"
  echo "folder, and never in git."
fi
# @end

# 3. The service's settings: where the objects go (a folder: the posix backend), where
#    it listens, and the keys. Written whole into a temporary file first, then moved
#    into place in one step: a run stopped half way (Ctrl-C, a sudo prompt that timed
#    out) leaves the old settings or none, never an empty or half-written file.
sudo install -d -m 700 "$STORE_DATA"
sudo install -d -m 755 "$(dirname "$STORE_CONF")"
tmp_conf=$(umask 077; mktemp)
trap 'rm -f "$tmp_conf"; sudo rm -f "$STORE_CONF.new"' EXIT
trap 'exit 130' INT TERM
cat > "$tmp_conf" <<CONF
$CONF_MARK
VGW_BACKEND=posix
VGW_BACKEND_ARG=$STORE_DATA
VGW_PORT=$STORE_LISTEN
ROOT_ACCESS_KEY_ID=$AWS_ACCESS_KEY_ID
ROOT_SECRET_ACCESS_KEY=$AWS_SECRET_ACCESS_KEY
CONF
# readable by root only; mv within one folder replaces the file at once
sudo install -m 600 "$tmp_conf" "$STORE_CONF.new"
sudo mv -f "$STORE_CONF.new" "$STORE_CONF"

# 4. Start it now and at every boot (the package ships the service versitygw@<name>),
#    then wait until it answers.
sudo systemctl enable versitygw@"$STORE_NAME" --quiet
sudo systemctl restart versitygw@"$STORE_NAME"
for _ in $(seq 30); do curl -s -o /dev/null "$STORE_URL" && break; sleep 1; done
state=$(systemctl is-active versitygw@"$STORE_NAME" || true)
echo "service: versitygw@$STORE_NAME is $state, on $STORE_URL"

# 5. The bucket for the state. 200: made now. 409: it is there already (from an earlier
#    run), which is fine.
code=$(s3 PUT "$BUCKET" -o /dev/null -w '%{http_code}')
case $code in
  200) echo "bucket: $BUCKET made" ;;
  409) echo "bucket: $BUCKET is there already" ;;
  *)   echo "bucket: $BUCKET could not be made (HTTP $code)" >&2; exit 1 ;;
esac
echo "data folder: $STORE_DATA (each object is a file in $STORE_DATA/$BUCKET)"
