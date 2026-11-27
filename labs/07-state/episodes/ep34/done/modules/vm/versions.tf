# A module says which providers it needs, and never configures them: there is no
# "provider" block here. The root module (the folder you run tofu in) holds the provider
# block, with the connection settings.
#
# A shared module also says which versions it accepts, as a range; the root module
# pins the exact version and the lock file records it. So many roots can use it.
terraform {
  required_version = ">= 1.10"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9" # a range: the root module pins the exact version
    }
  }
}
