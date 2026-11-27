# The addresses of the web servers: { "web-1" = "10.20.9.1xx", ... }. Read one with:
# tofu output -json web_ips | jq
output "web_ips" {
  description = "IPv4 address of every web server, by name"
  value       = module.stack.web_ips
}

output "network_name" {
  description = "Name of the virtual network"
  value       = module.stack.network_name
}

# The environment's settings as OpenTofu sees them: verify.sh compares them with what
# libvirt really has.
output "settings" {
  description = "The environment's settings"
  value = {
    environment = var.name
    subnet      = var.subnet
    web         = sort(tolist(var.web))
    memory_mib  = var.memory_mib
    vcpu        = var.vcpu
  }
}
