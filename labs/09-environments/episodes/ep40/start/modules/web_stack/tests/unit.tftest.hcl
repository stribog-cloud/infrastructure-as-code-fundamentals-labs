# Unit tests of the web stack: fast, no VM and no network created. They run against a
# mock provider, so they check the stack's own logic (names, counts, the addresses
# worked out from the subnet, the rules on the inputs) and nothing about libvirt. The
# integration test (integration.tftest.hcl) is the one that asks libvirt.
# Run them in this folder:  tofu init  then  tofu test -filter=tests/unit.tftest.hcl
mock_provider "libvirt" {}

# Values every run below needs. A run can change any of them in its own variables block.
variables {
  name           = "unit"
  subnet         = "10.99.1.0/24"
  web            = ["web-1", "web-2"]
  memory_mib     = 1024
  vcpu           = 1
  base_image     = "/var/lib/libvirt/images/test.img"
  ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakeKeyForTestsOnly tests-only"
}

run "one_vm_for_each_name" {
  command = plan

  assert {
    condition     = length(module.web) == 2
    error_message = "two names must give two web servers"
  }
}

# The module's name output is the libvirt name of the VM.
run "names_carry_the_environment" {
  command = plan

  assert {
    condition     = alltrue([for m in module.web : startswith(m.name, "unit-")])
    error_message = "every VM name must start with the environment's name, unit-"
  }

  assert {
    condition     = libvirt_network.this.name == "unit-net"
    error_message = "the network must be named after the environment: unit-net"
  }
}

# The addresses are worked out from the subnet input: for 10.99.1.0/24 the host side is
# 10.99.1.1 and the DHCP range 100 to 199.
run "network_follows_the_subnet" {
  command = plan

  assert {
    condition = (
      libvirt_network.this.ips[0].address == "10.99.1.1" &&
      libvirt_network.this.ips[0].prefix == 24
    )
    error_message = "the network's address: first of the subnet, with a /24 prefix"
  }

  assert {
    condition = (
      libvirt_network.this.ips[0].dhcp.ranges[0].start == "10.99.1.100" &&
      libvirt_network.this.ips[0].dhcp.ranges[0].end == "10.99.1.199"
    )
    error_message = "the DHCP range must be .100 to .199 of the subnet"
  }
}

# The same stack with the numbers a second environment would give: a different name,
# another subnet, one server.
run "another_environment_gets_other_names_and_addresses" {
  command = plan

  variables {
    name   = "other"
    subnet = "10.99.2.0/24"
    web    = ["web-1"]
  }

  assert {
    condition = (
      libvirt_network.this.name == "other-net" &&
      libvirt_network.this.ips[0].address == "10.99.2.1"
    )
    error_message = "a second environment gets its own network name and addresses"
  }

  assert {
    condition     = keys(module.web) == ["web-1"]
    error_message = "one name must give one web server"
  }
}

# A subnet outside 10.x.y.0/24 breaks the validation rule: the plan must stop with its
# error message.
run "subnet_must_be_private" {
  command = plan

  variables {
    subnet = "192.168.1.0/24"
  }

  expect_failures = [var.subnet]
}

# Five names break the other rule.
run "too_many_servers" {
  # TYPE HERE (1): a plan, not an apply
  # values: command = plan

  variables {
    # TYPE HERE (2): five names: one more than the rule allows
    # shape: web = ["web-1", "web-2", "web-3", "web-4", "web-5"]
  }

  # TYPE HERE (3): the run passes only if the rule on var.web refuses the names
  # shape: expect_failures = [var.web]
}
