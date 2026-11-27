# One throwaway object: an empty, isolated libvirt network. Its name carries the name
# of the workspace, terraform.workspace, so two workspaces can exist side by side:
# ws-default and ws-test. Every object of this demo starts with ws-.
resource "libvirt_network" "demo" {
  name      = "ws-${terraform.workspace}"
  autostart = false
}

output "network_name" {
  description = "Name of the network of the selected workspace"
  value       = libvirt_network.demo.name
}
