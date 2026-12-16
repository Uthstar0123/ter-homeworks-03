terraform {
  required_version = "~> 1.17.0"
}

# Тестовая запись состояния, не создаёт ресурсов в облаке.
resource "terraform_data" "proof" {
  input = "terraform-05-lock-demo"
}
