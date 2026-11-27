# The addresses of the whole fleet, as a map from name to address: { "web-1" =
# "10.20.6.1xx", ... }. A for expression walks over the lookups in main.tf: for each
# name, keep the one IPv4 address.
locals {
  web_ips = {
    for name, found in data.libvirt_domain_interface_addresses.web : name => one([
      for a in flatten(found.interfaces[*].addrs) : a.addr
      if a.type == "ipv4"
    ])
  }
}

output "network_name" {
  description = "Name of the virtual network"
  value       = libvirt_network.lab.name
}

# Read one address with:  tofu output -json web_ips | jq -r '.["web-2"]'
output "web_ips" {
  description = "IPv4 address of every web server, by name"
  value       = local.web_ips
}
