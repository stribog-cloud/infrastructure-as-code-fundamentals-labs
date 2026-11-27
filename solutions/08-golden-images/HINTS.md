# Hints: the unit 8 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants image v2 with tree, every VM on v2, and a file that says which
image a VM came from.

## Hint 2
Packer variables are var.version; add commands to the provisioner's inline
list; then copy the image, change base_image, apply.

## Hint 3
inline gets echo golden-${var.version} | sudo tee /etc/golden-release; build
with -var version=2; sudo install -m 0644 ...
