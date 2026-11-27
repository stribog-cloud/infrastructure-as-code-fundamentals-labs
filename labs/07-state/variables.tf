variable "name" {
  description = "Prefix for every object this lab creates"
  type        = string
  default     = "state"
}

# The web servers: one module copy, so one VM, for every name in this set (as in unit
# 5). set(string): a collection of names, each at most once, in no order. for_each needs
# a set (or a map), not a list.
variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)
  default     = ["web-1", "web-2"]

  # A rule the value must follow. If it does not, plan and apply stop with the error
  # message, before anything is built.
  validation {
    condition     = length(var.web) >= 1 && length(var.web) <= 4
    error_message = "The fleet must have 1 to 4 web servers: this host fits at most 4."
  }
}

variable "memory_mib" {
  description = "Memory of each web server, in MiB"
  type        = number
  default     = 1024
}

variable "base_image" {
  description = "Ubuntu cloud image, the read-only backing file of the VM disks"
  type        = string
  default     = "/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user"
  type        = string
  default     = "lab_key.pub"
}

# A stand-in for a secret (a token, a password), to see what "sensitive" does and what it
# does not do. The default is a made-up value for this lab: never put a real secret in a
# default or in a .tfvars file that goes into git.
variable "demo_token" {
  description = "A made-up token, to see where a sensitive value shows up"
  type        = string
  default     = "lab-demo-token"
  sensitive   = true
}
