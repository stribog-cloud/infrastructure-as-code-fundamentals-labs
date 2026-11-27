# Solution: the unit 8 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: build version 2 of the image with one extra package, `tree`, and move the
fleet to it: the template with `tree`, and `variables.tf` with `golden-
ubuntu-26.04-v2.qcow2` as the default `base_image`.

Copy the files over yours with `cp`, from the lab folder `labs/08-golden-images/`:

```sh
cp ../../solutions/08-golden-images/packer/ubuntu.pkr.hcl packer/ubuntu.pkr.hcl
cp ../../solutions/08-golden-images/variables.tf variables.tf
```

Then build with `-var version=2`, copy the image as for v1, `tofu apply`, and run the
playbook again. Version 1 stays as it is.
