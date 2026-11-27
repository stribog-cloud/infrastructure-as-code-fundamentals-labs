# A tiny throwaway folder to practise moving a provider pin on purpose. It holds only
# the pin and the provider block: nothing is built here, so only "tofu init" is run.
# The pin says 0.9.8, one release behind the labs. Change it to 0.9.9 and read what
# "tofu init" says. (A real project does this when a new release fixes something it
# needs, then re-runs its plan and tests before it commits the new lock file.)
terraform {
  required_version = ">= 1.10"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "0.9.8"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}
