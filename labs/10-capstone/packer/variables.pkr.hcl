# The inputs of the template, like the variables of an OpenTofu folder. Unit 10: version
# 3 is the default. Unit 8 built version 1 (nginx) and version 2 (nginx and tree); a new
# image gets a new number, and this one adds PostgreSQL.
variable "version" {
  description = "Image version, in the file name. A new build gets a new number."
  type        = string
  default     = "3"
}

# Unit 10: the packages to bake in. Unit 8's template had nginx written into the install
# line; here it is a list.
variable "packages" {
  description = "Packages installed into the image"
  type        = list(string)
  default     = ["nginx", "postgresql"]
}

# The services those packages start, which the build switches off again (the Ansible
# roles switch them on).
variable "services_off" {
  description = "Services installed but not started at boot until a role starts them"
  type        = list(string)
  default     = ["nginx", "postgresql"]
}

variable "cloud_image" {
  description = "The Ubuntu 26.04 cloud image from unit 1 (setup/03-ubuntu-image.sh)"
  type        = string
  default     = "file:///var/lib/libvirt/images/ubuntu-26.04-cloudimg-20261108.img"
}

# The SHA256 of the image file: the same value setup/03-ubuntu-image.sh checks (build
# release-20261108). Packer refuses an image whose checksum differs.
variable "cloud_image_checksum" {
  description = "SHA256 of the Ubuntu cloud image file"
  type        = string
  default     = "7b90593f5532b49b7e3fe3d2743f0d1f0d822e5b07cebcd8e00c0df8069ecab9"
}
