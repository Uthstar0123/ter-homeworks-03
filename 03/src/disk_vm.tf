resource "yandex_compute_disk" "storage_disks" {
  count = var.storage_disks.count

  name = "${var.storage_disks.name_prefix}-${count.index + 1}"
  type = var.storage_disks.type
  zone = var.storage_disks.zone
  size = var.storage_disks.size
}

resource "yandex_compute_instance" "storage" {
  name        = var.vm_storage.name
  hostname    = var.vm_storage.name
  platform_id = var.vm_storage.platform_id
  zone        = var.vm_storage.zone

  resources {
    cores         = var.vm_storage.cores
    memory        = var.vm_storage.memory
    core_fraction = var.vm_storage.core_fraction
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.image_id
      size     = var.vm_storage.disk_size
      type     = var.vm_storage.disk_type
    }
  }

  dynamic "secondary_disk" {
    for_each = { for disk in yandex_compute_disk.storage_disks : disk.name => disk }
    content {
      disk_id = secondary_disk.value.id
    }
  }

  scheduling_policy {
    preemptible = var.vm_storage.preemptible
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.develop[var.vm_storage.zone].id
    nat                = var.vm_storage.nat
    security_group_ids = [yandex_vpc_security_group.example.id]
  }

  metadata                  = local.vm_metadata
  allow_stopping_for_update = var.vm_allow_stopping_for_update
}
