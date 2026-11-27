Planned error of episode 41. Fixture: a third web server (`web-3`, the worked change of
`episodes/ep41b/`) built with `tofu apply`, but the inventory is not written and the playbook is not run
again. `command.txt` is the command, run on web-3. `expected.txt` is the real output of the proof run
(the address in it differs from run to run: the proof compares the first words). `fix.txt` is the fix.
