output "vm_name" {
  description = "Name of the VM"
  value       = libvirt_domain.web.name
}

output "vm_ip" {
  description = "IPv4 address of the VM"
  value = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}

output "vm_memory_mib" {
  description = "Memory of the VM, in MiB"
  value       = libvirt_domain.web.memory
}
