# Used by tests/check-negative.sh (run in labs/09-environments: store started, dev with one
# web server and prod with two applied, store/.env present).
# neg_baseline: the untouched, applied lab: dev with web-1 only, prod with web-1 and web-2.
neg_baseline() {
  git checkout -q -- envs/dev/dev.auto.tfvars envs/dev/tests/dev.tftest.hcl
  systemctl is-active -q versitygw@lab || store/start.sh >/dev/null
  source store/.env
  tofu -chdir=envs/dev init -input=false >/dev/null
  tofu -chdir=envs/dev apply -auto-approve -input=false >/dev/null
}
# neg_solve: the shipped solution, copied as its README says, then dev applied.
neg_solve() {
  cp ../../solutions/09-environments/envs/dev/dev.auto.tfvars envs/dev/dev.auto.tfvars
  cp ../../solutions/09-environments/envs/dev/tests/dev.tftest.hcl envs/dev/tests/dev.tftest.hcl
  source store/.env
  tofu -chdir=envs/dev apply -auto-approve -input=false >/dev/null
}
