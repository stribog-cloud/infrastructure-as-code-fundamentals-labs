# The addresses of the machines. module.lb.ips is a list, one address per network card:
# [front, back].
locals {
  web_ips = { for name, m in module.web : name => m.ip }

  # Every machine, by name, with the address you (and Ansible, and vm.sh) use to reach
  # it: the load balancer's front address, and the back address of the others (the host
  # is on the back network too, so it reaches them there).
  ips = merge(
    { lb = module.lb.ips[0], db = module.db.ip, report = module.report.ip },
    local.web_ips
  )

  # The report machine, in the shape the inventory template wants: a map by name.
  reporting_ips = { report = module.report.ip }
}

output "front_network" {
  description = "Name of the front network (NAT)"
  value       = libvirt_network.front.name
}

output "back_network" {
  description = "Name of the back network (isolated)"
  value       = libvirt_network.back.name
}

# The address to open: curl http://$(tofu output -raw lb_ip)
output "lb_ip" {
  description = "The load balancer's address on the front network"
  value       = module.lb.ips[0]
}

output "lb_back_ip" {
  # The address the database sees when lb connects.
  description = "The load balancer's address on the back network"
  value       = module.lb.ips[1]
}

output "db_ip" {
  description = "The database's address on the back network"
  value       = module.db.ip
}

output "web_ips" {
  description = "IPv4 address of every web server, by name"
  value       = local.web_ips
}

# Read one address with:  tofu output -json ips | jq -r '.db'
output "ips" {
  description = "Every machine's address, by name: what vm.sh and Ansible use"
  value       = local.ips
}

# The Ansible inventory, written by OpenTofu: four groups, load_balancer, web, database
# and reporting.
# Save it with:  tofu output -raw ansible_inventory > ansible/inventory.ini
output "ansible_inventory" {
  description = "Ansible inventory: every machine, in its group, with how to log in"
  # Only the machines that have an address: a VM that is shut down has none (null), and
  # a template cannot print null.
  value = templatefile("${path.module}/inventory.tftpl", {
    lb        = { for name, ip in { lb = module.lb.ips[0] } : name => ip if ip != null }
    web       = { for name, ip in local.web_ips : name => ip if ip != null }
    db        = { for name, ip in { db = module.db.ip } : name => ip if ip != null }
    reporting = { for name, ip in local.reporting_ips : name => ip if ip != null }
  })
}
