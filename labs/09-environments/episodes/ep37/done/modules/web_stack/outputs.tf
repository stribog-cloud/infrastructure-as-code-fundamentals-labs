# The addresses of the web servers, as a map from name to address: { "web-1" =
# "10.20.9.1xx", ... }.
output "web_ips" {
  description = "IPv4 address of every web server, by name"
  value       = { for name, m in module.web : name => m.ip }
}

output "network_name" {
  description = "Name of the virtual network"
  value       = libvirt_network.this.name
}
