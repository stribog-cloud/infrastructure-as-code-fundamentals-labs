# Hints: unit 4 practice (the ncdu role)

Try for 15 minutes before you open hint 1, and wait again before the next one.
`./check.sh --hint 1` (or 2, 3) prints the same text.

## Hint 1

The check reads the role folder, site.yml, and each VM: the package, a config file
with the VM's own name, the nginx page.

## Hint 2

Look at the nginx role next to it: the apt module installs, the template module
writes a file; the VM's name is inventory_hostname.

## Hint 3

Task 1: ansible.builtin.apt with name: ncdu and state: present; task 2:
ansible.builtin.template from ncdu.conf.j2 to /etc/ncdu.conf; the first line of
the template is a comment: Managed by Ansible for {{ inventory_hostname }}
