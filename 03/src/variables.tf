###cloud vars
variable "token" {
  type        = string
  default     = null
  sensitive   = true
  description = "OAuth-token; https://cloud.yandex.ru/docs/iam/concepts/authorization/oauth-token"
}

variable "cloud_id" {
  type        = string
  description = "https://cloud.yandex.ru/docs/resource-manager/operations/cloud/get-id"
}

variable "folder_id" {
  type        = string
  description = "https://cloud.yandex.ru/docs/resource-manager/operations/folder/get-id"
}

variable "default_zone" {
  type        = string
  default     = "ru-central1-a"
  description = "https://cloud.yandex.ru/docs/overview/concepts/geo-scope"
}

variable "vpc_name" {
  type        = string
  default     = "develop"
  description = "VPC network&subnet name"
}

variable "subnets" {
  type = map(object({
    zone = string
    cidr = list(string)
  }))
  default = {
    "ru-central1-a" = {
      zone = "ru-central1-a"
      cidr = ["10.0.1.0/24"]
    }
    "ru-central1-d" = {
      zone = "ru-central1-d"
      cidr = ["10.0.2.0/24"]
    }
    "ru-central1-e" = {
      zone = "ru-central1-e"
      cidr = ["10.0.3.0/24"]
    }
  }
  description = "VPC subnets per availability zone"
}

variable "vm_image_family" {
  type        = string
  default     = "ubuntu-2004-lts"
  description = "OS image family for VMs"
}

variable "vm_ssh_user" {
  type        = string
  default     = "ubuntu"
  description = "Default SSH username for VMs"
}

variable "ssh_public_key_path" {
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
  description = "Fallback path to SSH public key"
}

variable "metadata" {
  type = map(string)
  default = {
    serial-port-enable = "1"
  }
  description = "Common VM metadata parameters"
}

variable "vm_allow_stopping_for_update" {
  type        = bool
  default     = true
  description = "Allow Terraform to stop VMs when updating parameters"
}

variable "vm_web_count" {
  type        = number
  default     = 2
  description = "Number of web VMs to create with count"
}

variable "vm_web_name_prefix" {
  type        = string
  default     = "web"
  description = "Name and hostname prefix for web VMs"
}

variable "vm_web_resources" {
  type = object({
    zones         = list(string)
    platform_id   = string
    cores         = number
    memory        = number
    core_fraction = number
    disk_size     = number
    disk_type     = string
    preemptible   = bool
    nat           = bool
  })
  default = {
    zones         = ["ru-central1-a", "ru-central1-d"]
    platform_id   = "standard-v3"
    cores         = 2
    memory        = 2
    core_fraction = 20
    disk_size     = 10
    disk_type     = "network-ssd"
    preemptible   = true
    nat           = true
  }
  description = "Configuration for web VMs"
}

variable "each_vm" {
  type = list(object({
    vm_name       = string
    cpu           = number
    ram           = number
    disk_volume   = number
    zone          = optional(string, "ru-central1-a")
    core_fraction = optional(number, 20)
    platform_id   = optional(string, "standard-v3")
    disk_type     = optional(string, "network-hdd")
    preemptible   = optional(bool, true)
    nat           = optional(bool, true)
  }))
  default = [
    {
      vm_name     = "main"
      cpu         = 2
      ram         = 2
      disk_volume = 10
      zone        = "ru-central1-a"
    },
    {
      vm_name     = "replica"
      cpu         = 4
      ram         = 4
      disk_volume = 11
      zone        = "ru-central1-d"
    }
  ]
  description = "List of database VMs to create with for_each"
}

variable "storage_disks" {
  type = object({
    count       = number
    name_prefix = string
    type        = string
    size        = number
    zone        = string
  })
  default = {
    count       = 3
    name_prefix = "storage-disk"
    type        = "network-hdd"
    size        = 1
    zone        = "ru-central1-e"
  }
  description = "Additional disks configuration for storage VM"
}

variable "vm_storage" {
  type = object({
    name          = string
    zone          = string
    platform_id   = string
    cores         = number
    memory        = number
    core_fraction = number
    disk_size     = number
    disk_type     = string
    preemptible   = bool
    nat           = bool
  })
  default = {
    name          = "storage"
    zone          = "ru-central1-e"
    platform_id   = "standard-v3"
    cores         = 2
    memory        = 2
    core_fraction = 20
    disk_size     = 10
    disk_type     = "network-hdd"
    preemptible   = true
    nat           = true
  }
  description = "Configuration for the single storage VM"
}

variable "ansible_inventory_filename" {
  type        = string
  default     = "hosts.ini"
  description = "Output filename for generated Ansible inventory"
}

variable "web_provision" {
  type        = bool
  default     = false
  description = "Enable ansible-playbook provisioning via null_resource"
}

variable "ansible_playbook_file" {
  type        = string
  default     = "test.yml"
  description = "Ansible playbook filename"
}
