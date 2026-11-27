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

variable "cloud_image_checksum" {
  description = "Ubuntu's checksum list; Packer finds the line for the image file"
  type        = string

  # a dated release folder, not the moving "release/" folder (setup/03-ubuntu-image.sh)
  default = join("/", [
    "file:https://cloud-images.ubuntu.com/releases/26.04",
    "release-20261108",
    "SHA256SUMS",
  ])
}
