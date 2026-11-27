# The same pins as the environments. The demo needs only the provider and the store.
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
