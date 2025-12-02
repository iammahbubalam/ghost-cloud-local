# Quick Start Guide

## 🚀 Getting Started

### 1. Install Ghost Cloud

```bash
cd ghost-cloud
./bootstrap/install.sh
```

This will install:
- KVM/QEMU/Libvirt
- Terraform
- Configure networks and storage
- Generate SSH keys

### 2. Log Out and Log Back In

**Important!** You must log out and log back in for group permissions to take effect.

### 3. Verify Installation

```bash
./ghost status
```

### 4. Create Your First VM

```bash
# Create a web server
./ghost create web-1 --flavor compute.medium --template nginx

# List instances
./ghost list

# SSH into instance
./ghost ssh web-1
```

## 📋 Common Tasks

### Create VMs

```bash
# Web server
./ghost create web-1 --flavor compute.small --template nginx

# Database
./ghost create db-1 --flavor memory.medium --template postgresql

# Python development
./ghost create dev-1 --flavor nano.small --template python
```

### Manage VMs

```bash
# List all VMs
./ghost list

# SSH into VM
./ghost ssh web-1

# Stop VM
./ghost stop web-1

# Start VM
./ghost start web-1

# Delete VM
./ghost delete web-1
```

### Switch Environments

```bash
# Show current environment
./ghost env

# Switch to staging
./ghost env staging

# Switch to production
./ghost env prod
```

## 📚 Next Steps

- Read [ARCHITECTURE.md](ARCHITECTURE.md) for design details
- See [FLAVORS.md](FLAVORS.md) for instance types
- Check [TEMPLATES.md](TEMPLATES.md) for available templates
- Review [runbooks/](runbooks/) for operational guides

## ❓ Troubleshooting

See [runbooks/troubleshooting.md](runbooks/troubleshooting.md) for common issues.
