# Used by tests/check-negative.sh (run in labs/06-modules, VMs applied).
# neg_baseline: the untouched, applied lab (web-1 and web-2, no jump).
neg_baseline() {
  git checkout -q -- main.tf outputs.tf modules/vm/outputs.tf modules/vm/main.tf
  tofu init -input=false >/dev/null && tofu apply -auto-approve -input=false >/dev/null
}
# neg_solve: the shipped solution, copied as its README says, then applied.
neg_solve() {
  cp ../../solutions/06-modules/main.tf main.tf
  cp ../../solutions/06-modules/outputs.tf outputs.tf
  cp ../../solutions/06-modules/modules/vm/outputs.tf modules/vm/outputs.tf
  tofu init -input=false >/dev/null && tofu apply -auto-approve -input=false >/dev/null
}
