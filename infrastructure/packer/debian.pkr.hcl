source "proxmox-iso" "debian" {
  proxmox_url              = var.api_url
  insecure_skip_tls_verify = false
  node                     = var.node
  vm_id                    = var.template_id
  vm_name                  = var.template_name
  template_name            = var.template_name
  os                       = "l26"
  cores                    = var.cores
  memory                   = var.memory
  scsi_controller          = "virtio-scsi-pci"
  qemu_agent               = true
  cloud_init               = true
  cloud_init_storage_pool  = var.vm_storage

  boot_iso {
    type             = "ide"
    iso_url          = var.iso_url
    iso_checksum     = "sha512:${var.iso_sha512}"
    iso_storage_pool = var.iso_storage
    unmount          = true
  }

  disks {
    type         = "scsi"
    disk_size    = var.disk_size
    storage_pool = var.vm_storage
    format       = "raw"
  }

  network_adapters {
    model  = "virtio"
    bridge = var.bridge
  }

  http_bind_address = var.http_bind_address
  http_content = {
    "/preseed.cfg" = templatefile("${path.root}/http/preseed.cfg", {
      public_key = trimspace(file("${var.build_key}.pub"))
    })
  }
  boot_wait = "8s"
  boot_command = [
    "<esc><wait>",
    "auto priority=critical interface=auto hostname=bookworm domain=local ",
    "url=http://${var.http_bind_address}:{{ .HTTPPort }}/preseed.cfg ",
    "locale=en_US.UTF-8 keymap=us ---<enter>"
  ]

  ssh_username         = "root"
  ssh_private_key_file = var.build_key
  ssh_timeout          = "45m"
}

build {
  sources = ["source.proxmox-iso.debian"]

  provisioner "shell" {
    script = "${path.root}/scripts/prepare-template.sh"
  }
}
