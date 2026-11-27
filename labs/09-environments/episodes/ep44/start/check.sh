#!/usr/bin/env bash
# Usage: ./check.sh           The unit 9 practice check. Run it in this folder after the
#        ./check.sh --hint N  practice task is done. --hint 1, 2 or 3 prints that hint
#                             of the ladder (open one at a time).
# Read-only on your folder: it creates and changes nothing here (it reads the files,
# runs the mocked tests, asks libvirt, the store and the VMs, and makes plans; one check
# works on a throwaway copy under /tmp, removed at the end). Prints PASS or FAIL for
# each check, a "hint:" line under each FAIL, then RESULT. The practice task: QA needs a
# second web server in dev. In envs/dev/dev.auto.tfvars add "web-2" to web. Run tofu
# test in envs/dev: the dev test fails, because it says dev has exactly one web
# server. That is the test doing its job: the change is deliberate, so change the test
# to say two (the run dev_has_one_web_server in envs/dev/tests/dev.tftest.hcl). Run
# tofu test again (it passes), apply dev, and leave prod alone: prod must not change.
# Last, add one more run to the dev test that asserts dev has at most three web
# servers: a run that can fail.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, envs/ and store/ live in this folder
# shellcheck disable=SC1091
source ./vm.sh              # the vm helper: wait_ssh below calls it

hints=(
  "The check wants dev with two web servers, a dev test that says two, one more test
run that limits the web servers and can fail, and prod untouched."
  "Settings: envs/dev/dev.auto.tfvars; tests: envs/dev/tests/dev.tftest.hcl; a new run
copies the shape of the others and asserts on output.settings."
  "A run has the shape of the others: command = plan and an assert block. The
condition compares how many web servers output.settings lists with a number, and
the error_message says what is wrong."
)
if [ "${1:-}" = "--hint" ]; then
  n="${2:-}"
  case "$n" in
    1 | 2 | 3)
      h=${hints[$((n - 1))]}
      echo "hint $n: ${h//$'\n'/ }" | fold -s -w 80 | sed 's/ *$//'; exit 0 ;;
  esac
  echo "usage: ./check.sh --hint 1|2|3" >&2; exit 2
fi
fail=0
virsh() { command virsh -c qemu:///system "$@"; }

check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" >/dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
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

# The new run must be able to fail. In a throwaway copy of dev, only the runs that are
# new (not the four of the lab, not the one you changed) are kept and dev is given four
# web servers.
# The test must pass before the change and fail after it: a run whose condition can
# never be false would not fail, and with no new run nothing is left to fail.
keep_new_runs() { # keep_subnet_runs <test file>
  python3 -I - "$1" <<'PYEND'
import re, sys

path = sys.argv[1]
text = open(path).read()
pattern = re.compile(r'^run "([^"]+)" \{.*?^\}\n', re.M | re.S)
head = text[:pattern.search(text).start()]
old = {"dev_has_one_web_server", "dev_has_two_web_servers", "dev_is_small",
       "dev_names_start_with_dev", "dev_has_its_own_subnet"}
keep = [m.group(0) for m in pattern.finditer(text) if m.group(1) not in old]
if not keep:
    sys.exit(1)
open(path, "w").write(head + "\n".join(keep))
PYEND
}
new_run_can_fail() {
  local t rc
  t=$(mktemp -d /tmp/check9.XXXXXX)
  mkdir -p "$t/envs"
  cp -r envs/dev "$t/envs/dev"; cp -r modules "$t/modules"
  rm -rf "$t/envs/dev/.terraform" "$t/envs/dev/backend.tf"
  keep_new_runs "$t/envs/dev/tests/dev.tftest.hcl" || { rm -rf "$t"; return 1; }
  (cd "$t/envs/dev" && tofu init -input=false >/dev/null 2>&1 &&
    tofu test >/dev/null 2>&1 &&
    sed -i 's|^web .*|web = ["web-1", "web-2", "web-3", "web-4"]|' dev.auto.tfvars &&
    ! tofu test >/dev/null 2>&1)
  rc=$?
  rm -rf "$t"
  return $rc
}

check "envs/dev/dev.auto.tfvars: web is web-1 and web-2" \
  "tested: web in dev.auto.tfvars holds web-1 and web-2; read that file" \
  tfvars_has_two
check "dev test: says dev has web-1 and web-2" \
  "tested: dev.tftest.hcl says web-2 or == 2; read the run dev_has_one_web_server" \
  dev_test_says_two
check "tofu test passes in envs/dev" \
  "tested: tofu test passes in envs/dev; run it and read the message" \
  tests_pass dev
check "tofu test passes in envs/prod" \
  "tested: tofu test passes in envs/prod; run it and read the message" \
  tests_pass prod
check "virsh: dev-web-1 and dev-web-2 are running" \
  "tested: dev-web-1 and dev-web-2 are running; apply dev after the test passes" \
  dev_vms
wait_ssh
check "both dev pages say hello (from outside)" \
  "tested: both dev pages say hello; cloud-init needs a minute, ask with curl" \
  pages
check "tofu plan in envs/dev: No changes" \
  "tested: tofu -chdir=envs/dev plan exits 0; run it and read what is left" \
  no_changes dev
check "prod is untouched: web-1 and web-2, plan: No changes" \
  "tested: prod still has web-1 and web-2 and its prod.auto.tfvars is unchanged" \
  prod_untouched
check "tofu plan in envs/prod: No changes" \
  "tested: tofu -chdir=envs/prod plan exits 0; prod must not change" \
  no_changes prod
check "the store holds the state of both environments" \
  "tested: store/ls.sh lists unit9/dev/ and unit9/prod/ state objects" \
  two_keys
check "dev test: a new run that limits the web servers and can fail" \
  "tested: dev with four web servers must fail tofu test; read dev.tftest.hcl" \
  new_run_can_fail

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
