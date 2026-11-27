# The prod environment: the whole of it. Everything that makes prod what it is comes
# from the values in prod.auto.tfvars; everything the environments share is in
# modules/web_stack (and modules/vm under it). Compare with envs/dev/main.tf.
terraform {
  required_version = "1.13.10"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "0.9.9"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

module "stack" {
  source = "../../modules/web_stack"

  name           = var.name
  subnet         = var.subnet
  web            = var.web
  memory_mib     = var.memory_mib
  vcpu           = var.vcpu
  base_image     = var.base_image
  ssh_public_key = file("${path.module}/${var.ssh_public_key_file}")
}
