# Solution: the unit 7 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: move the state to a new key in the same bucket, `practice/terraform.tfstate`:
`backend.tf` with the new key.

Copy the files over yours with `cp`, from the lab folder `labs/07-state/`:

```sh
cp ../../solutions/07-state/backend.tf backend.tf
```

Then `source store/.env` and `tofu init -migrate-state` (type yes). The rest of the task
(shut down web-2, find the drift with a plan, repair it) is commands, not files.
