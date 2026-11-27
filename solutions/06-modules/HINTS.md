# Hints: the unit 6 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants a second module call, a module output hostname, a root output,
and a VM with 2048 MiB.

## Hint 2
Copy the module "web" block, drop the for_each, change the name and the memory;
outputs go in modules/vm/outputs.tf and the root outputs.tf.

## Hint 3
name = "${var.name}-jump", hostname = "jump", memory_mib = 2048; the module
output hostname returns the hostname input; run tofu init first, because a new
module call needs it.
