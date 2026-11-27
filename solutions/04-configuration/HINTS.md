# Hints: unit 4 practice (the ncdu role)

Try for 15 minutes before you open hint 1, and wait again before the next one.
`./check.sh --hint 1` (or 2, 3) prints the same text.

## Hint 1

The check reads the role folder, site.yml, and each VM: the package, a config file
with the VM's own name, the nginx page. Before a real run, preview it with
ansible-playbook -i inventory.ini site.yml --check --diff: it applies nothing.

## Hint 2

Look at the nginx role next to it: the apt module installs, the template module
writes a file; the VM's name is inventory_hostname.

## Hint 3

The role has two tasks. Each is a name: and one module call with its arguments, in
the shape of the nginx role's tasks. The first task installs a package, the second
writes a file from a template. The template's first line is a comment that uses the
variable that holds the VM's own name.
