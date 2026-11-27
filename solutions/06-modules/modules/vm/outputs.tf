# The outputs of the module: the values the root module can read, as
# module.web["web-1"].ip
output "name" {
  description = "Name of the VM in libvirt"
  value       = libvirt_domain.this.name
}

locals {
  # The one IPv4 address among the VM's addresses (unit 5's for expression).
  ip = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.this.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}

output "ip" {
  description = "IPv4 address of the VM"
  value       = local.ip
}

output "hostname" {
  description = "Host name of the VM"
  value       = var.hostname
}
