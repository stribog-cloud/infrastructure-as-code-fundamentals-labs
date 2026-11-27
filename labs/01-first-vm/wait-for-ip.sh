#!/usr/bin/env bash
# Usage: ./wait-for-ip.sh <vm-name>   Waits until libvirt reports an IPv4 address
# for the VM (up to 2 minutes). OpenTofu runs this after the VM starts: the
# network hands out the address a few seconds after boot.
set -euo pipefail
name="${1:?usage: wait-for-ip.sh <vm-name>}"

for _ in $(seq 60); do
  # The lease table of the VM's network: a line with "ipv4" once it has an address.
  # (The output goes into a variable first: grep -q would close the pipe early.)
  leases=$(virsh -c qemu:///system domifaddr "$name" --source lease || true)
  if grep -q ipv4 <<< "$leases"; then
    exit 0
  fi
  sleep 2
done

echo "no address for $name after 2 minutes" >&2
exit 1
