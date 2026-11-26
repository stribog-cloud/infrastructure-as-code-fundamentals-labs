# The inputs of the web stack: everything that can differ between one environment and the next. An environment (envs/dev,
# envs/prod) gives each one a value. The stack is unit 8's fleet and network, packaged once more: a module that calls
# the VM module (modules/vm). The environments call this one, so each of them is a few lines.

variable "name" {
  description = "The environment's name: the prefix of every object it creates (dev gives dev-net, dev-web-1...)"
  type        = string
}

# A rule for the value: if it is not a /24 network in 10.x.y.0, plan and apply stop with the error message, before
# anything is built. cidrhost() below needs a real network address; the regex keeps the stack to a private /24.
variable "subnet" {
  description = "The network of the environment, as 10.x.y.0/24: each environment has its own"
  type        = string

  validation {
    condition     = can(regex("^10\\.[0-9]{1,3}\\.[0-9]{1,3}\\.0/24$", var.subnet))
    error_message = "The subnet must be a private /24 network that starts with 10. and ends with .0/24, like 10.20.9.0/24."
  }
}

variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)

  validation {
    condition     = length(var.web) >= 1 && length(var.web) <= 4
    error_message = "An environment must have 1 to 4 web servers: this lab host has room for at most 4."
  }
}

variable "memory_mib" {
  description = "Memory of each web server, in MiB"
  type        = number
}

variable "vcpu" {
  description = "Virtual CPUs of each web server"
  type        = number
}

variable "base_image" {
  description = "Disk image the VM disks start from: the plain Ubuntu cloud image, or a golden image from unit 8"
  type        = string
}

variable "ssh_public_key" {
  description = "Public key installed for the learner user"
  type        = string
}
