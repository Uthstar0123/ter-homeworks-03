variable "cloud_id" { type = string }
variable "folder_id" { type = string }
variable "zone" {
  type    = string
  default = "ru-central1-a"
}
variable "name_prefix" {
  type    = string
  default = "netology-exam"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,39}[a-z0-9]$", var.name_prefix))
    error_message = "Use a short lowercase cloud resource prefix."
  }
}
variable "ssh_user" {
  type    = string
  default = "yc-user"
  validation {
    condition     = can(regex("^[a-z][a-z0-9_-]{0,30}$", var.ssh_user)) && var.ssh_user != "root"
    error_message = "Use a non-root Linux user name."
  }
}
variable "ssh_public_key_path" { type = string }
variable "ssh_source_cidr" {
  type = string
  validation {
    condition     = can(cidrnetmask(var.ssh_source_cidr)) && try(split("/", var.ssh_source_cidr)[1] == "32", false)
    error_message = "Set the operator's public IPv4 as a single /32; do not expose SSH to everyone."
  }
}
variable "db_name" { type = string }
variable "db_user" { type = string }
variable "db_password" {
  type      = string
  sensitive = true
  ephemeral = true
  nullable  = false
  validation {
    condition     = length(var.db_password) >= 16
    error_message = "Use at least 16 characters for the DB password."
  }
}
variable "image_tag" {
  type    = string
  default = "v1"
  validation {
    condition     = can(regex("^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$", var.image_tag))
    error_message = "Not a Docker tag."
  }
}
variable "db_password_version" {
  type    = number
  default = 1
  validation {
    condition     = var.db_password_version >= 1 && floor(var.db_password_version) == var.db_password_version
    error_message = "Use a positive integer; increment when rotating the password."
  }
}
