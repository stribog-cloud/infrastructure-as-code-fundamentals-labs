# Hints: the unit 10 practice

Stuck for 15 minutes? Open hint 1. Open the next one only if you are still stuck.
`./check.sh --hint 1` (or 2, or 3) prints the same text.

## Hint 1
The check wants a fifth machine on the back network that can read the database
while the load balancer is still refused.

## Hint 2
A module call like db's, an inventory group of its own, a role that writes
.pgpass, and the database allowing the new group in pg_hba.conf.

## Hint 3
pg_hba.conf.j2 loops over the web servers; make the loop cover groups['web'] +
groups['reporting']; run the playbook after writing the inventory again.
