variable "env_name" {
  description = "Name of the network and subnet."
  type        = string
}

variable "zone" {
  description = "Availability zone for the subnet."
  type        = string
}

variable "cidr" {
  description = "IPv4 CIDR blocks for the subnet."
  type        = list(string)
}
