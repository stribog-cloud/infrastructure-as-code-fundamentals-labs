# Solution: the unit 6 practice task

Try the practice task first. This is one correct answer, not the only one.

The task: one more machine, `jump`, from the module, with 2048 MiB of memory, and a
module output `hostname` that the root module prints as `jump_hostname`.

Copy the files over yours with `cp`, from the lab folder `labs/06-modules/`:

```sh
cp ../../solutions/06-modules/main.tf main.tf
cp ../../solutions/06-modules/outputs.tf outputs.tf
cp ../../solutions/06-modules/modules/vm/outputs.tf modules/vm/outputs.tf
```

A new module call needs `tofu init` first. Then `tofu plan` and `tofu apply`.
