#!/usr/bin/env bash
# Usage: ./check.sh   The unit 7 practice check. Run it in this folder after the
# practice task is done. Read-only: it creates and changes nothing (it only reads the
# backend settings, the store, the state and a plan, and asks libvirt and the VM).
# Prints PASS or FAIL for each check, then RESULT. The practice task: move the state to
# a new key in the same bucket, practice/terraform.tfstate (change the key in
# backend.tf, then tofu init -migrate-state). Then web-2 is shut down behind OpenTofu's
# back:
#   virsh -c qemu:///system shutdown state-web-2
# Find the drift with a plan, and repair it with OpenTofu.
set -uo pipefail
# backend.tf, store/, lab_key and .terraform live in this folder
cd "$(dirname "$0")"
# the store's keys, for tofu and the store scripts (never printed)
[ -f store/.env ] && source store/.env
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "$out" | head -n 3 | sed 's/^/      /'; fail=1; fi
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
no_local_state() { [ ! -s terraform.tfstate ]; }
web2_running() { [ "$(virsh -c qemu:///system domstate "$web2")" = running ]; }
web2_answers() {
  local ip
  ip=$(tofu output -json web_ips | jq -r '.["web-2"]')
  { [ -n "$ip" ] && [ "$ip" != null ]; } || return 1
  [ "$(ssh -i lab_key -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR -o ConnectTimeout=10 -o ConnectionAttempts=60 \
    "learner@$ip" hostname)" = web-2 ]
}
# exit code 0: the code, the state and the VMs agree
no_drift() { tofu plan -detailed-exitcode -no-color > /dev/null; }

check "backend.tf: the key is $new_key"                          backend_tf_says_new_key
check "tofu init set up the S3 backend with the key $new_key"    init_uses_new_key
check "the old key ($old_key) is not the one in use"             old_key_not_in_use
check "the store lists $new_key"                                 store_has_new_key
check "the state at the new key holds web-1 and web-2"           state_has_fleet
check "no local state file in use"                               no_local_state
check "web-2 is running"                                         web2_running
check "web-2 answers over ssh, and its hostname is web-2"        web2_answers
check "tofu plan: No changes (the drift is repaired)"            no_drift

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
