<div align="center">

# 👻 Ghost Cloud

**A lightweight private cloud platform for managing VMs on bare-metal Linux using KVM/Libvirt and Terraform**

[![Version](https://img.shields.io/badge/version-1.1.0-blue.svg)](https://github.com/opskraken/kronos)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Ubuntu%2022.04+-orange.svg)](https://ubuntu.com)
[![Terraform](https://img.shields.io/badge/terraform-%3E%3D1.0-purple.svg)](https://terraform.io)

[Quick Start](#-quick-start) • [Features](#-features) • [Documentation](#-documentation) • [Architecture](#-architecture)

</div>

---

## 📖 Overview

Ghost Cloud transforms any Linux machine into a private cloud platform, providing AWS-like VM management through a simple CLI. Built on battle-tested technologies (KVM, Libvirt, Terraform), it offers:

- **EC2-style instance flavors** (nano, compute, memory, cpu series)
- **Pre-configured templates** (nginx, docker, nodejs, python, postgresql)
- **Multi-environment support** (dev, staging, prod)
- **Real-time monitoring dashboard**
- **Infrastructure as Code** with Terraform

Perfect for homelabs, development environments, CI/CD runners, or small-scale production workloads.

---

## 🚀 Quick Start

### Prerequisites

- Ubuntu 22.04+ (or Debian-based Linux)
- CPU with virtualization support (Intel VT-x / AMD-V)
- Minimum 8GB RAM, 50GB disk space
- Sudo access

### Installation

```bash
# Clone the repository
git clone https://github.com/opskraken/kronos.git
cd kronos

# Run the bootstrap installer
./bootstrap/install.sh

# ⚠️ IMPORTANT: Log out and log back in (required for group permissions)

# Verify installation
./ghost status
```

### Create Your First VM

```bash
# Create a web server VM
./ghost create web-1 --flavor compute.medium --template nginx

# Wait ~30 seconds for boot, then SSH in
./ghost ssh web-1
# Password: ubuntu

# Inject your SSH key for passwordless access
./ghost inject-key web-1
```

---

## ✨ Features

| Feature | Description |
|---------|-------------|
| **🖥️ VM Management** | Create, start, stop, delete VMs with single commands |
| **📊 Real-time Dashboard** | TUI monitoring with CPU, memory, disk I/O metrics |
| **🎛️ Instance Flavors** | 12 pre-defined sizes (512MB → 32GB RAM) |
| **📦 Templates** | Pre-configured nginx, docker, nodejs, python, postgresql |
| **🌍 Multi-Environment** | Isolated dev/staging/prod configurations |
| **🔐 SSH Key Injection** | Passwordless access via `virt-customize` |
| **💾 Backup & Restore** | Snapshot and restore VMs |
| **🔧 Infrastructure as Code** | Fully managed by Terraform |

---

## 📋 CLI Reference

```bash
# VM Lifecycle
./ghost create <name>              # Create VM (interactive mode)
./ghost create <name> --flavor <f> --template <t>  # Create with options
./ghost list                       # List all VMs
./ghost start <name>               # Start a stopped VM
./ghost stop <name>                # Stop a running VM
./ghost delete <name>              # Permanently delete VM

# Access & Management
./ghost ssh <name>                 # SSH into VM (password: ubuntu)
./ghost inject-key <name>          # Inject SSH key for passwordless access
./ghost monitor                    # Real-time resource dashboard

# Configuration
./ghost env                        # Show current environment
./ghost env <name>                 # Switch environment (dev/staging/prod)
./ghost flavors                    # List available instance sizes
./ghost templates                  # List available templates
./ghost status                     # System health check

# Help
./ghost help                       # Show all commands
./ghost version                    # Show version
```

---

## 🎛️ Instance Flavors

| Series | Flavor | vCPU | RAM | Disk | Use Case |
|--------|--------|------|-----|------|----------|
| **Burstable** | `nano.micro` | 1 | 512MB | 10GB | Minimal workloads |
| | `nano.small` | 1 | 1GB | 20GB | Development, testing |
| | `nano.medium` | 2 | 2GB | 30GB | Small production apps |
| **Compute** | `compute.small` | 2 | 4GB | 40GB | General purpose |
| | `compute.medium` | 4 | 8GB | 80GB | Web servers, APIs |
| | `compute.large` | 8 | 16GB | 160GB | Large applications |
| **Memory** | `memory.medium` | 2 | 8GB | 40GB | Databases, caching |
| | `memory.large` | 4 | 16GB | 80GB | Redis, Memcached |
| | `memory.xlarge` | 8 | 32GB | 160GB | In-memory databases |
| **CPU** | `cpu.medium` | 4 | 4GB | 60GB | Compute workloads |
| | `cpu.large` | 8 | 8GB | 120GB | Video encoding, ML |

---

## 📦 Templates

| Template | Description | Includes |
|----------|-------------|----------|
| `blank` | Basic Ubuntu | curl, wget, git, vim, htop |
| `nginx` | Web Server | Nginx, Certbot, UFW configured |
| `docker` | Container Runtime | Docker CE, Docker Compose, BuildX |
| `nodejs` | Node.js Dev | Node.js 20.x, npm, pm2, yarn, TypeScript |
| `python` | Python Dev | Python 3, pip, venv, Flask, Django, FastAPI |
| `postgresql` | Database | PostgreSQL 14+, pre-configured user/db |

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      User Interface                         │
│                    ./ghost CLI (Bash)                       │
├─────────────────────────────────────────────────────────────┤
│                    Library Layer                            │
│     lib/common.sh │ lib/terraform.sh │ lib/interactive.sh   │
├─────────────────────────────────────────────────────────────┤
│                 Infrastructure Layer                        │
│                 Terraform + Libvirt Provider                │
├─────────────────────────────────────────────────────────────┤
│                  Virtualization Layer                       │
│              Libvirtd → QEMU/KVM → Linux Kernel             │
├─────────────────────────────────────────────────────────────┤
│                     Hardware Layer                          │
│        CPU (VT-x/AMD-V) │ RAM │ Storage │ Network           │
└─────────────────────────────────────────────────────────────┘
```

### Project Structure

```
ghost-cloud/
├── ghost                  # Main CLI entry point (v1.1.0)
├── flavors.yaml           # Instance size definitions
├── bootstrap/             # One-time installation scripts
│   ├── install.sh         # Main installer
│   ├── install-kvm.sh     # KVM/QEMU/Libvirt packages
│   ├── configure-libvirt.sh # Network & storage setup
│   ├── fix-permissions.sh # User group permissions
│   └── fix-apparmor.sh    # Security profile fixes
├── terraform/             # Infrastructure as Code
│   ├── main.tf            # Root configuration
│   ├── variables.tf       # Input definitions
│   ├── outputs.tf         # Output values
│   └── modules/
│       ├── instance/      # VM creation module
│       │   ├── main.tf
│       │   └── cloud-init.yaml
│       └── network/       # Network module
├── environments/          # Per-environment configs
│   ├── dev/
│   ├── staging/
│   └── prod/
├── templates/             # VM bootstrap scripts
│   ├── blank.sh
│   ├── nginx.sh
│   ├── docker.sh
│   ├── nodejs.sh
│   ├── python.sh
│   └── postgresql.sh
├── scripts/               # Operational scripts
│   ├── backup/            # Backup & restore
│   ├── monitoring/        # Dashboard & health checks
│   └── maintenance/       # Cleanup, resize, clone
├── lib/                   # Shared bash libraries
│   ├── common.sh          # Colors, logging, utilities
│   ├── terraform.sh       # Terraform helpers
│   └── interactive.sh     # Interactive menu wizard
└── docs/                  # Documentation
    └── runbooks/          # Operational guides
```

---

## 📚 Documentation

| Document | Description |
|----------|-------------|
| [Quick Start](docs/QUICKSTART.md) | Getting started guide |
| [Architecture](docs/ARCHITECTURE.md) | System design details |
| [Flavors Guide](docs/FLAVORS.md) | Instance sizing guide |
| [Templates Guide](docs/TEMPLATES.md) | Template customization |
| [Troubleshooting](docs/runbooks/troubleshooting.md) | Common issues & fixes |
| [Backup & Restore](docs/runbooks/backup-restore.md) | Data protection |
| [Networking](docs/runbooks/networking.md) | Network configuration |
| [Scaling](docs/runbooks/scaling.md) | Capacity planning |

---

## 🔧 How It Works

1. **`ghost create`** → Updates `environments/<env>/instances.auto.tfvars.json`
2. **Terraform** → Reads config, calls libvirt provider
3. **Libvirt Provider** → Creates volume, cloud-init ISO, and domain
4. **QEMU/KVM** → Boots VM with cloud-init
5. **Cloud-Init** → Sets hostname, user, password, runs template script
6. **`ghost ssh`** → Connects via virsh IP lookup

### Default Credentials

| User | Password | Notes |
|------|----------|-------|
| `ubuntu` | `ubuntu` | Change on first login or use `ghost inject-key` |

### Network Configuration

- **Default Network**: `192.168.122.0/24` (NAT via `virbr0`)
- **Gateway**: `192.168.122.1` (host)
- **DHCP**: Automatic IP assignment to VMs

---

## 🛠️ Dependencies

Installed automatically by `bootstrap/install.sh`:

| Package | Purpose |
|---------|---------|
| `qemu-kvm` | Hardware-accelerated virtualization |
| `libvirt-daemon-system` | VM management daemon |
| `libvirt-clients` | `virsh` CLI tools |
| `virtinst` | `virt-install` VM creation |
| `bridge-utils` | Virtual network bridges |
| `libguestfs-tools` | `virt-customize` for SSH key injection |
| `terraform` | Infrastructure as Code |
| `jq` | JSON processing |
| `yq` | YAML processing (optional) |

---

## 📊 Status

### ✅ Implemented

- Full VM lifecycle management (create, start, stop, delete)
- 12 instance flavors across 4 series
- 6 pre-configured templates
- Multi-environment support (dev/staging/prod)
- Real-time TUI monitoring dashboard
- SSH key injection via `virt-customize`
- Cloud-init based provisioning
- Terraform state management
- Comprehensive documentation

### 🚧 Roadmap

- [ ] Scheduled automatic backups (cron)
- [ ] Terraform state backup automation
- [ ] Custom isolated networks (VLANs)
- [ ] Simple load balancing
- [ ] VM tagging and labels
- [ ] Resource quotas per environment
- [ ] Web-based dashboard

---

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## 🙏 Acknowledgments

- [Terraform Libvirt Provider](https://github.com/dmacvicar/terraform-provider-libvirt) by dmacvicar
- [Ubuntu Cloud Images](https://cloud-images.ubuntu.com/)
- [KVM/QEMU](https://www.qemu.org/) and [Libvirt](https://libvirt.org/) communities

---

<div align="center">

**[⬆ Back to Top](#-ghost-cloud)**

Made with ❤️ for the homelab community

</div>

