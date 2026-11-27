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
      startswith(libvirt_network.lab.name, "storage-") &&
      startswith(libvirt_domain.web_1.name, "storage-") &&
      startswith(libvirt_domain.web_2.name, "storage-")
    )
    error_message = "Every object name must start with storage-"
  }
}

run "network_shape" {
  command = plan

  assert {
    condition = (
      libvirt_network.lab.ips[0].address == "10.20.3.1" &&
      libvirt_network.lab.forward.mode == "nat"
    )
    error_message = "The network must be a NAT network on 10.20.3.0/24"
  }

  assert {
    condition     = libvirt_network.lab.ips[0].dhcp.hosts[0].mac == var.web_2_mac
    error_message = "The DHCP reservation must use the MAC address given to web-2"
  }
}

run "storage_shape" {
  command = plan

  assert {
    condition = (
      libvirt_pool.data.type == "dir" &&
      startswith(libvirt_pool.data.name, "storage-") &&
      startswith(libvirt_volume.data.name, "storage-") &&
      libvirt_volume.data.pool == libvirt_pool.data.name
    )
    error_message = "The data volume must be in a dir pool, names start with storage-"
  }

  assert {
    condition = (
      libvirt_volume.data.capacity == var.data_disk_gib * 1024 * 1024 * 1024
    )
    error_message = "The data volume must have the size the variable says"
  }

  assert {
    condition = (
      length(libvirt_domain.web_1.devices.disks) == 3 &&
      length(libvirt_domain.web_2.devices.disks) == 2
    )
    error_message = "web-1 must have 3 disks (OS, cloud-init, data); web-2 must have 2"
  }
}
