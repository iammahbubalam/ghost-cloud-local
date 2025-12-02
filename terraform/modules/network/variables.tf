variable "network_name" {
  description = "Network name"
  type        = string
}

variable "network_mode" {
  description = "Network mode (nat, route, bridge)"
  type        = string
  default     = "nat"
}

variable "network_cidr" {
  description = "Network CIDR"
  type        = string
}
