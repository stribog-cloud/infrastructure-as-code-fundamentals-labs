# Hints: unit 2 practice (a third VM, web-3)

Try for 15 minutes before you open hint 1, and wait again before the next one.
./check.sh --hint 1 (or 2, 3) prints the same text.

## Hint 1

The check asks web-1 and web-3 to reach each other by name and reads the output
web_3_ip.

## Hint 2

web-3 is the web-2 block with the names changed; the name comes from local-hostname
in its cloud-init settings; outputs go in outputs.tf. A reservation for web-3 would
replace the network under the running VMs: leave it out.

## Hint 3

Copy the four web_2 resources and the data source; keep the same network; change
every web-2 to web-3; do not copy the mac line.
