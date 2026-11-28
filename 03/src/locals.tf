locals {
  ssh_public_key_path = fileexists(pathexpand("~/.ssh/id_rsa.pub")) ? "~/.ssh/id_rsa.pub" : var.ssh_public_key_path
  ssh_public_key      = trimspace(file(local.ssh_public_key_path))

  vm_metadata = merge(var.metadata, {
    ssh-keys = "${var.vm_ssh_user}:${local.ssh_public_key}"
  })
}
