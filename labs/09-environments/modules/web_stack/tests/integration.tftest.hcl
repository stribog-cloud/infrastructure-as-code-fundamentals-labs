# The integration test: it really builds, in libvirt. A network and one VM are created, the VM gets an address from the
# network's DHCP server, the assertions look at it, and when the run ends OpenTofu destroys what it created. Nothing
# is left in libvirt, and nothing is written to any state store: a test keeps its state in memory.
# It takes about a minute. It needs the lab host (libvirt, /dev/kvm) and the Ubuntu cloud image.
# Run it in this folder:  tofu init  then  tofu test -filter=tests/integration.tftest.hcl

# The real provider, not a mock: the same address the environments use.
provider "libvirt" {
  uri = "qemu:///system"
}

# Names that cannot clash with an environment: itest-... and its own subnet, 10.20.99.0/24.
variables {
  name           = "itest"
  subnet         = "10.20.99.0/24"
  web            = ["web-1"]
  memory_mib     = 1024
  vcpu           = 1
  base_image     = "/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
  ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakeKeyForTestsOnlyNotARealKeyNothingLogsInWithIt tests-only"
}

run "the_vm_gets_an_address_in_its_subnet" {
  command = apply # really build it (the default; written out so you can see it)

  assert {
    condition     = startswith(output.web_ips["web-1"], "10.20.99.")
    error_message = "web-1 must get an address from the network's own subnet, 10.20.99.0/24; it got ${output.web_ips["web-1"]}"
  }

  assert {
    condition     = output.network_name == "itest-net"
    error_message = "the network must be named itest-net"
  }
}
