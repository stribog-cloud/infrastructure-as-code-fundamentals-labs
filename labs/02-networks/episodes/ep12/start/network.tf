# A private virtual network for the VMs. The network's own DHCP server and DNS server
# give them addresses and names. In the block below:
#   forward   NAT: the VMs reach the internet through the host (outbound only);
#             remove this line for an isolated network
#   domain    the names of the VMs end in it: web-2 is also web-2.networks.internal
#   address   the host's own address on the network: the gateway and the DNS server
#   prefix    24: the network is 10.20.2.0/24, 254 addresses
#   ranges    a VM without a reservation gets any free address from this range
resource "libvirt_network" "lab" {
  # TYPE HERE (4): the network: name, autostart, NAT, DNS domain
  # names: name = "${var.name}-net"
  # names: autostart = true
  # shape: forward = { mode = "nat" }
  # shape: domain = { name = "${var.name}.internal", local_only = "yes" }
  # hint: "yes" is a quoted word here, not true

  ips = [{
    # TYPE HERE (2): the host's address on the network and the prefix
    # values: address = "10.20.2.1", prefix = 24 (a number, no quotes)

    dhcp = {
      # TYPE HERE (1): the DHCP range: first and last address
      # shape: ranges = [{ start = "10.20.2.100", end = "10.20.2.199" }]
    }
  }]
}
