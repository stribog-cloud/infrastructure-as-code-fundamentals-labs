# The capstone's two networks. The address plan in one place: every other file takes the
# ranges from these locals.
locals {
  # the front network: the load balancer's side, the one the host (and you) talk to
  front_cidr = "10.20.10.0/24"
  # the back network: web servers and database, no way out to the internet
  back_cidr = "10.20.110.0/24"
}

# The front network: NAT, as in every unit so far. Only the load balancer is on it.
resource "libvirt_network" "front" {
  name      = "${var.name}-front"
  autostart = true

  # NAT: guests can reach the internet through the host.
  forward = { mode = "nat" }

  domain = { name = "${var.name}-front.internal", local_only = "yes" }

  ips = [{
    # 10.20.10.1: the host's address on the network, gateway and DNS server
    address = cidrhost(local.front_cidr, 1)
    prefix  = 24

    dhcp = {
      ranges = [{
        start = cidrhost(local.front_cidr, 100)
        end   = cidrhost(local.front_cidr, 199)
      }]

      # The load balancer always gets 10.20.10.10: the address you open in a browser (a
      # DHCP reservation, unit 2).
      hosts = [{ mac = var.lb_mac, name = "lb", ip = cidrhost(local.front_cidr, 10) }]
    }
  }]
}

# The back network: isolated. There is no forward line, and that is the whole
# difference: the guests reach each other and the host, nothing beyond. No default
# route, no internet, no outside DNS. Its DHCP and DNS server still work. Names on this
# network end in cap-back.internal: from a back-network machine, "db" is
# db.cap-back.internal. The web servers (and the load balancer's second card) get any
# free address from the range; the database always gets 10.20.110.20 (a reservation by
# MAC address): PostgreSQL listens on this one address.
resource "libvirt_network" "back" {
  name      = "${var.name}-back"
  autostart = true

  domain = { name = "${var.name}-back.internal", local_only = "yes" }

  ips = [{
    address = cidrhost(local.back_cidr, 1)
    prefix  = 24

    dhcp = {
      ranges = [{
        start = cidrhost(local.back_cidr, 100)
        end   = cidrhost(local.back_cidr, 199)
      }]

      hosts = [{ mac = var.db_mac, name = "db", ip = cidrhost(local.back_cidr, 20) }]
    }
  }]

  # libvirt names each network's bridge on the host itself (virbr1, virbr2, ...), and
  # two networks made at the same moment can get the same name: the second then fails
  # to start ("File exists"). Nothing in this network refers to the front one, so the
  # order is set by hand (episode 08): OpenTofu makes this network after the front one.
  depends_on = [libvirt_network.front]
}
