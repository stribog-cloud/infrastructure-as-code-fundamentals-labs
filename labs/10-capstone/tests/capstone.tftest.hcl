# Plan-only checks: no VM and no network is created. They check the shape of the
# capstone: the tiers, the networks and the reservations, before anything is built.
run "tiers" {
  command = plan

  assert {
    condition     = module.lb.name == "cap-lb" && module.db.name == "cap-db"
    error_message = "The load balancer and the database must be cap-lb and cap-db"
  }

  assert {
    condition     = keys(module.web) == ["web-1", "web-2"]
    error_message = "With the default value, the web servers must be web-1 and web-2"
  }
}

run "networks" {
  command = plan

  # The front network has NAT; the back network has no forward at all: isolated.
  assert {
    condition     = libvirt_network.front.forward.mode == "nat"
    error_message = "The front network must be a NAT network"
  }

  assert {
    condition     = libvirt_network.back.forward == null
    error_message = "The back network must be isolated: no forward"
  }

  assert {
    condition = (
      libvirt_network.front.ips[0].address == "10.20.10.1" &&
      libvirt_network.back.ips[0].address == "10.20.110.1"
    )
    error_message = "The networks must be 10.20.10.0/24 (front), 10.20.110.0/24 (back)"
  }
}

# Who is on which network: the cards of each domain, by network name.
run "who_is_where" {
  command = plan

  assert {
    condition     = module.lb.domain_networks == ["cap-front", "cap-back"]
    error_message = "The load balancer must have two cards: front first, then back"
  }

  assert {
    condition = alltrue([
      for k, m in module.web : m.domain_networks == ["cap-back"]
    ])
    error_message = "Every web server must be on the back network only"
  }

  assert {
    condition     = module.db.domain_networks == ["cap-back"]
    error_message = "The database must be on the back network only, no front card"
  }
}

# The two reservations: the network's entry and the machine's card carry the same MAC.
run "reservations" {
  command = plan

  assert {
    condition = (
      one(libvirt_network.front.ips[0].dhcp.hosts).ip == "10.20.10.10" &&
      one(libvirt_network.front.ips[0].dhcp.hosts).mac == var.lb_mac
    )
    error_message = "The front network must reserve 10.20.10.10 for the lb's MAC"
  }

  assert {
    condition = (
      one(libvirt_network.back.ips[0].dhcp.hosts).ip == "10.20.110.20" &&
      one(libvirt_network.back.ips[0].dhcp.hosts).mac == var.db_mac
    )
    error_message = "The back network must reserve 10.20.110.20 for the database's MAC"
  }
}

# Four web servers break the validation rule: the plan must stop with its error message.
run "too_many_web" {
  command = plan

  variables {
    web = ["web-1", "web-2", "web-3", "web-4"]
  }

  expect_failures = [var.web]
}
