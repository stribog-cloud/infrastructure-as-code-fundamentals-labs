# The addresses of the web servers, as a map from name to address: { "web-1" =
# "10.20.7.1xx", ... }. Each module copy has an output called ip
# (modules/vm/outputs.tf). A for expression walks over the copies in module.web: for
# each name, keep that copy's ip.
locals {
  web_ips = { for name, m in module.web : name => m.ip }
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
# Every web server is in it.
# Save it with:  tofu output -raw ansible_inventory > ansible/inventory.ini
output "ansible_inventory" {
  description = "Inventory file for Ansible: every web server, with how to log in"
  # Only the VMs that have an address: a VM that is shut down has none (null), and a
  # template cannot print null.
  value = templatefile("${path.module}/inventory.tftpl", {
    hosts = { for name, ip in local.web_ips : name => ip if ip != null }
  })
}

# sensitive = true hides the value in the plan and in "tofu output". It does not encrypt
# it: the value is in the state in plain text (tofu state pull shows it), and
# tofu output -raw demo_token prints it. So the state file needs the same care as a
# password file.
output "demo_token" {
  description = "A made-up token, to see where a sensitive value shows up"
  value       = var.demo_token
  sensitive   = true
}
