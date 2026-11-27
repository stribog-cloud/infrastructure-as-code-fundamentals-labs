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
  default     = "file:///var/lib/libvirt/images/ubuntu-26.04-server-cloudimg-amd64.img"
}

# Ubuntu's checksum list sits next to the image, in a dated release folder, not in the
# moving "release/" folder (setup/03-ubuntu-image.sh downloads the same one). The
# template builds "<site>/<release>/SHA256SUMS" from these two; Packer finds the image's
# line.
variable "cloud_image_site" {
  description = "Where Ubuntu publishes the 26.04 cloud images"
  type        = string
  default     = "file:https://cloud-images.ubuntu.com/releases/26.04"
}

variable "cloud_image_release" {
  description = "The dated release folder of the image, locked 2026-11-27"
  type        = string
  default     = "release-20261108"
}
