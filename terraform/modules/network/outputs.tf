output "network_id" {
  description = "Network ID"
  value       = libvirt_network.network.id
}

output "network_name" {
  description = "Network name"
  value       = var.network_name
}
