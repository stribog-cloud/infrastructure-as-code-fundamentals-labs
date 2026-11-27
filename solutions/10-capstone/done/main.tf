# The capstone: five machines from one module (modules/vm, unit 6), on two networks
# (network.tf).
#   lb      the load balancer: nginx, on both networks. The only machine you reach from
#           outside.
#   web-1   the web servers: nginx with a page, on the back network only.
#   web-2
#   db      the database: PostgreSQL, on the back network only.
#   report  the report machine (the practice task): reads from the database, back
#           network only.
# Every machine starts from the same golden image (unit 8); the Ansible roles in
# ansible/ decide what each one runs.

locals {
  # The cloud-init text for every machine: cloud-init.yaml with the public key put in.
  user_data = templatefile("${path.module}/cloud-init.yaml", {
    ssh_public_key = trimspace(file("${path.module}/${var.ssh_public_key_file}"))
  })

  # The two networks, as the module wants them: a name and an address range (and, where
  # needed, a fixed MAC).
  front = { name = libvirt_network.front.name, cidr = local.front_cidr }
  back  = { name = libvirt_network.back.name, cidr = local.back_cidr }
}

# The load balancer: two network cards. The first is on the front network, with the MAC
# of the reservation; the second on the back network, where the web servers are. merge()
# adds the mac to the front network's entry.
module "lb" {
  source     = "./modules/vm"
  name       = "${var.name}-lb"
  hostname   = "lb"
  networks   = [merge(local.front, { mac = var.lb_mac }), local.back]
  user_data  = local.user_data
  base_image = var.base_image
  memory_mib = var.memory_mib
}

# The web servers: one module copy for each name in var.web (as in unit 5), on the back
# network only.
module "web" {
  source     = "./modules/vm"
  for_each   = var.web
  name       = "${var.name}-${each.key}"
  hostname   = each.key
  networks   = [local.back]
  user_data  = local.user_data
  base_image = var.base_image
  memory_mib = var.memory_mib
}

# The database: on the back network only, with the MAC of its reservation, and more
# memory.
module "db" {
  source = "./modules/vm"

  name     = "${var.name}-db"
  hostname = "db"
  networks = [merge(local.back, { mac = var.db_mac })]

  user_data  = local.user_data
  base_image = var.base_image

  memory_mib = var.db_memory_mib
}

# The report machine: on the back network only, like a web server, but with its own
# role (ansible/roles/report) and its own inventory group, reporting. It is not a web
# server, so it is not in the web group: the load balancer does not send requests to it.
module "report" {
  source     = "./modules/vm"
  name       = "${var.name}-report"
  hostname   = "report"
  networks   = [local.back]
  user_data  = local.user_data
  base_image = var.base_image
  memory_mib = var.memory_mib
}
