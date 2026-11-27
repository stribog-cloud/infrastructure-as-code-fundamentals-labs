# The outputs of the module: the values the root module can read, as
# module.web["web-1"].ip
output "name" {
  description = "Name of the VM in libvirt"
  value       = libvirt_domain.this.name
}

# Every IPv4 address the VM got, on any of its cards.
locals {
  addrs = flatten(data.libvirt_domain_interface_addresses.this.interfaces[*].addrs)
  ipv4  = [for a in local.addrs : a.addr if a.type == "ipv4"]

  # Unit 10: one address for each entry in var.networks, in the same order: the address
  # that lies inside that network's range (cidrcontains). null while the VM has none
  # there (a VM that is shut down has no lease).
  ips = [
    for n in var.networks : one([for a in local.ipv4 : a if cidrcontains(n.cidr, a)])
  ]
}

output "ips" {
  description = "IPv4 address on each of the VM's networks, in var.networks order"
  value       = local.ips
}

# The address on the first network: for a VM with one card, its only address (as in
# units 6 to 8).
output "ip" {
  description = "IPv4 address of the VM on its first network"
  value       = local.ips[0]
}

# The names of the networks the VM's cards are on, first card first: what the tests
# check (tests/).
output "domain_networks" {
  description = "Network of each card of the VM, in order"
  value = [
    for i in libvirt_domain.this.devices.interfaces : i.source.network.network
  ]
}
