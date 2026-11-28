resource "yandex_vpc_network" "develop" {
  name = var.vpc_name
}

resource "yandex_vpc_subnet" "develop" {
  for_each = var.subnets

  name           = "${var.vpc_name}-${each.key}"
  zone           = each.value.zone
  network_id     = yandex_vpc_network.develop.id
  v4_cidr_blocks = each.value.cidr
}

data "yandex_compute_image" "ubuntu" {
  family = var.vm_image_family
}
