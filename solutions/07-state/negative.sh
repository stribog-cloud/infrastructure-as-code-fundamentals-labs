# Used by tests/check-negative.sh (run in labs/07-state: store started, fleet applied).
shutdown_wait() { # ask the guest to power off, then wait until libvirt says "shut off"
  virsh -c qemu:///system shutdown "$1" || return 1
  for _ in $(seq 90); do
    [ "$(virsh -c qemu:///system domstate "$1")" = "shut off" ] && return 0
    sleep 2
  done
  return 1
}
# neg_baseline: the untouched, applied lab: backend.tf at the old key, web-1 and web-2
# running, nothing at the new key in the store, no lock.txt.
neg_baseline() {
  cp backend.tf.example backend.tf
  rm -f lock.txt
  systemctl is-active -q versitygw@lab || store/start.sh >/dev/null
  source store/.env
  (
    source store/lib.sh
    s3 DELETE "$BUCKET/practice/terraform.tfstate" -o /dev/null || true
    s3 DELETE "$BUCKET/practice/terraform.tfstate.tflock" -o /dev/null || true
  )
  tofu init -migrate-state -force-copy -input=false >/dev/null
  tofu apply -auto-approve -input=false >/dev/null
}
# neg_solve: the shipped solution: the new key, the drift, the repair held at its prompt
# in "terminal 1" while "terminal 2" is refused and saves lock.txt.
neg_solve() {
  cp ../../solutions/07-state/backend.tf backend.tf
  source store/.env
  tofu init -migrate-state -force-copy -input=false >/dev/null
  shutdown_wait state-web-2
  ( { sleep 45; echo yes; } | tofu apply > /tmp/neg-apply.txt 2>&1 ) &
  for _ in $(seq 60); do store/ls.sh | grep -q '\.tflock$' && break; sleep 1; done
  tofu plan 2>&1 | tee lock.txt >/dev/null
  wait
}
