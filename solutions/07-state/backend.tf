# Where OpenTofu keeps the state: the backend. Until now it was the local backend: the
# file terraform.tfstate in this folder. This block moves it to the S3 backend: one
# object in a bucket of the lab's state store (store/start.sh). Copy it to backend.tf,
# then run  tofu init -migrate-state  to move the state that is already in
# terraform.tfstate. No keys here: OpenTofu reads them from the environment
# (AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY), after source store/.env  in the same
# terminal. A key written in a .tf file would end up in git.
terraform {
  backend "s3" {
    # Where the state goes: the bucket, and the key (the object's name in it).
    bucket = "tfstate"
    key    = "practice/terraform.tfstate"

    # How to reach the store: the address of the lab's store, not Amazon's. S3 always
    # names a region; this store accepts any.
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
    # (lab/terraform.tfstate.tflock). A second run that finds the lock is refused, so
    # two runs never write the state at the same time.
    use_lockfile = true
  }
}
