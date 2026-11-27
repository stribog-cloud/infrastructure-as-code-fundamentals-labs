# The addresses of the whole fleet, as a map from name to address: { "web-1" =
# "10.20.5.1xx", ... }. A for expression walks over the lookups in main.tf: for each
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

# The Ansible inventory: the list of machines, written by OpenTofu from what it knows.
# Every VM of the fleet is in it.
# Save it with:  tofu output -raw ansible_inventory > ansible/inventory.ini
output "ansible_inventory" {
  description = "Inventory file for Ansible: every VM, with how to log in"
  value = templatefile("${path.module}/inventory.tftpl", {
    hosts = local.web_ips
  })
}
