# Solution: the unit 9 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: QA needs a second web server in dev: `web-2` in `envs/dev/dev.auto.tfvars`,
and the dev test changed to say two.

Copy the files over yours with `cp`, from the lab folder `labs/09-environments/`:

```sh
cp ../../solutions/09-environments/envs/dev/dev.auto.tfvars envs/dev/dev.auto.tfvars
cp ../../solutions/09-environments/envs/dev/tests/dev.tftest.hcl \
  envs/dev/tests/dev.tftest.hcl
```

Try the test with only the first file copied: it fails, and that is the test doing its
job. Then copy the second, run `tofu -chdir=envs/dev test`, and apply dev. Prod must not
change.
