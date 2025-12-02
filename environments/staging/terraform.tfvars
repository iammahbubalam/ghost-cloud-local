# Staging Environment Configuration

# Medium instances for staging
instances = {
  staging-web-1 = {
    vcpu      = 2
    memory    = 4096
    disk_size = 40
    template  = "nginx"
    network   = "default"
  }
  
  staging-app-1 = {
    vcpu      = 2
    memory    = 4096
    disk_size = 40
    template  = "nodejs"
    network   = "default"
  }
  
  staging-db-1 = {
    vcpu      = 2
    memory    = 8192
    disk_size = 60
    template  = "postgresql"
    network   = "default"
  }
}
