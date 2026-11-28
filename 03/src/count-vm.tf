resource "yandex_compute_instance" "web" {
  depends_on = [yandex_compute_instance.db]

  count = var.vm_web_count

  name        = "${var.vm_web_name_prefix}-${count.index + 1}"
  hostname    = "${var.vm_web_name_prefix}-${count.index + 1}"
  platform_id = var.vm_web_resources.platform_id
  zone        = var.vm_web_resources.zones[count.index % length(var.vm_web_resources.zones)]

  resources {
    cores         = var.vm_web_resources.cores
    memory        = var.vm_web_resources.memory
    core_fraction = var.vm_web_resources.core_fraction
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.image_id
      size     = var.vm_web_resources.disk_size
      type     = var.vm_web_resources.disk_type
    }
  }

  scheduling_policy {
    preemptible = var.vm_web_resources.preemptible
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.develop[var.vm_web_resources.zones[count.index % length(var.vm_web_resources.zones)]].id
    nat                = var.vm_web_resources.nat
    security_group_ids = [yandex_vpc_security_group.example.id]
  }

  metadata                  = local.vm_metadata
  allow_stopping_for_update = var.vm_allow_stopping_for_update
}
