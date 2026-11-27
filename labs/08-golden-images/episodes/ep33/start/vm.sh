# vm.sh: a tiny helper for the lab. Load it with:  source vm.sh
# Two forms:
#   vm web-3 <command>   by name: runs the command on web-3 (the address comes from
#                        tofu output web_ips)
#   vm <command>         by address: runs the command on the VM whose address is in
#                        $ip (as in unit 1)
# Needs: the key file lab_key in this folder, and jq for the name form. Works in bash
# and zsh. Run it from the lab folder.

vm() {
  local to="${ip:-}" found
  # Is the first word a name in the fleet? Then use that VM's address.
  found=$(tofu output -json web_ips 2>/dev/null |
    jq -r --arg n "${1:-}" '.[$n] // empty' 2>/dev/null)
  if [ -n "$found" ]; then to=$found; shift; fi

  # LAB SHORTCUT: no host-key check and no known_hosts file. Lab VMs are rebuilt on
  # the same address with new host keys, which ssh would refuse. Never for real servers.
  local opts=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null)
  # -i lab_key     log in with the private key we generated
  # IdentitiesOnly=yes use only that key: an ssh agent with many keys would be refused
  # LogLevel=ERROR hide the "Permanently added" warning
  ssh -i lab_key -o IdentitiesOnly=yes "${opts[@]}" -o LogLevel=ERROR "learner@$to" "$@"
}
