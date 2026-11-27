# Hints: unit 1 practice (memory 1536 MiB and a new output)

Try for 15 minutes before you open hint 1, and wait again before the next one.
./check.sh --hint 1 (or 2, 3) prints the same text.

## Hint 1

The check reads the VM's memory from libvirt and a new output from OpenTofu; both must
match what you changed.

## Hint 2

The memory is the variable memory_mib in variables.tf; outputs live in
outputs.tf; apply, then read with tofu output.

## Hint 3

Change the default to 1536. Add an output block named vm_memory_mib whose value is
the domain's memory.
