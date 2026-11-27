# Plan-only checks: no VM and no network is created.
run "fleet_shape" {
  command = plan

  assert {
    condition     = keys(libvirt_domain.web) == ["web-1", "web-2"]
    error_message = "With the default value, the fleet must be web-1 and web-2"
  }

  assert {
    condition = alltrue([
      for d in libvirt_domain.web : d.vcpu == 2 && d.memory == var.memory_mib
    ])
    error_message = "Every VM must have 2 vCPU and the memory the variable says"
  }

  assert {
    condition = (
      startswith(libvirt_network.lab.name, "fleet-") &&
      alltrue([for d in libvirt_domain.web : startswith(d.name, "fleet-")])
    )
    error_message = "Every object name must start with fleet-"
  }
}

# The same code, four names: four VMs, and each one has its own disk and cloud-init
# disk.
run "four_vms" {
  command = plan

  variables {
    web = ["web-1", "web-2", "web-3", "web-4"]
  }

  assert {
    condition = (
      length(libvirt_domain.web) == 4 &&
      length(libvirt_volume.disk) == 4 &&
      length(libvirt_volume.init) == 4
    )
    error_message = "Four names must give four VMs, four disks, four cloud-init volumes"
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
      libvirt_network.lab.ips[0].address == "10.20.5.1" &&
      libvirt_network.lab.forward.mode == "nat"
    )
    error_message = "The network must be a NAT network on 10.20.5.0/24"
  }
}
