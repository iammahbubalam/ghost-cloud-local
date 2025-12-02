output "instance_id" {
  description = "Instance domain ID"
  value       = libvirt_domain.instance.id
}

output "instance_name" {
  description = "Instance name"
  value       = var.instance_name
}

output "private_ip" {
  description = "Private IP address"
  value       = length(libvirt_domain.instance.network_interface[0].addresses) > 0 ? libvirt_domain.instance.network_interface[0].addresses[0] : ""
}

output "vcpu" {
  description = "Number of vCPUs"
  value       = var.vcpu
}

output "memory" {
  description = "RAM in MB"
  value       = var.memory
}

output "disk_size" {
  description = "Disk size in GB"
  value       = var.disk_size
}

output "template" {
  description = "Template used"
  value       = var.template
}
