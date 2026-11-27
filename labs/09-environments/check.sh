#!/usr/bin/env bash
# Usage: ./check.sh   The unit 9 practice check. Run it in this folder after the
# practice task is done. Read-only: it creates and changes nothing (it reads the files,
# runs the mocked tests, asks libvirt, the store and the VMs, and makes plans). Prints
# PASS or FAIL for each check, then RESULT. The practice task: QA needs a second web
# server in dev. In envs/dev/dev.auto.tfvars add "web-2" to web. Run tofu test in
# envs/dev: the dev test fails, because it says dev has exactly one web server. That is
# the test doing its job: the change is deliberate, so change the test to say two (the
# run dev_has_one_web_server in envs/dev/tests/dev.tftest.hcl). Run tofu test again (it
# passes), apply dev, and leave prod alone: prod must not change.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, envs/ and store/ live in this folder
source ./vm.sh              # defines vm(): ssh to a VM, by environment and name
[ -f store/.env ] && source store/.env    # the store's keys, for tofu (never printed)
fail=0
virsh() { command virsh -c qemu:///system "$@"; }

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then echo "PASS  $label"
  else echo "FAIL  $label"; echo "$out" | head -n 3 | sed 's/^/      /'; fail=1; fi
}

tfvars_has_two() {
  grep -E '^web *=' envs/dev/dev.auto.tfvars | grep -q '"web-1"' &&
    grep -E '^web *=' envs/dev/dev.auto.tfvars | grep -q '"web-2"'
}
dev_test_says_two() { grep -qE 'web-2|== 2' envs/dev/tests/dev.tftest.hcl; }
# the mocked tests of one environment
tests_pass() { (cd "envs/$1" && tofu test) | tail -n 3; }
# exit 0: code, state and VMs agree
no_changes() { tofu -chdir="envs/$1" plan -detailed-exitcode -no-color > /dev/null; }
web_names=$(tofu -chdir=envs/dev output -json web_ips 2>/dev/null | jq -r 'keys[]')
dev_vms() {
  [ "$(echo $web_names)" = "web-1 web-2" ] && for n in $web_names
  do [ "$(virsh domstate "dev-$n")" = running ] || return 1; done
}
wait_ssh() {
  local n
  for n in $web_names; do
    for _ in $(seq 48); do vm dev "$n" true 2>/dev/null && break; sleep 5; done
  done
}
# A new VM answers ssh before cloud-init has installed nginx: ask for the page until it
# answers, for up to 4 minutes.
pages() {
  local n ip
  for n in $web_names; do
    ip=$(tofu -chdir=envs/dev output -json web_ips | jq -r --arg n "$n" '.[$n]')
    for _ in $(seq 48); do curl -fs "http://$ip" | grep -q "Hello from $n in dev" &&
      continue 2; sleep 5; done
    return 1
  done
}
prod_untouched() {
  [ "$(tofu -chdir=envs/prod output -json web_ips | jq -r 'keys | join(" ")')" \
    = "web-1 web-2" ] &&
    grep -q 'web *= *\["web-1", "web-2"\]' envs/prod/prod.auto.tfvars
}
two_keys() {
  store/ls.sh | grep -qE ' unit9/dev/terraform.tfstate$' &&
    store/ls.sh | grep -qE ' unit9/prod/terraform.tfstate$'
}

check "envs/dev/dev.auto.tfvars: web is web-1 and web-2"       tfvars_has_two
check "dev test: says dev has web-1 and web-2"                  dev_test_says_two
check "tofu test passes in envs/dev"                            tests_pass dev
check "tofu test passes in envs/prod"                           tests_pass prod
check "virsh: dev-web-1 and dev-web-2 are running"              dev_vms
wait_ssh
check "both dev pages say hello (from outside)"                 pages
check "tofu plan in envs/dev: No changes"                       no_changes dev
check "prod is untouched: web-1 and web-2, plan: No changes"    prod_untouched
check "tofu plan in envs/prod: No changes"                      no_changes prod
check "the store holds the state of both environments"          two_keys

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
