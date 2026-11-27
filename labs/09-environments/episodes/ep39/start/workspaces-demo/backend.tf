# The state of this demo is one object in the lab's store (units 7 and 8), under its own
# key, so it can never touch the state of dev or prod. No keys here: source store/.env.
# With workspaces the S3 backend keeps one state object per workspace: the default
# workspace uses the key as written, any other workspace uses env:/<workspace>/<key>.
terraform {
  backend "s3" {
    bucket = "tfstate"
    # TYPE HERE (1): the key: this demo's own state object
    # values: key = "unit9/workspaces-demo/terraform.tfstate"

    # LAB SHORTCUT: the store listens on plain http, on this computer only. A real state
    # store is an encrypted, versioned bucket reached over https.
    endpoints = { s3 = "http://127.0.0.1:7070" }
    region    = "us-east-1"

    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true

    use_lockfile = true
  }
}
