# 👻 Ghost Cloud

A production-ready private cloud platform for managing VMs on your local infrastructure using KVM/Libvirt and Terraform.

## Quick Start

```bash
# 1. Run bootstrap installer
./bootstrap/install.sh

# 2. Log out and log back in (for group permissions)

# 3. Launch VMs
./ghost create web-1 --flavor compute.medium --template nginx
```

## Features

- ✅ **Multi-environment**: dev, staging, prod
- ✅ **Interactive & CLI**: Menu-driven or direct commands
- ✅ **Instance flavors**: nano, compute, memory, cpu series
- ✅ **Templates**: Pre-configured nginx, postgresql, python, nodejs, docker
- ✅ **Automated backups**: Daily and weekly snapshots
- ✅ **Health monitoring**: System health checks
- ✅ **Complete logging**: All actions logged

## CLI Commands

```bash
./ghost                    # Interactive mode
./ghost create <name>      # Create VM
./ghost list               # List VMs
./ghost ssh <name>         # SSH into VM
./ghost status             # System status
./ghost backup             # Backup VMs
```

## Documentation

- [Quick Start](docs/QUICKSTART.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Instance Flavors](docs/FLAVORS.md)
- [Templates](docs/TEMPLATES.md)
- [Runbooks](docs/runbooks/)

## Project Structure

```
ghost-cloud/
├── bootstrap/          # One-time setup scripts
├── cloud              # Main CLI
├── environments/      # dev, staging, prod configs
├── terraform/         # Infrastructure code
├── templates/         # User-data scripts
├── scripts/           # Backup, monitoring, maintenance
└── docs/             # Documentation
```

## Support

See [docs/runbooks/troubleshooting.md](docs/runbooks/troubleshooting.md) for common issues.

## Status Report

### ✅ IMPLEMENTED

**Core Infrastructure**

- **Directory structure**: Production-ready layout (`bootstrap/`, `terraform/`, `lib/`, `docs/`)
- **Terraform modules**: Modular instance and network management
- **Base image management**: Auto-downloaded Ubuntu 22.04 cloud images
- **Storage/Network**: Default libvirt pool + NAT network (192.168.122.0/24)

**CLI & Usability**

- **`ghost` CLI**: Full management (`create`, `ssh`, `start`, `stop`, `delete`, `inject-key`)
- **Interactive Mode**: Wizard-style VM creation
- **Helper Libraries**: Modularized logic (`lib/common.sh`, `lib/terraform.sh`, `lib/interactive.sh`)

**Compute & Configuration**

- **Instance Flavors**: 12 types (Burstable, Compute, Memory, CPU)
- **Templates**: 6 ready-to-use stacks (nginx, docker, nodejs, python, postgres, blank)
- **Cloud-Init**: Automated provisioning with password auth fallback

**Documentation**

- **Guides**: Quickstart, Architecture, Flavors, Templates
- **Runbooks**: Troubleshooting, Backup/Restore, Scaling, Networking

### ❌ NOT IMPLEMENTED (Roadmap)

**Operations & Reliability**

- **Scheduled Backups**: Cron jobs for automatic daily/weekly backups
- **Real-time Monitoring**: Live TUI dashboard for resource usage
- **State Backup**: Automated backup of Terraform state files

**Advanced Networking**

- **Custom Networks**: Isolated private networks (VLANs)
- **Load Balancing**: Simple Nginx-based traffic distribution

**Security & Governance**

- **VM Tagging**: Labels for resource organization (e.g., `env=prod`)
- **Resource Quotas**: Limits on CPU/RAM per environment

---

## Engineering Analysis (L8/L9 Perspective)

_Suggestions for improving reliability and operability at the current scale:_

1.  **Reliability**: Implement **Scheduled Backups**. Currently, backups are manual. A simple cron job running `backup-vms.sh` nightly is a high-leverage win for data safety.
2.  **Observability**: The current `status` command is static. A **TUI Dashboard** (using `watch` or a simple Go binary) monitoring `virsh domstats` would provide immediate visibility into "noisy neighbor" issues.
3.  **Security**: `cloud-init` currently uses plain-text passwords. Switching to **Hashed Passwords** (using `mkpasswd`) in the Terraform template would significantly harden the initial boot process.
4.  **Infrastructure**: Terraform state is local. While fine for a single user, backing up the `terraform.tfstate` file alongside VM backups is critical to prevent "orphaned" resources if the state is lost.


1. 🧪 Automated Integration Tests (The "L9" Choice)
Problem: Right now, you manually test if ghost create works. If you break something, you won't know until you try it. Solution: Create a tests/integration.sh script that:

Creates a test VM.
Waits for boot.
SSHs in and runs a command (e.g., uptime).
Deletes the VM. Why: This gives you confidence to refactor and move fast.
