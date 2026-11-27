# Where OpenTofu keeps the state: the S3 backend, in the lab's state store (unit 7).
# From unit 8 on, the folder starts with this block in place: start the store
# (store/start.sh) and load its keys (source store/.env) before tofu init. Each unit
# keeps its state under its own key, so two units never share one state: this one is
# unit8/terraform.tfstate. No keys here: OpenTofu reads them from the environment
# (AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY). A key written in a .tf file would end
# up in git.
terraform {
  backend "s3" {
    # Where the state goes: the bucket, and the key (the object's name in it).
    bucket = "tfstate"
    key    = "unit8/terraform.tfstate"

    # How to reach the store: the address of the lab's store, not Amazon's. S3 always
    # names a region; this store accepts any.
    # LAB SHORTCUT: plain http on this computer only, throwaway keys, no encryption or
    # versioning. A real store is encrypted, versioned and reached over https.
    endpoints = { s3 = "http://127.0.0.1:7070" }
    region    = "us-east-1"

    # use_path_style: the bucket name goes in the path (127.0.0.1:7070/tfstate),
    #   not in the host name.
    # skip_credentials_validation: do not ask Amazon whether the keys are valid
    #   (they are the store's keys).
    # skip_region_validation: do not check the region against Amazon's list.
    # skip_requesting_account_id: there is no Amazon account to ask for.
    # skip_metadata_api_check: do not look for keys on an Amazon cloud machine.
    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true

    # The lock: while a run may write the state, it holds a lock object next to it
    # (unit8/terraform.tfstate.tflock). A second run that finds the lock is refused, so
    # two runs never write the state at the same time.
    use_lockfile = true
  }
}
