# Used by tests/check-negative.sh (run in labs/10-capstone: store started, stack applied
# and configured, so the lab is untouched: no report machine).
configure() { # write the inventory, run the playbook twice (the second run changes nothing)
  tofu output -raw ansible_inventory > ansible/inventory.ini
  (cd ansible && ansible-playbook -i inventory.ini site.yml > /dev/null &&
    ansible-playbook -i inventory.ini site.yml > /dev/null)
}
# neg_baseline: the untouched, applied lab.
neg_baseline() {
  git checkout -q -- main.tf outputs.tf inventory.tftpl ansible/site.yml \
    ansible/roles/db/templates/pg_hba.conf.j2
  rm -rf ansible/roles/report
  systemctl is-active -q versitygw@lab || store/start.sh > /dev/null
  source store/.env
  tofu init -input=false > /dev/null &&
    tofu apply -auto-approve -input=false > /dev/null &&
    configure
}
# neg_solve: the shipped solution, copied as its README says, applied and configured.
neg_solve() {
  cp -r ../../solutions/10-capstone/done/. .
  tofu init -input=false > /dev/null &&
    tofu apply -auto-approve -input=false > /dev/null &&
    configure
}
