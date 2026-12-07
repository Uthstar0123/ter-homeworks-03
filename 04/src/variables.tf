variable "default_zone" {
  description = "Availability zone for the subnet and virtual machines."
  type        = string
  default     = "ru-central1-a"
}

variable "default_cidr" {
  description = "IPv4 CIDR blocks for the subnet."
  type        = list(string)
  default     = ["10.0.1.0/24"]
}

variable "vpc_name" {
  description = "Name of the network and subnet."
  type        = string
  default     = "develop"
}

variable "vms_ssh_root_key" {
  description = "Public SSH key for the ubuntu user."
  type        = string
}

variable "vm_image_family" {
  description = "Public image family for both virtual machines."
  type        = string
  default     = "ubuntu-2204-lts"
}

variable "vm_platform" {
  description = "Compute platform for both virtual machines."
  type        = string
  default     = "standard-v3"
}

variable "vm_core_fraction" {
  description = "Guaranteed vCPU performance percentage."
  type        = number
  default     = 20
}
