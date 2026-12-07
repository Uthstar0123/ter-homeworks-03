output "vm_public_ips" {
  description = "One public IPv4 address per project."
  value = {
    marketing = one(module.marketing_vm.external_ip_address)
    analytics = one(module.analytics_vm.external_ip_address)
  }
}
