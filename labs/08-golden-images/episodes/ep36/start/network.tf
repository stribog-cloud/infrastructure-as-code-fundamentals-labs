# A private virtual network for the machines. NAT mode lets the VMs reach the internet
# (outbound only); the network's own DHCP server and DNS server give them addresses and
# names. Every VM gets its address from the DHCP range and is reached by name (as in
# unit 5). The network stays in the root module: it is shared by every machine, not part
# of "a VM".
resource "libvirt_network" "lab" {
  name      = "${var.name}-net"
  autostart = true

  # NAT: guests can reach the internet through the host. Remove this line for an
  # isolated network.
  forward = { mode = "nat" }

  # Names of the VMs end in this domain: web-2 is also web-2.golden.internal.
  domain = { name = "${var.name}.internal", local_only = "yes" }

  ips = [{
    # the host's own address on the network: the gateway and the DNS server
    address = "10.20.8.1"
    prefix  = 24 # 10.20.8.0/24: 254 addresses

    dhcp = {
      # Every VM gets a free address from this range.
      ranges = [{ start = "10.20.8.100", end = "10.20.8.199" }]
    }
  }]
}
