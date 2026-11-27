# Hints: the unit 10 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants a fifth machine on the back network that can read the database
while the load balancer is still refused.

## Hint 2
Five places hold a gap, each next to a block that works: a module call like the
database's, an inventory group of its own, a play like the web servers' play, a role
that writes .pgpass and a small script, and the database's list of allowed hosts.

## Hint 3
Copy the shape of the neighbour and change its name, group and address. The role's
two gaps are the same two things the web role does for psql: a password file for the
login, and a one-line script that runs one query. The allowed-hosts template loops over
a list of hosts: the new group must be in that list. Write the inventory again, then run
the playbook.
