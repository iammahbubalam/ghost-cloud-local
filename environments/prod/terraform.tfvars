# Production Environment Configuration

# Full-size instances for production
instances = {
  prod-web-1 = {
    vcpu      = 4
    memory    = 8192
    disk_size = 80
    template  = "nginx"
    network   = "default"
  }
  
  prod-web-2 = {
    vcpu      = 4
    memory    = 8192
    disk_size = 80
    template  = "nginx"
    network   = "default"
  }
  
  prod-app-1 = {
    vcpu      = 4
    memory    = 8192
    disk_size = 80
    template  = "nodejs"
    network   = "default"
  }
  
  prod-db-1 = {
    vcpu      = 4
    memory    = 16384
    disk_size = 200
    template  = "postgresql"
    network   = "default"
  }
}
