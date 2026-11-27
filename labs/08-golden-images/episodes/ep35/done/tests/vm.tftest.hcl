# Plan-only checks: no VM and no network is created.
run "web_shape" {
  command = plan

  assert {
    condition     = keys(module.web) == ["web-1", "web-2"]
    error_message = "With the default value, the machines must be web-1 and web-2"
  }

  # The name output of a module copy: the libvirt name of its VM.
  assert {
    condition     = alltrue([for key, m in module.web : m.name == "golden-${key}"])
    error_message = "Every VM must be named golden-<name>"
  }

  assert {
    condition     = startswith(libvirt_network.lab.name, "golden-")
    error_message = "Every object name must start with golden-"
  }
}

# The same code, four names: four copies of the module.
run "four_vms" {
  command = plan

  variables {
    web = ["web-1", "web-2", "web-3", "web-4"]
  }

  assert {
    condition     = length(module.web) == 4
    error_message = "Four names must give four copies of the module"
  }
}

# Five names break the validation rule: the plan must stop with its error message.
run "too_many" {
  command = plan

  variables {
    web = ["web-1", "web-2", "web-3", "web-4", "web-5"]
  }

  expect_failures = [var.web]
}

run "network_shape" {
  command = plan

  assert {
    condition = (
      libvirt_network.lab.ips[0].address == "10.20.8.1" &&
      libvirt_network.lab.forward.mode == "nat"
    )
    error_message = "The network must be a NAT network on 10.20.8.0/24"
  }
}

# Unit 8: by default the VM disks start from the golden image (Packer's v1), not from
# the plain cloud image.
run "golden_base" {
  command = plan

  assert {
    condition = (
      var.base_image == "/var/lib/libvirt/images/golden-ubuntu-26.04-v1.qcow2"
    )
    error_message = "Every VM must start from golden-ubuntu-26.04-v1.qcow2"
  }
}
