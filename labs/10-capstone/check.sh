#!/usr/bin/env bash
# Usage: ./check.sh   The capstone's final assessment. Run it in this folder after tofu
# apply and the playbook. Read-only: it creates and changes nothing (it reads the state,
# libvirt and a plan, and asks the machines; the playbook runs with --check, which only
# looks). Prints PASS or FAIL for each check, then RESULT. What it proves: the load
# balancer answers from every web server in turn; every web server logs in to the
# database by name; the database refuses the load balancer; the database has no
# front-network address; the back network has no way out; a second playbook run would
# change nothing; the code, the state and the machines agree.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, store/ and .terraform live in this folder
source ./vm.sh              # defines vm(): ssh to a machine, by name (vm db <command>)
[ -f store/.env ] && source store/.env    # the store's keys, for tofu (never printed)
fail=0

check() { # check <label> <command...>
  local label=$1; shift
  if out=$("$@" 2>&1); then
    echo "PASS  $label"
    [ -n "$out" ] && echo "$out" | head -n 4 | sed 's/^/      /'
  else
    echo "FAIL  $label"; echo "$out" | head -n 4 | sed 's/^/      /'; fail=1
  fi
}

ips_json=$(tofu output -json ips) ||
  { echo "FAIL  tofu output ips (run tofu apply first)"; echo "RESULT: FAIL"; exit 1; }
webs=$(tofu output -json web_ips | jq -r 'keys[]')
count=$(echo "$webs" | grep -c .)
lb_ip=$(tofu output -raw lb_ip)
# cap-back: the prefix is cap
prefix=$(tofu output -raw back_network); prefix=${prefix%-back}

# The machines boot before ssh answers: wait for each one, up to 5 minutes.
for n in $(echo "$ips_json" | jq -r 'keys[]'); do
  for _ in $(seq 60); do vm "$n" true 2>/dev/null && break; sleep 5; done
done

# 1. The load balancer, from outside: ask it 2 x (number of web servers) times. Every
#    web server must answer, in turn: each run of <count> answers in a row names every
#    web server once.
in_turn() {
  local answers
  answers=$(for _ in $(seq $((2 * count))); do
    curl -fs --max-time 5 "http://$lb_ip" |
      sed -n 's|.*Hello from \([a-z0-9-]*\).*|\1|p'
  done)
  echo "answers: $(echo $answers)"
  local want
  want=$(echo "$webs" | sort | tr '\n' ' ')
  [ "$(echo "$answers" | head -n "$count" | sort | tr '\n' ' ')" = "$want" ] &&
  [ "$(echo "$answers" | tail -n "$count" | sort | tr '\n' ' ')" = "$want" ]
}
check "lb ($lb_ip) answers from every web server in turn"       in_turn

# 2. Every web server logs in to the database by name ("db", from the back network's
#    DNS) and runs one query. -w: never ask for a password (it comes from ~/.pgpass); a
#    missing password fails instead of waiting.
for n in $webs; do
  check "$n: psql -h db (by name) logs in and reads from the database" \
    vm "$n" \
      "getent hosts db && psql -h db -U app -d app -w -tA -c 'select 1' | grep -x 1"
done

# 3. The negative check: the same login from the load balancer must be refused, by
#    pg_hba.conf.
refused() {
  local out
  if out=$(vm lb "psql -h db -U app -d app -w -c 'select 1'" 2>&1)
  then echo "lb got in: $out"; return 1; fi
  echo "$out" | grep -m1 -o 'no pg_hba.conf entry for host "[0-9.]*"'
}
check "lb: the same login is refused by the database (pg_hba.conf)"  refused

# 4. The database is on the back network only: one card in libvirt, on the back network,
#    and no front address inside.
db_back_only() {
  local nets
  nets=$(virsh -c qemu:///system domiflist "$prefix-db" |
    awk 'NR > 2 && NF { print $3 }')
  echo "cards on: $(echo $nets)"
  [ "$nets" = "$prefix-back" ] && ! vm db ip -4 -o addr | grep -q ' 10\.20\.10\.'
}
check "db: on the back network only (no front-network address)"   db_back_only

# 5. The back network is isolated: a web server cannot reach the internet.
no_way_out() {
  ! vm "$(echo "$webs" | head -n 1)" curl -sI --max-time 5 \
    https://cloud-images.ubuntu.com > /dev/null && echo "no answer from outside"
}
check "$(echo "$webs" | head -n 1): no internet (the back network is isolated)" \
  no_way_out

# 6. A dry run of the playbook: every machine is already as the roles describe it.
dry_run_clean() {
  local out total
  out=$(cd ansible && ansible-playbook -i inventory.ini site.yml --check 2>&1) ||
    { echo "$out" | grep -E 'fatal|FAILED|ERROR|failed=[1-9]' | head -n 4; return 1; }
  total=$((count + 2))
  [ "$(echo "$out" | grep -cE 'changed=0 .*unreachable=0 .*failed=0')" -eq "$total" ] &&
    echo "all $total machines: changed=0"
}
check "ansible-playbook --check: nothing left to change"          dry_run_clean

# 7. The code, the state and the machines agree.
# exit code 0: no changes
no_drift() { tofu plan -detailed-exitcode -no-color > /dev/null && echo "No changes"; }
check "tofu plan: No changes"                                       no_drift

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
