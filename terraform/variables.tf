variable "storage_pool" {
  description = "Libvirt storage pool name"
  type        = string
  default     = "default"
}

variable "instances" {
  description = "Map of instances to create"
  type = map(object({
    vcpu      = number
    memory    = number
    disk_size = number
    template  = string
    network   = string
  }))
  default = {}
}
