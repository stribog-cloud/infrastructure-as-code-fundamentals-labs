Planned error of episode 36. Fixture: the finished template, a first `packer build -var version=1 .` that
has succeeded (so `packer/output-1/` exists), and the command in `command.txt` run a second time.
`expected.txt` is the real output of the proof run (the same in every run apart from the time Packer
prints). `fix.txt` is the one-line fix: a version is a file name and is never overwritten, so build a new one
(or remove `packer/output-1/` if the first build is not wanted).
