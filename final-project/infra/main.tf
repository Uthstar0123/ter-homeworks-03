resource "yandex_vpc_network" "exam" { name = var.name_prefix }
resource "yandex_vpc_subnet" "app" {
  name           = "${var.name_prefix}-app"
  network_id     = yandex_vpc_network.exam.id
  zone           = var.zone
  v4_cidr_blocks = ["10.93.10.0/24"]
}
resource "yandex_vpc_subnet" "db" {
  name           = "${var.name_prefix}-db"
  network_id     = yandex_vpc_network.exam.id
  zone           = var.zone
  v4_cidr_blocks = ["10.93.20.0/24"]
}
resource "yandex_vpc_security_group" "app" {
  name       = "${var.name_prefix}-app"
  network_id = yandex_vpc_network.exam.id
  ingress {
    description    = "Operator SSH"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = [var.ssh_source_cidr]
  }
  dynamic "ingress" {
    for_each = toset(["80", "443"])
    content {
      protocol       = "TCP"
      port           = tonumber(ingress.value)
      v4_cidr_blocks = ["0.0.0.0/0"]
    }
  }
  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "yandex_vpc_security_group" "db" {
  name       = "${var.name_prefix}-db"
  network_id = yandex_vpc_network.exam.id
  ingress {
    description       = "MySQL only from app instances"
    protocol          = "TCP"
    port              = 3306
    security_group_id = yandex_vpc_security_group.app.id
  }
}
resource "yandex_container_registry" "exam" { name = var.name_prefix }
resource "yandex_iam_service_account" "app" { name = "${var.name_prefix}-vm" }
resource "yandex_container_registry_iam_binding" "pull" {
  registry_id = yandex_container_registry.exam.id
  role        = "container-registry.images.puller"
  members     = ["serviceAccount:${yandex_iam_service_account.app.id}"]
}
data "yandex_compute_image" "ubuntu" { family = "ubuntu-2404-lts" }
resource "yandex_compute_instance" "app" {
  name               = "${var.name_prefix}-vm"
  zone               = var.zone
  platform_id        = "standard-v3"
  service_account_id = yandex_iam_service_account.app.id
  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      size     = 20
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.app.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.app.id]
  }
  metadata = {
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_user = var.ssh_user
      ssh_key  = trimspace(file(pathexpand(var.ssh_public_key_path)))
    })
  }
  lifecycle {
    precondition {
      condition     = can(regex("^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(256|384|521)) [A-Za-z0-9+/=]+( [^\\r\\n]*)?$", trimspace(file(pathexpand(var.ssh_public_key_path)))))
      error_message = "Expected a single OpenSSH public key (.pub), never the private key."
    }
  }
}
resource "yandex_mdb_mysql_cluster" "exam" {
  name               = var.name_prefix
  environment        = "PRESTABLE"
  network_id         = yandex_vpc_network.exam.id
  version            = "8.0"
  security_group_ids = [yandex_vpc_security_group.db.id]
  resources {
    resource_preset_id = "s2.micro"
    disk_type_id       = "network-ssd"
    disk_size          = 16
  }
  host {
    zone             = var.zone
    subnet_id        = yandex_vpc_subnet.db.id
    assign_public_ip = false
  }
}
resource "yandex_mdb_mysql_database" "app" {
  cluster_id = yandex_mdb_mysql_cluster.exam.id
  name       = var.db_name
}
resource "yandex_mdb_mysql_user" "app" {
  cluster_id          = yandex_mdb_mysql_cluster.exam.id
  name                = var.db_user
  password_wo         = var.db_password
  password_wo_version = var.db_password_version
  permission {
    database_name = yandex_mdb_mysql_database.app.name
    roles         = ["ALL"]
  }
}
