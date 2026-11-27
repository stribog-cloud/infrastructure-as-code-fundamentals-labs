# The addresses, found once and given a name. A local value is just a name for an
# expression: local.web_1_ip is replaced by the expression, wherever it is used.
locals {
  web_1_ip = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web_1.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
  web_2_ip = one([
    for a in flatten(
      data.libvirt_domain_interface_addresses.web_2.interfaces[*].addrs
    ) : a.addr
    if a.type == "ipv4"
  ])
}

output "network_name" {
  description = "Name of the virtual network"
  value       = libvirt_network.lab.name
}

output "web_1_ip" {
  description = "IPv4 address of web-1 (from the DHCP range)"
  value       = local.web_1_ip
}

output "web_2_ip" {
  description = "IPv4 address of web-2 (the DHCP reservation)"
  value       = local.web_2_ip
}

output "data_volume_path" {
  description = "File of web-1's data disk on the host"
  value       = libvirt_volume.data.path
}

# The Ansible inventory: the list of machines, written by OpenTofu from what it knows.
# Save it with:  tofu output -raw ansible_inventory > ansible/inventory.ini
output "ansible_inventory" {
  description = "Inventory file for Ansible: both VMs, with how to log in"
  value = templatefile("${path.module}/inventory.tftpl", {
    hosts = { "web-1" = local.web_1_ip, "web-2" = local.web_2_ip }
  })
}
