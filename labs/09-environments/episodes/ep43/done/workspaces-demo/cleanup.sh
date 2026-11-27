#!/usr/bin/env bash
# Usage: workspaces-demo/cleanup.sh [--yes]   Ends the workspaces demo in one command:
# destroys the demo network of every workspace (ws-default, ws-test, ...), deletes every
# workspace except default, removes the demo's state objects from the store (the keys
# under unit9/workspaces-demo and env:/<workspace>/unit9/workspaces-demo) and the files
# tofu init made here. It lists the workspaces first and asks for "yes" unless --yes.
# It touches nothing outside this folder and those keys: not dev, not prod. Safe to run
# twice. The store's keys come from ../store/.env (it is loaded here, in a subshell).
set -o pipefail
cd "$(dirname "$0")" || exit 1
env=../store/.env
tf() { ( set -a; source "$env"; set +a; tofu "$@" ); }

workspaces=""
if [ -f "$env" ] && [ -d .terraform ]; then
  workspaces=$(tf workspace list 2> /dev/null | tr -d '* ' | grep -v '^$')
fi
echo "== what this will remove"
if [ -n "$workspaces" ]; then
  for w in $workspaces; do echo "  workspace $w: its network ws-$w and its state"; done
else
  echo "  (no workspace found: the demo was not started, or it is already gone)"
fi
if [ "${1:-}" != "--yes" ]; then
  read -r -p "Type yes to remove the demo: " answer
  [ "$answer" = yes ] || { echo "nothing removed"; exit 1; }
fi

for w in $workspaces; do
  tf workspace select "$w" > /dev/null 2>&1
  tf destroy -auto-approve -input=false > /dev/null 2>&1 &&
    echo "destroyed the demo in workspace $w"
done
if [ -n "$workspaces" ]; then
  tf workspace select default > /dev/null 2>&1
  for w in $workspaces; do
    [ "$w" = default ] && continue
    tf workspace delete -force "$w" > /dev/null 2>&1 && echo "deleted workspace $w"
  done
fi
if [ -f "$env" ] && ../store/ls.sh > /dev/null 2>&1; then
  for key in $(../store/ls.sh | awk '/workspaces-demo/ {print $2}'); do
    ( cd .. && source store/lib.sh && s3 DELETE "$BUCKET/$key" -o /dev/null ) &&
      echo "removed $key from the store"
  done
fi
rm -rf .terraform .terraform.lock.hcl terraform.tfstate terraform.tfstate.backup
echo "the workspaces demo is gone"
