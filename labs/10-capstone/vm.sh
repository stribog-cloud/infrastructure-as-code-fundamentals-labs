# vm.sh: a tiny helper for the lab. Load it with:  source vm.sh
# Two forms:
#   vm db <command>      by name: runs the command on db (the address comes from tofu
#   output ips: lb, web-1, web-2, db) vm <command>         by address: runs the command
#   on the VM whose address is in $ip (as in unit 1)
# Needs: the key file lab_key in this folder, and jq for the name form. Works in bash
# and zsh. Run it from the lab folder.

vm() {
  local to="${ip:-}" found
  # Is the first word the name of one of the machines? Then use that VM's address.
  found=$(tofu output -json ips 2>/dev/null |
    jq -r --arg n "${1:-}" '.[$n] // empty' 2>/dev/null)
  if [ -n "$found" ]; then to=$found; shift; fi

  # LAB SHORTCUT: host-key checking is off, because every rebuilt lab VM gets new
  # host keys. For real servers keep it on and keep known_hosts.
  # -i lab_key                   log in with the private key we generated
  # StrictHostKeyChecking=no     do not ask "are you sure?" on first connect
  # UserKnownHostsFile=/dev/null do not save the host key (the VM is throwaway)
  # LogLevel=ERROR               hide the "Permanently added" warning
  ssh -i lab_key \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR \
    "learner@$to" "$@"
}
