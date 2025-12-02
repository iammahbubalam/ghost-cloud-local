output "base_image" {
  description = "Base image information"
  value = {
    id   = libvirt_volume.ubuntu_base.id
    name = libvirt_volume.ubuntu_base.name
  }
}

output "instances" {
  description = "All instance information"
  value = {
    for k, instance in module.instances : k => {
      instance_id   = instance.instance_id
      instance_name = instance.instance_name
      private_ip    = instance.private_ip
      vcpu          = instance.vcpu
      memory        = instance.memory
      disk_size     = instance.disk_size
      template      = instance.template
      ssh_command   = "ssh ubuntu@${instance.private_ip}"
    }
  }
}
