# Tells OpenTofu where each object went when unit 5's code moved into the module: the
# same objects, new addresses. With these blocks the plan moves the entries in the state
# and builds nothing. Without them, OpenTofu sees objects in the state that the code no
# longer has (to destroy) and objects in the code that the state does not have (to
# create). One block for each object: 4 for each machine. web-1 and web-2 are the
# machines of unit 5 at its default. A file must end in .tf to be read: this one ships
# as moved.tf.example so that you can read the plan without it first; episode 27's
# start set has it as moved.tf, with the first block left for you to type.

moved {
  # TYPE HERE (1): the first move: from the old address, to the address in the module
  # shape: from = libvirt_volume.disk["web-1"]
  # shape: to   = module.web["web-1"].libvirt_volume.disk
}

moved {
  from = libvirt_cloudinit_disk.init["web-1"]
  to   = module.web["web-1"].libvirt_cloudinit_disk.init
}

moved {
  from = libvirt_volume.init["web-1"]
  to   = module.web["web-1"].libvirt_volume.init
}

moved {
  from = libvirt_domain.web["web-1"]
  to   = module.web["web-1"].libvirt_domain.this
}

moved {
  from = libvirt_volume.disk["web-2"]
  to   = module.web["web-2"].libvirt_volume.disk
}

moved {
  from = libvirt_cloudinit_disk.init["web-2"]
  to   = module.web["web-2"].libvirt_cloudinit_disk.init
}

moved {
  from = libvirt_volume.init["web-2"]
  to   = module.web["web-2"].libvirt_volume.init
}

moved {
  from = libvirt_domain.web["web-2"]
  to   = module.web["web-2"].libvirt_domain.this
}
