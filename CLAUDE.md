# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Ghost Cloud is a production-ready private cloud platform for managing VMs on local infrastructure using KVM/Libvirt and Terraform. It provides an AWS EC2-like experience for local development and small-scale production workloads (10-50 VMs).

## Core Commands

### Development Workflow
```bash
# One-time setup (only when setting up new server)
./bootstrap/install.sh
sudo ./bootstrap/fix-permissions.sh
sudo ./bootstrap/fix-apparmor.sh
cd terraform && terraform init

# Create and manage VMs
./ghost create <name> --flavor <flavor> --template <template>
./ghost list
./ghost ssh <name>           # Password: ubuntu (first time)
./ghost inject-key <name>    # Add SSH key for passwordless access
./ghost delete <name>

# Environment management
./ghost env [dev|staging|prod]  # Switch or show environment

# Monitoring
./ghost monitor              # Real-time TUI dashboard
./ghost status               # System status

# Utilities
./ghost flavors              # List available instance types
./ghost templates            # List available templates
```

### Terraform Operations
```bash
cd terraform
terraform init
terraform plan -var-file="../environments/dev/terraform.tfvars" -var-file="../environments/dev/instances.auto.tfvars.json"
terraform apply -var-file="../environments/dev/terraform.tfvars" -var-file="../environments/dev/instances.auto.tfvars.json" -auto-approve
```

### Testing VM Creation
```bash
# Complete workflow test
./ghost create test-vm --flavor nano.small --template blank
sleep 40  # Wait for boot
./ghost ssh test-vm  # Login with password: ubuntu
# Inside VM: verify it works, then exit
./ghost inject-key test-vm
sleep 15
./ghost ssh test-vm  # Now passwordless
./ghost delete test-vm
```

## Architecture

### Component Structure

```
CLI (ghost)
  ↓
Helper Libraries (lib/common.sh, lib/terraform.sh, lib/interactive.sh)
  ↓
Terraform (IaC layer)
  ↓
Libvirt/KVM (Virtualization)
  ↓
Physical Host
```

### Key Files and Their Purpose

- **ghost**: Main CLI entry point - dispatches commands to helper libraries
- **lib/common.sh**: Logging, colors, prompts (shared utilities)
- **lib/terraform.sh**: Terraform wrapper functions (tf_apply, tf_get_vm_ip, etc.)
- **lib/interactive.sh**: Menu-driven UI for interactive mode
- **terraform/main.tf**: Root Terraform config - uses instance module with for_each loop
- **terraform/modules/instance/**: Reusable instance module (cloud-init + domain + disk)
- **flavors.yaml**: AWS EC2-style instance types (parsed with yq or fallback awk)
- **templates/*.sh**: Cloud-init user-data scripts for different software stacks
- **environments/{dev,staging,prod}/**: Environment-specific configs
  - **instances.auto.tfvars.json**: VM definitions (managed by CLI via jq)
  - **terraform.tfvars**: Environment variables (storage pool, etc.)

### VM Lifecycle Flow

1. User runs: `./ghost create web-1 --flavor compute.medium --template nginx`
2. CLI parses flavor from `flavors.yaml` using yq (or awk fallback)
3. CLI updates `environments/$ENV/instances.auto.tfvars.json` using jq
4. CLI calls Terraform with environment-specific tfvars
5. Terraform creates VM using instance module (cloud-init + libvirt_domain)
6. Cloud-init runs template script on first boot
7. VM boots with password auth (ubuntu:ubuntu)
8. User SSHs with password, then runs `inject-key` for passwordless access
9. IP retrieved from Terraform state or virsh domifaddr as fallback

### Instance Configuration System

VMs are defined in JSON and passed to Terraform:

```json
{
  "instances": {
    "web-1": {
      "vcpu": 4,
      "memory": 8192,
      "disk_size": 80,
      "template": "nginx",
      "network": "default"
    }
  }
}
```

The `ghost` CLI manages this JSON file via jq commands. Terraform reads it via for_each.

### Environment Management

Three environments (dev/staging/prod) are isolated via:
- Separate `instances.auto.tfvars.json` files
- Environment switching via `.current_env` file
- All Terraform operations scoped to current environment

## Important Implementation Details

### Terraform State Management

- **State location**: `terraform/terraform.tfstate` (local, per environment)
- **Critical**: State is NOT backed up automatically - manual backups recommended
- **Module structure**: Instance module is reusable and parameterized
- **for_each pattern**: Main config uses `for_each = var.instances` to create multiple VMs

### IP Address Resolution

IP addresses are retrieved in two ways (fallback pattern):
1. Primary: Terraform output via `terraform output -json | jq -r ".instances.value.\"$name\".private_ip"`
2. Fallback: `virsh domifaddr "$name"` if Terraform state doesn't have IP

This is because qemu-agent is disabled in the module (causes timeouts).

### SSH Key Injection

VMs boot with password authentication (ubuntu:ubuntu) for initial access. SSH keys are injected post-boot using:
- `scripts/maintenance/inject-ssh-key.sh`
- Uses `virt-customize` to inject keys into running VM
- Required workflow: password login → inject-key → passwordless access

### Cloud-init Integration

Templates are bash scripts rendered into cloud-init user-data:
```yaml
user_data = templatefile("cloud-init.yaml", {
  instance_name   = var.instance_name
  template_script = file("../templates/${var.template}.sh")
})
```

Cloud-init handles:
- Initial user setup (ubuntu user with sudo)
- Password authentication setup
- Running template provisioning scripts
- Network configuration (DHCP)

## Modifying the Codebase

### Adding a New Instance Flavor

Edit `flavors.yaml`:
```yaml
compute:
  compute.xlarge:
    vcpu: 16
    memory: 32768
    disk: 200
    description: "Extra large compute instance"
```

The CLI will automatically pick it up (no code changes needed).

### Adding a New Template

Create `templates/myapp.sh`:
```bash
#!/bin/bash
# Your provisioning script
apt-get update
apt-get install -y myapp
```

Template will be available immediately via `./ghost templates`.

### Modifying the Instance Module

The instance module (`terraform/modules/instance/`) is the core VM factory. Key resources:
- `libvirt_cloudinit_disk`: Generates cloud-init ISO
- `libvirt_volume`: Root disk (COW from base Ubuntu image)
- `libvirt_domain`: VM definition (CPU, RAM, network, console)

When modifying, note that `wait_for_lease = false` prevents DHCP timeout issues.

### Working with Helper Libraries

The CLI sources three libraries in order:
1. `lib/common.sh` - Always sourced first (defines colors, logging)
2. `lib/terraform.sh` - Sources common.sh if not loaded
3. `lib/interactive.sh` - Interactive menu functions

When adding functions, respect this loading order.

## Common Issues

### Terraform Timeouts
If Terraform hangs waiting for IP: qemu-agent is disabled. IPs are retrieved post-creation via virsh.

### Permission Errors
KVM requires user in `libvirt` and `kvm` groups. Run `bootstrap/fix-permissions.sh`.

### AppArmor Blocking Libvirt
Ubuntu's AppArmor can block libvirt access to custom paths. Run `bootstrap/fix-apparmor.sh`.

### VMs Not Getting IPs
Wait 30-40 seconds after creation. Cloud-init needs time to configure networking.

### Orphaned Resources
If Terraform state is lost, VMs become orphaned. Use `virsh list --all` to find them, then manually destroy.

## Development Patterns

### Command Dispatch Pattern
The `ghost` script uses a case statement for command routing. All complex logic is delegated to helper libraries.

### JSON Manipulation
The CLI uses `jq` for all JSON operations (adding/removing instances). Always use temp files: `jq '...' file > tmp && mv tmp file`.

### Terraform Wrapper Pattern
Never call `terraform` directly in CLI code. Use `lib/terraform.sh` functions (tf_apply, tf_init, tf_get_vm_ip, etc.).

### Error Handling
Use `fail` function from common.sh for all errors. It logs and exits with red error message.

## Monitoring and Observability

### Real-time Dashboard
`./ghost monitor` runs a pure-bash TUI using:
- `virsh domstats` for metrics (CPU, memory, disk I/O)
- ANSI escape codes for UI rendering
- Associative arrays for tracking deltas (CPU %, I/O rates)

The dashboard calculates:
- CPU %: `(delta_cpu_ns / delta_real_ns) * 100`
- Disk I/O rate: `bytes_diff / time_diff` (bytes/sec)
- Memory %: `(current / max) * 100`

### Health Checks
`scripts/monitoring/health-check.sh` provides basic VM health verification.

## Networking

- **Default network**: NAT mode (192.168.122.0/24)
- **DHCP**: Automatic IP assignment by libvirt
- **DNS**: Local resolution via libvirt dnsmasq
- **SSH**: Direct access from host (no port forwarding needed)

All VMs are on the same libvirt default network. No isolation between environments at network level.

## Scaling Considerations

Current design supports:
- **10-50 VMs** comfortably on single host
- **1-5 administrators** (shared state file)
- **Single physical host** (no HA/clustering)

To scale beyond: implement state backup, add load balancing module, centralized monitoring, resource quotas.
