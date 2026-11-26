# A module says which providers it needs, and never configures them: there is no "provider" block here.
# The root module (the folder you run tofu in) holds the provider block, with the connection settings.
terraform {
  required_version = ">= 1.13"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9" # 0.9.9 or a later 0.9.x; the root module pins the exact version
    }
  }
}
