terraform {
  # TYPE HERE (1): the OpenTofu version this code needs
  # values: required_version = "1.13.10"

  required_providers {
    # TYPE HERE (4): the libvirt provider: where it comes from and its exact version
    # shape: libvirt = { source = "dmacvicar/libvirt", version = "0.9.9" }
    # shape: over four lines: the opening line, source, version, the closing brace
  }
}

provider "libvirt" {
  # TYPE HERE (1): where libvirt runs: the system service on this computer
  # values: uri = "qemu:///system"
}
