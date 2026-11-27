# Plan-only checks: no VM and no network is created.
run "vm_shape" {
  command = plan

  assert {
    condition = (
      libvirt_domain.web_1.vcpu == 2 && libvirt_domain.web_1.memory == var.memory_mib &&
      libvirt_domain.web_2.vcpu == 2 && libvirt_domain.web_2.memory == var.memory_mib
    )
    error_message = "Both VMs must have 2 vCPU and the memory the variable says"
  }

  assert {
    condition = (
      startswith(libvirt_network.lab.name, "networks-") &&
      startswith(libvirt_domain.web_1.name, "networks-") &&
      startswith(libvirt_domain.web_2.name, "networks-")
    )
    error_message = "Every object name must start with networks-"
  }
}

run "network_shape" {
  command = plan

  assert {
    condition = (
      libvirt_network.lab.ips[0].address == "10.20.2.1" &&
      libvirt_network.lab.forward.mode == "nat"
    )
    error_message = "The network must be a NAT network on 10.20.2.0/24"
  }

  assert {
    condition     = libvirt_network.lab.ips[0].dhcp.hosts[0].mac == var.web_2_mac
    error_message = "The DHCP reservation must use the MAC address given to web-2"
  }
}
