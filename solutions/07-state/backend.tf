# Where OpenTofu keeps the state: the backend. Until now it was the local backend: the
# file terraform.tfstate in this folder. This block moves it to the S3 backend: one
# object in a bucket of the lab's state store (store/start.sh). Save it as backend.tf,
# then run  tofu init -migrate-state  to move the state that is already in
# terraform.tfstate. No keys here: OpenTofu reads them from the environment
# (AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY), after source store/.env  in the same
# terminal. A key written in a .tf file would end up in git.
#
# bucket and key: where the state goes: the bucket, and the key (the object's name).
# endpoints and region: how to reach the store: the address of the lab's store, not
#   Amazon's. S3 always names a region; this store accepts any.
# use_path_style: the bucket name goes in the path (127.0.0.1:7070/tfstate), not in
#   the host name.
# skip_credentials_validation: do not ask Amazon whether the keys are valid (they are
#   the store's keys).
# skip_region_validation: do not check the region against Amazon's list.
# skip_requesting_account_id: there is no Amazon account to ask for.
# skip_metadata_api_check: do not look for keys on an Amazon cloud machine.
# use_lockfile: while a run may write the state, it holds a lock object next to it
#   (lab/terraform.tfstate.tflock). A second run that finds the lock is refused, so two
#   runs never write the state at the same time.
#
# LAB SHORTCUT: the store runs on this computer only, on plain http, with throwaway keys
# and no encryption or versioning. A real store is encrypted, versioned and reached over
# https; OpenTofu can also encrypt the state itself.
terraform {
  backend "s3" {
    bucket = "tfstate"
    key    = "practice/terraform.tfstate"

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
