# Terraform Instance Module

terraform {
  required_version = ">= 1.0"
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.7.0"
    }
  }
}

# Cloud-init disk for instance configuration
# Note: SSH keys are injected via virt-customize (see null_resource below)
resource "libvirt_cloudinit_disk" "init" {
  name = "${var.instance_name}-cloudinit.iso"
  pool = var.storage_pool

  user_data = templatefile("${path.module}/cloud-init.yaml", {
    instance_name   = var.instance_name
    template_script = file("${path.root}/../templates/${var.template}.sh")
  })

  network_config = <<-EOF
    version: 2
    ethernets:
      ens3:
        dhcp4: true
        dhcp-identifier: mac
  EOF
}

# Root disk for instance
resource "libvirt_volume" "root" {
  name           = "${var.instance_name}-root.qcow2"
  base_volume_id = var.base_image_id
  pool           = var.storage_pool
  size           = var.disk_size * 1024 * 1024 * 1024 # Convert GB to bytes
  format         = "qcow2"
}

# VM domain
resource "libvirt_domain" "instance" {
  name   = var.instance_name
  memory = var.memory
  vcpu   = var.vcpu

  # autostart = true

  cloudinit = libvirt_cloudinit_disk.init.id

  network_interface {
    network_name   = var.network_name
    wait_for_lease = false # Don't wait for DHCP - get IP later
    hostname       = var.instance_name
  }

  disk {
    volume_id = libvirt_volume.root.id
  }

  console {
    type        = "pty"
    target_type = "serial"
    target_port = "0"
  }

  console {
    type        = "pty"
    target_type = "virtio"
    target_port = "1"
  }

  graphics {
    type        = "spice"
    listen_type = "address"
    autoport    = true
  }

  cpu {
    mode = "host-passthrough"
  }

  # Disabled qemu_agent - causes terraform timeouts
  # We get IPs from virsh instead
  # qemu_agent = true
}
