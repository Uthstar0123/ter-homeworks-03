terraform {
  required_version = "~> 1.17.0"
  backend "s3" {
    region                      = "ru-central1"
    endpoints                   = { s3 = "https://storage.yandexcloud.net" }
    use_lockfile                = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

resource "terraform_data" "lock_probe" {
  input = "isolated S3 lock demo"
  provisioner "local-exec" {
    command     = "Start-Sleep -Seconds 90"
    interpreter = ["powershell.exe", "-NoProfile", "-Command"]
  }
}
