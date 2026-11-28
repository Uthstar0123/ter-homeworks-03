resource "local_file" "hosts_cfg" {
  content = templatefile("${path.module}/hosts.tftpl", {
    webservers = yandex_compute_instance.web
    databases  = values(yandex_compute_instance.db)
    storage    = [yandex_compute_instance.storage]
  })
  filename = "${abspath(path.module)}/${var.ansible_inventory_filename}"
}

resource "null_resource" "web_hosts_provision" {
  count = var.web_provision ? 1 : 0

  depends_on = [
    local_file.hosts_cfg,
    yandex_compute_instance.web,
    yandex_compute_instance.db,
    yandex_compute_instance.storage,
  ]

  provisioner "local-exec" {
    command    = "eval $(ssh-agent) && cat ~/.ssh/id_ed25519 | ssh-add -"
    on_failure = continue
  }

  provisioner "local-exec" {
    command     = "ansible-playbook -i ${abspath(path.module)}/${var.ansible_inventory_filename} ${abspath(path.module)}/${var.ansible_playbook_file}"
    on_failure  = continue
    environment = { ANSIBLE_HOST_KEY_CHECKING = "False" }
  }

  triggers = {
    template_rendered = local_file.hosts_cfg.content
    playbook_src_hash = try(filemd5("${abspath(path.module)}/${var.ansible_playbook_file}"), "")
  }
}
