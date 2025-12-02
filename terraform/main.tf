# Ghost Cloud - Main Terraform Configuration

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.7.0"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

# Base Ubuntu image
resource "libvirt_volume" "ubuntu_base" {
  name   = "ubuntu-22.04-base.qcow2"
  pool   = "default"
  source = "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
  format = "qcow2"
}

# Create instances from variable definitions
module "instances" {
  for_each = var.instances
  
  source = "./modules/instance"
  
  instance_name = each.key
  vcpu          = each.value.vcpu
  memory        = each.value.memory
  disk_size     = each.value.disk_size
  template      = each.value.template
  base_image_id = libvirt_volume.ubuntu_base.id
  storage_pool  = var.storage_pool
  network_name  = each.value.network
}
