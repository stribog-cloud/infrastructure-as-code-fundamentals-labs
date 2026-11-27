#!/usr/bin/env bash
# Usage: ./check.sh           The capstone's final assessment, and the practice check.
#        ./check.sh --hint N  prints hint N (1, 2 or 3) of the practice, one at a time;
#                             the text is also in solutions/10-capstone/HINTS.md.
# Run it in this folder after tofu apply and the playbook. Read-only: it creates and
# changes nothing (it reads the state, libvirt and a plan, and asks the machines; the
# playbook runs with --check, which only looks). Prints PASS or FAIL for each check, a
# "hint:" line under each FAIL, then RESULT. Eight checks are the final assessment: the
# load balancer answers from every web server in turn; every web server logs in to the
# database by name; the database refuses the load balancer; the database has no
# front-network address; the back network has no way out; a second playbook run would
# change nothing; the code, the state and the machines agree. Seven more check the
# practice task: a fifth machine, report, on the back network, with its own role and a
# pg_hba.conf line, while the load balancer is still refused.
set -uo pipefail
cd "$(dirname "$0")"        # vm.sh, lab_key, store/ and .terraform live in this folder

hints=(
  "The check wants a fifth machine on the back network that can read the database
while the load balancer is still refused."
  "Five places hold a gap, each next to a block that works: a module call like the
database's, an inventory group of its own, a play like the web servers' play, a role
that writes .pgpass and a small script, and the database's list of allowed hosts."
  "Copy the shape of the neighbour and change its name, group and address. The role's
two gaps are the same two things the web role does for psql: a password file for the
login, and a one-line script that runs one query. The allowed-hosts template loops over
a list of hosts: the new group must be in that list. Write the inventory again, then run
the playbook."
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
source ./vm.sh              # defines vm(): ssh to a machine, by name (vm db <command>)
[ -f store/.env ] && source store/.env    # the store's keys, for tofu (never printed)
fail=0

check() { # check <label> <hint> <command...>
  local label=$1 hint=$2; shift 2
  if "$@" >/dev/null 2>&1; then echo "PASS  $label"
  else echo "FAIL  $label"; echo "hint: $hint"; fail=1; fi
}

ips_json=$(tofu output -json ips) ||
  { echo "FAIL  tofu output ips (run tofu apply first)"; echo "RESULT: FAIL"; exit 1; }
webs=$(tofu output -json web_ips | jq -r 'keys[]')
count=$(echo "$webs" | grep -c .)
lb_ip=$(tofu output -raw lb_ip)
# cap-back: the prefix is cap
prefix=$(tofu output -raw back_network); prefix=${prefix%-back}
machines=$(echo "$ips_json" | jq -r 'keys | length')

# The machines boot before ssh answers: wait for each one, up to 5 minutes.
for n in $(echo "$ips_json" | jq -r 'keys[]'); do
  for _ in $(seq 60); do vm "$n" true 2>/dev/null && break; sleep 5; done
done

# 1. The load balancer, from outside: ask it 2 x (number of web servers) times. Every
#    web server must answer, in turn: each run of <count> answers in a row names every
#    web server once.
in_turn() {
  local answers want
  answers=$(for _ in $(seq $((2 * count))); do
    curl -fs --max-time 5 "http://$lb_ip" |
      sed -n 's|.*Hello from \([a-z0-9-]*\).*|\1|p'
  done)
  want=$(echo "$webs" | sort | tr '\n' ' ')
  [ "$(echo "$answers" | head -n "$count" | sort | tr '\n' ' ')" = "$want" ] &&
  [ "$(echo "$answers" | tail -n "$count" | sort | tr '\n' ' ')" = "$want" ]
}
check "lb ($lb_ip) answers from every web server in turn" \
  "tested: curl http://$lb_ip, $((2 * count)) times, names every web server in turn" \
  in_turn

# 2. Every web server logs in to the database by name ("db", from the back network's
#    DNS) and runs one query. -w: never ask for a password (it comes from ~/.pgpass); a
#    missing password fails instead of waiting.
for n in $webs; do
  check "$n: psql -h db (by name) logs in and reads from the database" \
    "tested: psql -h db -U app -d app from $n; read roles/web and pg_hba.conf.j2" \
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
check "lb: the same login is refused by the database (pg_hba.conf)" \
  "tested: psql from lb to db is refused by pg_hba.conf; read pg_hba.conf.j2" \
  refused

# 4. The database is on the back network only: one card in libvirt, on the back network,
#    and no front address inside.
db_back_only() {
  local nets
  nets=$(virsh -c qemu:///system domiflist "$prefix-db" |
    awk 'NR > 2 && NF { print $3 }')
  [ "$nets" = "$prefix-back" ] && ! vm db ip -4 -o addr | grep -q ' 10\.20\.10\.'
}
check "db: on the back network only (no front-network address)" \
  "tested: virsh domiflist cap-db shows one card, on cap-back; read main.tf" \
  db_back_only

# 5. The back network is isolated: a web server cannot reach the internet.
first_web=$(echo "$webs" | head -n 1)
no_way_out() {
  ! vm "$first_web" curl -sI --max-time 5 https://cloud-images.ubuntu.com > /dev/null
}
check "$first_web: no internet (the back network is isolated)" \
  "tested: curl from $first_web to the internet fails; read the back network" \
  no_way_out

# 6. A dry run of the playbook: every machine is already as the roles describe it.
dry_run_clean() {
  local out
  out=$(cd ansible && ansible-playbook -i inventory.ini site.yml --check 2>&1) ||
    return 1
  [ "$(echo "$out" | grep -cE 'changed=0 .*unreachable=0 .*failed=0')" -eq "$machines" ]
}
check "ansible-playbook --check: nothing left to change" \
  "tested: changed=0 on all $machines machines; run the playbook, read the recap" \
  dry_run_clean

# 7. The code, the state and the machines agree.
no_drift() { tofu plan -detailed-exitcode -no-color > /dev/null; }
check "tofu plan: No changes" \
  "tested: tofu plan -detailed-exitcode exits 0; run tofu plan, read what is left" \
  no_drift

# The practice task: the report machine.
report="$prefix-report"
report_up() { [ "$(virsh -c qemu:///system domstate "$report")" = running ]; }
check "$report is running" \
  "tested: virsh -c qemu:///system domstate $report prints running; read main.tf" \
  report_up

report_back_only() {
  local nets
  nets=$(virsh -c qemu:///system domiflist "$report" | awk 'NR > 2 && NF { print $3 }')
  [ "$nets" = "$prefix-back" ] && ! vm report ip -4 -o addr | grep -q ' 10\.20\.10\.'
}
check "report: one card, on the back network, no front address" \
  "tested: $report has one card on $prefix-back and no 10.20.10.x address" \
  report_back_only

report_no_internet() {
  echo "$ips_json" | jq -e 'has("report")' > /dev/null &&
    ! vm report curl -sI --max-time 5 https://cloud-images.ubuntu.com > /dev/null
}
check "report: no internet (the back network is isolated)" \
  "tested: report exists and cannot reach the internet; which network is it on?" \
  report_no_internet

report_role_only() {
  local out
  out=$(vm report "systemctl is-active nginx postgresql" 2>&1 | tr '\n' ' ')
  [ "$out" = "inactive inactive " ]
}
check "report: runs only what its role switched on (nginx, PostgreSQL off)" \
  "tested: nginx and postgresql are inactive on report; which group is it in?" \
  report_role_only

report_reads_db() { vm report db-report | grep -qxE '[0-9]+'; }
check "report: db-report prints a number (it reads the database)" \
  "tested: db-report on report prints a number; read roles/report, pg_hba.conf.j2" \
  report_reads_db

pg_hba_lists() {
  local conf want lb_back
  conf=$(vm db "sudo cat /etc/postgresql/*/main/pg_hba.conf") || return 1
  want=$(echo "$ips_json" | jq -r '.report // empty')
  lb_back=$(tofu output -raw lb_back_ip)
  [ -n "$want" ] &&
    [ "$(echo "$conf" | grep -cE '^host +app +app ')" -eq $((count + 1)) ] &&
    echo "$conf" | grep -qE "^host +app +app +$want/32" &&
    ! echo "$conf" | grep -qE "^host +app +app +$lb_back/32"
}
check "db: pg_hba.conf lets in the web servers and report, not lb" \
  "tested: pg_hba.conf has one app line for each web server and report, not lb" \
  pg_hba_lists

five_clean() {
  [ "$machines" -eq $((count + 3)) ] && dry_run_clean
}
check "ansible-playbook --check: changed=0 on all $((count + 3)) machines" \
  "tested: $((count + 3)) machines, all changed=0; run the playbook, read the recap" \
  five_clean

if [ "$fail" -eq 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; exit 1; fi
