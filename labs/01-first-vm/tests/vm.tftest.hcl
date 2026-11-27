# Plan-only checks: no VM is created.
run "vm_shape" {
  command = plan

  assert {
    condition = (
      libvirt_domain.web.vcpu == 2 &&
      libvirt_domain.web.memory == var.memory_mib
    )
    error_message = "VM must have 2 vCPU and the memory the variable says"
  }

  assert {
    condition     = startswith(libvirt_domain.web.name, "first-vm-")
    error_message = "Every object name must start with first-vm-"
  }
}
