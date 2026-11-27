# Used by tests/check-negative.sh (run in labs/08-golden-images: store started, keys
# loadable, the v1 fleet applied and configured).
images=/var/lib/libvirt/images
# configure: the inventory and the playbook, as after every apply that makes VMs
neg_configure() {
  tofu output -raw ansible_inventory > ansible/inventory.ini
  (cd ansible && ansible-playbook -i inventory.ini site.yml > /dev/null)
}
# neg_baseline: the untouched, applied lab: the v1 fleet, no v2 image, no output-2.
# The fleet moves back first (its disks start from v2), and only then is v2 removed.
neg_baseline() {
  git checkout -q -- packer/ubuntu.pkr.hcl variables.tf
  source store/.env
  tofu apply -auto-approve -input=false > /dev/null
  neg_configure
  sudo rm -f "$images/golden-ubuntu-26.04-v2.qcow2"
  rm -rf packer/output-2
}
# neg_solve: the shipped solution, copied as its README says, built, applied, configured.
neg_solve() {
  cp ../../solutions/08-golden-images/packer/ubuntu.pkr.hcl packer/ubuntu.pkr.hcl
  cp ../../solutions/08-golden-images/variables.tf variables.tf
  (cd packer && packer build -var version=2 . > /dev/null)
  sudo install -m 0644 packer/output-2/golden-ubuntu-26.04-v2.qcow2 "$images/"
  source store/.env
  tofu apply -auto-approve -input=false > /dev/null
  neg_configure
}
