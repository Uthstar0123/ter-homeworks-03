terraform {
  required_providers {
    yandex = {
      source = "yandex-cloud/yandex"
    }
    local = {
      source = "hashicorp/local"
    }
    null = {
      source = "hashicorp/null"
    }
  }
  required_version = ">= 1.12.0"
}

provider "yandex" {
  token                    = var.token == "" ? null : var.token
  service_account_key_file = fileexists("${path.module}/key.json") ? file("${path.module}/key.json") : null
  cloud_id                 = var.cloud_id
  folder_id                = var.folder_id
  zone                     = var.default_zone
}