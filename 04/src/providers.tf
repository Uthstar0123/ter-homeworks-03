terraform {
  required_version = "~> 1.17.0"

  required_providers {
    yandex = {
      source = "yandex-cloud/yandex"
    }
    template = {
      source  = "hashicorp/template"
      version = "2.2.0"
    }
  }
}

provider "yandex" {
  zone = var.default_zone
}
