variable "instance_name" {
  description = "Name of the instance"
  type        = string
}

variable "vcpu" {
  description = "Number of vCPUs"
  type        = number
}

variable "memory" {
  description = "RAM in MB"
  type        = number
}

variable "disk_size" {
  description = "Disk size in GB"
  type        = number
}

variable "template" {
  description = "User-data template to use"
  type        = string
  default     = "blank"
}

variable "base_image_id" {
  description = "Base image volume ID"
  type        = string
}

variable "storage_pool" {
  description = "Libvirt storage pool"
  type        = string
  default     = "default"
}

variable "network_name" {
  description = "Network name"
  type        = string
  default     = "default"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}
