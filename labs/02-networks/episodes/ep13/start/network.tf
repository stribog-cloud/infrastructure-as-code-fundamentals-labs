# A private virtual network for the VMs. The network's own DHCP server and DNS server
# give them addresses and names. In the block below:
#   forward   NAT: the VMs reach the internet through the host (outbound only);
#             remove this line for an isolated network
#   domain    the names of the VMs end in it: web-2 is also web-2.networks.internal
#   address   the host's own address on the network: the gateway and the DNS server
#   prefix    24: the network is 10.20.2.0/24, 254 addresses
#   ranges    a VM without a reservation gets any free address from this range
resource "libvirt_network" "lab" {
  name      = "${var.name}-net"
  autostart = true
  forward   = { mode = "nat" }
  domain    = { name = "${var.name}.internal", local_only = "yes" }

  ips = [{
    address = "10.20.2.1"
    prefix  = 24

    dhcp = {
      ranges = [{ start = "10.20.2.100", end = "10.20.2.199" }]

      # web-2 always gets 10.20.2.10: the network recognises its MAC address.
      # TYPE HERE (1): the reservation: web-2's MAC address always gets 10.20.2.10
      # shape: hosts = [{ mac = var.web_2_mac, name = "web-2", ip = "10.20.2.10" }]
    }
  }]
}
