# The inputs of the environment. Their values are in the .auto.tfvars file next to this
# one: OpenTofu reads every file that ends in .auto.tfvars by itself, so you do not have
# to pass it with -var-file.
variable "name" {
  description = "The environment's name: the prefix of every object it creates"
  type        = string
}

variable "subnet" {
  description = "The environment's own network, as 10.x.y.0/24"
  type        = string
}

variable "web" {
  description = "Names of the web servers: one VM for each name"
  type        = set(string)
}

variable "memory_mib" {
  description = "Memory of each web server, in MiB"
  type        = number
}

variable "vcpu" {
  description = "Virtual CPUs of each web server"
  type        = number
}

# The same for every environment, so it has a default here instead of a line in each
# .auto.tfvars. Move an environment to the golden image from unit 8 by changing this (or
# by adding the line to its tfvars): the stack does not care which image it is, because
# nginx is installed on first boot when it is missing.
variable "base_image" {
  # The plain Ubuntu cloud image, or a golden image from unit 8.
  description = "Disk image the VM disks start from"
  type        = string
  default     = "/var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

variable "ssh_public_key_file" {
  description = "Public key installed for the learner user, relative to this folder"
  type        = string
  default     = "../../lab_key.pub"
}
