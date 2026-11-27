# The module from a git repository, pinned to a version. ?ref= names a tag (or a branch,
# or a commit): OpenTofu downloads the files as they are at that tag, and a later change
# to the module does not reach this code until you change the ref. A source with no
# ?ref= follows the repository's default branch: it can change under you. // splits the
# repository (before) from the folder inside it (after). git:: says "this is a git
# repository". This folder only downloads and checks the module: tofu init, then tofu
# validate. Nothing is planned or built.
module "web" {
  source = "git::https://github.com/stribog-cloud/infrastructure-as-code-fundamentals-labs.git//labs/06-modules/modules/vm?ref=vm-v1.0.0"

  name       = "pinned-web"
  hostname   = "web"
  network    = "pinned-net"
  user_data  = "#cloud-config"
  base_image = "/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}
