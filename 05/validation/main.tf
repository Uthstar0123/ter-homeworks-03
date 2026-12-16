terraform {
  required_version = "~> 1.17.0"
}

variable "ip" {
  type        = string
  description = "ip-адрес"
  nullable    = false
  default     = "192.168.0.1"

  validation {
    condition     = can(cidrhost("${var.ip}/32", 0)) && can(cidrnetmask("${var.ip}/32"))
    error_message = "Укажите корректный IPv4-адрес."
  }
}

variable "ips" {
  type        = list(string)
  description = "список ip-адресов"
  nullable    = false
  default     = ["192.168.0.1", "1.1.1.1", "127.0.0.1"]

  validation {
    condition = alltrue([
      for ip in var.ips : can(cidrhost("${ip}/32", 0)) && can(cidrnetmask("${ip}/32"))
    ])
    error_message = "Все элементы списка должны быть корректными IPv4-адресами."
  }
}
