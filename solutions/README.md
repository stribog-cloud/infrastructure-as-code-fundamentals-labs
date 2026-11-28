# Worked solutions

One folder for each unit's practice task (units 1 to 10). Try the task first: each folder holds one
correct answer, with only the files you change or add, and a README with the `cp` commands.

| Folder | Unit | The practice task |
|---|---|---|
| `01-first-vm` | 1, Your first VM | the VM's memory set to 1536 MiB, and a new output that shows it |
| `02-networks` | 2, Virtual networks | a third VM, `web-3`, and its output (a patch) |
| `03-storage` | 3, Storage | a data disk for `web-2`, kept across a rebuild and grown to 2 GiB |
| `04-configuration` | 4, Configuration | a second Ansible role, `ncdu`, added to `site.yml` |
| `05-many-machines` | 5, Many machines | a fleet of three VMs through the variable only, with a limit and a naming rule |
| `06-modules` | 6, Modules | one more machine from the module, and a module output |
| `07-state` | 7, State | the state moved to a new key in the same bucket (`backend.tf`) |
| `08-golden-images` | 8, Golden images | image version 2 built with Packer (with `tree` and a release line), the fleet moved to it |
| `09-environments` | 9, Environments and testing | a second dev web server, the dev test changed to say two, and a new test run that can fail |
| `10-capstone` | 10, Capstone | a `report` machine on the back network |

## `catch-up.sh`

Units 1 to 9 also have a `catch-up.sh`: one command that makes that unit's folder again
as the unit leaves it, so that the next unit can carry it forward (the files of its last
episode, your key pair, and from unit 7 on the store's keys; no VM is built, and your
own files stay). For example, before unit 3 without `~/networks`:
`bash ~/iac-labs/solutions/02-networks/catch-up.sh`.

## `HINTS.md`

Every folder has a `HINTS.md` with three hints, from a nudge to nearly the answer. Try for 15
minutes before you open hint 1, and wait again before the next one. `./check.sh --hint 1` (or 2,
or 3), run in the lab folder, prints the same text.

## `wrong/`

A `wrong/` folder holds answers that look right and are not. They are for the repo's own tests
(`tests/check-negative.sh` in each lab), which apply each one to a copy of the lab and require
the listed checks of `check.sh` to FAIL: proof that `check.sh` can fail. You do not need them.
Each wrong answer is a patch (`NAME.patch`, applied with `patch -p1`) with a `NAME.expect` file
that lists the checks that must fail (units 6 to 10 also have `NAME.run`, the commands that
bring the lab to that state), and `untouched.expect` lists the checks that fail on the lab
before you have done anything.
