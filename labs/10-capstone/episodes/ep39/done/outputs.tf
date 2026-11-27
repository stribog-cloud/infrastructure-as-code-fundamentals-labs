# The addresses of the machines (the first state of the capstone: the web servers).
locals {
  web_ips = { for name, m in module.web : name => m.ip }
  ips     = local.web_ips
}

output "front_network" {
  description = "Name of the front network (NAT)"
  value       = libvirt_network.front.name
}

output "back_network" {
  description = "Name of the back network (isolated)"
  value       = libvirt_network.back.name
}

output "web_ips" {
  description = "IPv4 address of every web server, by name"
  value       = local.web_ips
}

output "ips" {
  description = "Every machine's address, by name: what vm.sh and Ansible use"
  value       = local.ips
}

output "ansible_inventory" {
  description = "Ansible inventory: every machine, in its group, with how to log in"
  value = templatefile("${path.module}/inventory.tftpl", {
    lb  = {}
    web = { for name, ip in local.web_ips : name => ip if ip != null }
    db  = {}
  })
}
