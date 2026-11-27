# The web stack: one private network and a fleet of web servers on it. It is the root of
# unit 8's folder (network.tf and main.tf) moved into a module, with the things that
# were fixed there (the name golden, the address 10.20.8.x, the memory) turned into
# inputs. An environment is a call of this module with its own values.
#
# The stack has no provider block and no backend: those belong to whoever calls it.

# The network: NAT mode, its own DHCP server and DNS, as in unit 8. The addresses come
# from the subnet input: for 10.20.9.0/24, cidrhost(subnet, 1) is 10.20.9.1 (the host's
# side: gateway and DNS) and the DHCP range is .100 to .199.
resource "libvirt_network" "this" {
  name      = "${var.name}-net"
  autostart = true

  forward = { mode = "nat" }

  # Names of the VMs end in this domain: web-1 in dev is also web-1.dev.internal.
  domain = { name = "${var.name}.internal", local_only = "yes" }

  ips = [{
    address = cidrhost(var.subnet, 1)
    prefix  = 24

    dhcp = {
      ranges = [{ start = cidrhost(var.subnet, 100), end = cidrhost(var.subnet, 199) }]
    }
  }]
}

# The web servers: the VM module (modules/vm, unchanged from unit 8) once for each name
# in var.web. Each VM is named <environment>-<name>: dev-web-1, prod-web-2. Two
# environments can never use the same name.
module "web" {
  source   = "../vm"
  for_each = var.web

  name     = "${var.name}-${each.key}"
  hostname = each.key
  network  = libvirt_network.this.name
  user_data = templatefile("${path.module}/cloud-init.yaml", {
    ssh_public_key = trimspace(var.ssh_public_key)
    hostname       = each.key
    environment    = var.name
  })
  base_image = var.base_image
  memory_mib = var.memory_mib
  vcpu       = var.vcpu
}
