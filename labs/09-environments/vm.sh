# vm.sh: a tiny helper for the lab. Load it with:  source vm.sh
# Two forms:
#   vm dev web-1 <command>   by environment and name: runs the command on dev's web-1
#   (the address comes from that
#                            environment's tofu output web_ips; the environments are in
#                            envs/)
#   vm <command>             by address: runs the command on the VM whose address is in
#   $ip (as in unit 1)
# Needs: the key file lab_key in this folder, and jq for the name form. Works in bash
# and zsh. Run it from the lab folder.

vm() {
  local to="${ip:-}" found
  # Are the first two words an environment and a name in its fleet? Then use that VM's
  # address.
  if [ -d "envs/${1:-}" ]; then
    found=$(tofu -chdir="envs/$1" output -json web_ips 2>/dev/null |
      jq -r --arg n "${2:-}" '.[$n] // empty' 2>/dev/null)
    if [ -n "$found" ]; then to=$found; shift 2; fi
  fi

  # -i lab_key                   log in with the private key we generated
  # LogLevel=ERROR               hide the "Permanently added" warning
  # Every rebuilt lab VM gets new host keys. For real servers keep checking on.
  # StrictHostKeyChecking=no     do not ask "are you sure?" on first connect
  # UserKnownHostsFile=/dev/null do not save the host key (the VM is throwaway)
  # LAB SHORTCUT: host-key checking is off and no host key is kept.
  ssh -i lab_key \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR \
    "learner@$to" "$@"
}
