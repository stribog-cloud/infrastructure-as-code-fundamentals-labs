# Solution: the unit 8 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: build version 2 of the image with one extra package, `tree`, and a line that
writes the image version into `/etc/golden-release`, and move the fleet to it: the
template with `tree` and the release line, and `variables.tf` with
`golden-ubuntu-26.04-v2.qcow2` as the default `base_image`.

Copy the files over yours with `cp`, from the lab folder `labs/08-golden-images/`:

```sh
cp ../../solutions/08-golden-images/packer/ubuntu.pkr.hcl packer/ubuntu.pkr.hcl
cp ../../solutions/08-golden-images/variables.tf variables.tf
```

Then build with `-var version=2`, copy the image as for v1, `tofu apply`, and run the
playbook again. Version 1 stays as it is.

Stuck for 15 minutes? Open `HINTS.md` hint 1 (or run `./check.sh --hint 1`), one hint at a
time. `wrong/` holds two wrong answers the lab's own tests use to prove that `check.sh`
can fail: you do not need them.
