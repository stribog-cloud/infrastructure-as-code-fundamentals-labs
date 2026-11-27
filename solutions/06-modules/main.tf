# The web servers. Unit 5 had four blocks that described a VM. They moved into the
# module in modules/vm: one description of "a VM", with inputs for what can differ. This
# file only says how many machines there are and what each one gets.

locals {
  # The cloud-init text for every machine: unit 5's cloud-init.yaml, with the public key
  # put in.
  user_data = templatefile("${path.module}/cloud-init.yaml", {
    ssh_public_key = trimspace(file("${path.module}/${var.ssh_public_key_file}"))
  })
}

# The module block is called once for each name in var.web: for_each works on a module
# like on a resource. source is a folder of .tf files: the child module. The inputs are
# the variables of modules/vm/variables.tf; memory_mib is given, vcpu and disk_gib keep
# their defaults. The copy for "web-2" is called module.web["web-2"]; its domain is
# module.web["web-2"].libvirt_domain.this
module "web" {
  source   = "./modules/vm"
  for_each = var.web

  name       = "${var.name}-${each.key}"
  hostname   = each.key
  network    = libvirt_network.lab.name
  user_data  = local.user_data
  base_image = var.base_image
  memory_mib = var.memory_mib
}

# One more machine, from the same module: no new VM blocks, only a new set of inputs.
module "jump" {
  source = "./modules/vm"

  name       = "${var.name}-jump"
  hostname   = "jump"
  network    = libvirt_network.lab.name
  user_data  = local.user_data
  base_image = var.base_image
  memory_mib = 2048
}
