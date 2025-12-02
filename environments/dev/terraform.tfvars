# Development Environment Configuration

# Small instances for development
instances = {
  dev-web-1 = {
    vcpu      = 1
    memory    = 1024
    disk_size = 20
    template  = "nginx"
    network   = "default"
  }
  
  dev-app-1 = {
    vcpu      = 1
    memory    = 1024
    disk_size = 20
    template  = "python"
    network   = "default"
  }
}
