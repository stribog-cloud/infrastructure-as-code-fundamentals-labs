output "vm_name" {
  # TYPE HERE (2): the output vm_name: description and value
  # names: description = "Name of the VM"
  # names: value = libvirt_domain.web.name
}

output "vm_ip" {
  # TYPE HERE (1): the description of the output vm_ip
  # names: description = "IPv4 address of the VM"
  value = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}
