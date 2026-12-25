output "vm_public_ip" { value = yandex_compute_instance.app.network_interface[0].nat_ip_address }
output "registry_id" { value = yandex_container_registry.exam.id }
output "db_host" { value = one(yandex_mdb_mysql_cluster.exam.host[*].fqdn) }
output "db_name" { value = yandex_mdb_mysql_database.app.name }
output "db_user" { value = yandex_mdb_mysql_user.app.name }
output "ssh_user" { value = var.ssh_user }
output "image_uri" { value = "cr.yandex/${yandex_container_registry.exam.id}/exam-app:${var.image_tag}" }
