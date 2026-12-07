locals {
  projects = {
    marketing = "marketing"
    analytics = "analytics"
  }
  vm_metadata = {
    user-data          = data.template_file.cloudinit.rendered
    serial-port-enable = "1"
  }
}

data "template_file" "cloudinit" {
  template = file("${path.module}/cloud-init.yml")

  vars = {
    ssh_authorized_keys = jsonencode([trimspace(var.vms_ssh_root_key)])
  }
}

module "vpc_dev" {
  source = "./vpc"

  env_name = var.vpc_name
  zone     = var.default_zone
  cidr     = var.default_cidr
}

moved {
  from = yandex_vpc_network.develop
  to   = module.vpc_dev.yandex_vpc_network.this
}

moved {
  from = yandex_vpc_subnet.develop
  to   = module.vpc_dev.yandex_vpc_subnet.this
}

module "marketing_vm" {
  source = "git::https://github.com/udjin10/yandex_compute_instance.git?ref=0f41ce711a18cd1a0cb037f21ab3c4acc9257c88"

  env_name               = var.vpc_name
  network_id             = module.vpc_dev.subnet.network_id
  subnet_zones           = [module.vpc_dev.subnet.zone]
  subnet_ids             = [module.vpc_dev.subnet.id]
  instance_name          = local.projects.marketing
  instance_count         = 1
  image_family           = var.vm_image_family
  platform               = var.vm_platform
  instance_core_fraction = var.vm_core_fraction
  public_ip              = true
  preemptible            = true

  labels   = { project = local.projects.marketing }
  metadata = local.vm_metadata
}

module "analytics_vm" {
  source = "git::https://github.com/udjin10/yandex_compute_instance.git?ref=0f41ce711a18cd1a0cb037f21ab3c4acc9257c88"

  env_name               = var.vpc_name
  network_id             = module.vpc_dev.subnet.network_id
  subnet_zones           = [module.vpc_dev.subnet.zone]
  subnet_ids             = [module.vpc_dev.subnet.id]
  instance_name          = local.projects.analytics
  instance_count         = 1
  image_family           = var.vm_image_family
  platform               = var.vm_platform
  instance_core_fraction = var.vm_core_fraction
  public_ip              = true
  preemptible            = true

  labels   = { project = local.projects.analytics }
  metadata = local.vm_metadata
}

