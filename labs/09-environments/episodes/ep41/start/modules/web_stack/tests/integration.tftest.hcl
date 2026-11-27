# The integration test: it really builds, in libvirt. A network and one VM are created,
# the VM gets an address from the network's DHCP server, the assertions look at it, and
# when the run ends OpenTofu destroys what it created. Nothing is left in libvirt, and
# nothing is written to any state store: a test keeps its state in memory. It takes
# about a minute. It needs the lab host (libvirt, /dev/kvm) and the Ubuntu cloud image.
# Run it in this folder:  tofu init  then  tofu test
# -filter=tests/integration.tftest.hcl

# The real provider, not a mock: the same address the environments use.
provider "libvirt" {
  # TYPE HERE (1): where libvirt runs
  # values: uri = "qemu:///system"
}

# Names that cannot clash with an environment: itest-... and its own subnet,
# 10.20.99.0/24.
variables {
  name           = "itest"
  subnet         = "10.20.99.0/24"
  web            = ["web-1"]
  memory_mib     = 1024
  vcpu           = 1
  base_image     = "/var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img"
  ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakeKeyForTestsOnly tests-only"
}

# command = apply really builds it (it is the default; written out so you can see it).
run "the_vm_gets_an_address_in_its_subnet" {
  # TYPE HERE (2): this run really builds
  # values: command = apply

  assert {
    # TYPE HERE (3): the address starts with 10.20.99.
    # shape: condition = startswith(output.web_ips["web-1"], "10.20.99.")
    # shape: error_message = "<a sentence that names the subnet 10.20.99.0/24>"
  }

  assert {
    condition     = output.network_name == "itest-net"
    error_message = "the network must be named itest-net"
  }
}
