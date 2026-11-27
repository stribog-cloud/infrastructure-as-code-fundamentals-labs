Proof of quiz answer E30-3: the template without the seed disk (`cd_label` and `cd_content`
removed). Copy `ubuntu-no-seed.pkr.hcl` over `packer/ubuntu.pkr.hcl` in a throwaway copy of `packer/` and
run `packer build -var version=noseed -var ssh_timeout=60s .`: the build waits at
`Waiting for SSH to become available...` and times out, because nothing on the build machine creates the
`packer` user and its key. `expected.txt` holds the lines of the real output that matter.
