#!/usr/bin/env bash
# Usage: ./check.sh           The unit 7 practice check. Run it in this folder after the
#        ./check.sh --hint N  practice task is done. --hint 1, 2 or 3 prints that hint
#                             (one at a time; the same text is in HINTS.md).
# Read-only: it creates and changes nothing (it only reads the backend settings, the
# store, the state, lock.txt and a plan, and asks libvirt and the VM). Prints PASS or
# FAIL for each check, a "hint:" line under each FAIL, then RESULT. The practice task:
# move the state to a new key in the same bucket, practice/terraform.tfstate (change the
# key in backend.tf, then tofu init -migrate-state). Then web-2 is shut down behind
# OpenTofu's back:
#   virsh -c qemu:///system shutdown state-web-2
# Find the drift with a plan, and repair it with OpenTofu: the apply waits at its prompt
# in terminal 1, while terminal 2 runs  tofu plan 2>&1 | tee lock.txt  (it is refused).
set -uo pipefail
# backend.tf, store/, lab_key and .terraform live in this folder
cd "$(dirname "$0")"

if [ "${1:-}" = "--hint" ]; then
  case "${2:-}" in
    1) cat <<'EOF'
The check wants the state under a new key, web-2 repaired, and a saved refusal
that names the new key.
EOF
      ;;
    2) cat <<'EOF'
Change key in backend.tf and run tofu init -migrate-state; hold the repair apply
at its prompt in one terminal; save the refused plan's output with tee.
EOF
      ;;
    3) cat <<'EOF'
Terminal 2: source store/.env, then tofu plan 2>&1 | tee lock.txt; answer yes in
terminal 1 afterwards.
EOF
      ;;
    *) echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2 ;;
  esac
  exit 0
fi
# the store's keys, for tofu and the store scripts (never printed)
[ -f store/.env ] && source store/.env
fail=0

check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" >/dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}

new_key=practice/terraform.tfstate
old_key=lab/terraform.tfstate
# the libvirt name: the prefix state, then the name of the machine
web2=state-web-2
# .terraform/terraform.tfstate records the backend that tofu init set up: the one every
# tofu command uses.
in_use() { jq -r "$1" .terraform/terraform.tfstate; }
backend_tf_says_new_key() {
  grep -qE "^[[:space:]]*key[[:space:]]*=[[:space:]]*\"$new_key\"" backend.tf
}
init_uses_new_key() {
  [ "$(in_use .backend.type)" = s3 ] && [ "$(in_use .backend.config.key)" = "$new_key" ]
}
old_key_not_in_use() { [ "$(in_use .backend.config.key)" != "$old_key" ]; }
store_has_new_key() { store/ls.sh | grep -qE " $new_key\$"; }
state_has_fleet() {
  [ "$(tofu state list |
    grep -c '^module\.web\["web-[12]"\]\.libvirt_domain\.this$')" -eq 2 ]
}
# encryption is on in this folder (encryption.tf): the object at the new key must hold
# ciphertext (encrypted_data), and none of the plain values (demo_token)
state_is_encrypted() {
  local o
  o=$(store/cat.sh "$new_key") || return 1
  grep -q encrypted_data <<< "$o" && ! grep -q demo_token <<< "$o"
}
no_local_state() { [ ! -s terraform.tfstate ]; }
web2_running() { [ "$(virsh -c qemu:///system domstate "$web2")" = running ]; }
web2_answers() {
  local ip
  ip=$(tofu output -json web_ips | jq -r '.["web-2"]')
  { [ -n "$ip" ] && [ "$ip" != null ]; } || return 1
  # LAB SHORTCUT: no host-key check, no known_hosts file (as in vm.sh); never for real.
  [ "$(ssh -i lab_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10 \
    -o ConnectionAttempts=60 "learner@$ip" hostname)" = web-2 ]
}
# exit code 0: the code, the state and the VMs agree
no_drift() { tofu plan -detailed-exitcode -no-color > /dev/null; }
# lock.txt: the refused plan of terminal 2, saved with tee. The lock it names must be
# the one on the new key (a lock taken on the old key does not count).
# tofu writes the refusal with colours and a box ("│ " before every line) even into
# a pipe, as `tee` makes it: lock_saved drops both and reads the lines.
lock_saved() {
  local esc t; esc=$(printf '\033')
  t=$(sed -E -e "s/${esc}\[[0-9;?]*[A-Za-z]//g" \
    -e 's/^(│|[[:space:]])+//' lock.txt) || return 1
  grep -q 'Error acquiring the state lock' <<< "$t" &&
    grep -qE '^Lock Info' <<< "$t" &&
    grep -qE '^ID:[[:space:]]+[0-9a-f-]{8,}' <<< "$t" &&
    grep -qE "^Path:[[:space:]]+tfstate/$new_key\$" <<< "$t"
}

check "backend.tf: the key is $new_key" \
  "tested: backend.tf has key = \"$new_key\"; read backend.tf" \
  backend_tf_says_new_key
check "tofu init set up the S3 backend with the key $new_key" \
  "tested: .terraform/terraform.tfstate names the new key; tofu init -migrate-state" \
  init_uses_new_key
check "the old key ($old_key) is not the one in use" \
  "tested: the backend in use is not the old key; read .terraform/terraform.tfstate" \
  old_key_not_in_use
check "the store lists $new_key" \
  "tested: store/ls.sh lists $new_key; source store/.env first" \
  store_has_new_key
check "the object at $new_key is encrypted" \
  "tested: store/cat.sh $new_key shows encrypted_data (encryption.tf)" \
  state_is_encrypted
check "the state at the new key holds web-1 and web-2" \
  "tested: tofu state list shows both module.web copies; source store/.env first" \
  state_has_fleet
check "no local state file in use" \
  "tested: terraform.tfstate here is empty or missing; ls -l terraform.tfstate*" \
  no_local_state
check "web-2 is running" \
  "tested: virsh -c qemu:///system domstate $web2 prints running" \
  web2_running
check "web-2 answers over ssh, and its hostname is web-2" \
  "tested: ssh to web-2 prints its hostname; is the VM up?" \
  web2_answers
check "tofu plan: No changes (the drift is repaired)" \
  "tested: tofu plan -detailed-exitcode exits 0; run tofu plan, read what is left" \
  no_drift
check "lock.txt: the refused plan names the lock on $new_key" \
  "tested: lock.txt: the lock error, an ID, and the new key as Path" \
  lock_saved

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
