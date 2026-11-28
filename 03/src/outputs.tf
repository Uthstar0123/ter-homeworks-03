output "vms_info" {
  description = "List of VMs created using count and for_each"
  value = [
    for vm in concat(yandex_compute_instance.web, values(yandex_compute_instance.db)) : {
      name = vm.name
      id   = vm.id
      fqdn = vm.fqdn
    }
  ]
}
