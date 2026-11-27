# vm.sh: a tiny helper for the lab. Load it with:  source vm.sh
# Then  vm <command>  runs that command on the VM, over ssh.
# Needs: the VM's address in $ip, the key file lab_key in this folder.
# Works in bash and zsh. Run it from the lab folder.

vm() {
  # LAB SHORTCUT: no host-key check and no known_hosts file. Lab VMs are rebuilt on
  # the same address with new host keys, which ssh would refuse. Never for real servers.
  local opts=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null)
  # -i lab_key     log in with the private key we generated
  # IdentitiesOnly=yes use only that key: an ssh agent with many keys would be refused
  # LogLevel=ERROR hide the "Permanently added" warning
  ssh -i lab_key -o IdentitiesOnly=yes "${opts[@]}" -o LogLevel=ERROR "learner@$ip" "$@"
}
