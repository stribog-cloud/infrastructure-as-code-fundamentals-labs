# A private virtual network for the two VMs. NAT mode lets them reach the internet
# (outbound only); the network's own DHCP server and DNS server give them addresses and
# names.
resource "libvirt_network" "lab" {
  name      = "${var.name}-net"
  autostart = true

  # NAT: guests can reach the internet through the host. Remove this line for an
  # isolated network.
  forward = { mode = "nat" }

  # Names of the VMs end in this domain: web-2 is also web-2.networks.internal.
  domain = { name = "${var.name}.internal", local_only = "yes" }

  ips = [{
    # the host's own address on the network: the gateway and the DNS server
    address = "10.20.2.1"
    prefix  = 24 # 10.20.2.0/24: 254 addresses

    dhcp = {
      # web-1 gets any free address from this range.
      ranges = [{ start = "10.20.2.100", end = "10.20.2.199" }]

      # web-2 always gets 10.20.2.10: the network recognises its MAC address.
      hosts = [{ mac = var.web_2_mac, name = "web-2", ip = "10.20.2.10" }]
    }
  }]
}
