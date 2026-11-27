terraform {
  required_version = ">= 1.10"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9" # a range: the root module pins the exact version
    }
  }
}

# No provider block here: a module does not say how to reach libvirt. The environment
# that calls it does (envs/dev/main.tf), and a test file can give it a mock or a real
# one (tests/).
