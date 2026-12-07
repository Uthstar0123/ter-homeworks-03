output "subnet" {
  description = "The created subnet, including its ID, network ID, zone and CIDR blocks."
  value       = yandex_vpc_subnet.this
}
