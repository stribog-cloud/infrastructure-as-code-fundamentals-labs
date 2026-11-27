# Where dev keeps its state: the S3 backend, in the lab's state store (units 7 and 8).
# The block is the same as prod's except for one line, the key: each environment has its
# own state object, so applying or destroying one environment can never touch the other.
# (A backend block cannot use variables, so each environment has its own copy of this
# file.) No keys here: OpenTofu reads them from the environment (source store/.env). A
# key written in a .tf file would end up in git.
terraform {
  backend "s3" {
    # The key is the one line that differs between the environments.
    bucket = "tfstate"
    # TYPE HERE (1): the key: this environment's own state object

    # LAB SHORTCUT: dev and prod share one host, one store (plain http) and one set of
    # keys: separate in state, not in blast radius. Real prod has its own credentials
    # or account, an encrypted bucket and reviewed plans.
    endpoints = { s3 = "http://127.0.0.1:7070" }
    region    = "us-east-1"

    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true

    use_lockfile = true # a second run on the same state is refused (unit 7)
  }
}
