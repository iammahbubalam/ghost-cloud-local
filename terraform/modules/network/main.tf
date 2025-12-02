# Terraform Network Module

resource "libvirt_network" "network" {
  name      = var.network_name
  mode      = var.network_mode
  domain    = "${var.network_name}.local"
  addresses = [var.network_cidr]

  dhcp {
    enabled = true
  }

  dns {
    enabled = true
  }

  autostart = true
}
