# A private virtual network for the fleet. NAT mode lets the VMs reach the internet
# (outbound only); the network's own DHCP server and DNS server give them addresses and
# names. Unit 2's reservation for web-2 is gone: every VM gets its address from the DHCP
# range and is reached by name. So growing or shrinking the fleet never changes the
# network.
resource "libvirt_network" "lab" {
  name      = "${var.name}-net"
  autostart = true

  # NAT: guests can reach the internet through the host. Remove this line for an
  # isolated network.
  forward = { mode = "nat" }

  # Names of the VMs end in this domain: web-2 is also web-2.fleet.internal.
  domain = { name = "${var.name}.internal", local_only = "yes" }

  ips = [{
    # the host's own address on the network: the gateway and the DNS server
    address = "10.20.5.1"
    prefix  = 24 # 10.20.5.0/24: 254 addresses

    dhcp = {
      # Every VM gets a free address from this range.
      ranges = [{ start = "10.20.5.100", end = "10.20.5.199" }]
    }
  }]
}
