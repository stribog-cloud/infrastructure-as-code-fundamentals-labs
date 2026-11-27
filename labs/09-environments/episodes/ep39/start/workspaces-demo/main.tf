# One throwaway object: an empty, isolated libvirt network. Its name carries the name
# of the workspace, terraform.workspace, so two workspaces can exist side by side:
# ws-default and ws-test. Every object of this demo starts with ws-.
resource "libvirt_network" "demo" {
  # TYPE HERE (1): the network's name, which carries the workspace, and no autostart
  # shape: name = "ws-${terraform.workspace}", autostart = false
}

output "network_name" {
  # TYPE HERE (2): the output's description and value
  # names: description (your own words), value = libvirt_network.demo.name
}
