# Ghost Cloud - Quick Reference Card

## 🚀 Essential Commands

### VM Lifecycle
```bash
# Create new VM
./ghost create <name> --flavor <flavor> --template <template>

# List all VMs
./ghost list

# Start/Stop VM
./ghost start <name>
./ghost stop <name>

# Delete VM
./ghost delete <name>

# SSH into VM (password: ubuntu)
./ghost ssh <name>

# Inject SSH key for passwordless access
./ghost inject-key <name>
```

### Monitoring & Management
```bash
# Real-time dashboard
./ghost monitor

# System health check
./ghost status

# Show available flavors
./ghost flavors

# Show available templates
./ghost templates
```

### Environment Management
```bash
# Show current environment
./ghost env

# Switch environment
./ghost env <dev|staging|prod>
```

---

## 🎛️ Quick Flavor Reference

| Flavor | vCPU | RAM | Disk | Use Case |
|--------|------|-----|------|----------|
| `nano.micro` | 1 | 512MB | 10GB | Minimal |
| `nano.small` | 1 | 1GB | 20GB | Dev/Test |
| `nano.medium` | 2 | 2GB | 30GB | Small Apps |
| `compute.small` | 2 | 4GB | 40GB | General |
| `compute.medium` | 4 | 8GB | 80GB | Web/API |
| `compute.large` | 8 | 16GB | 160GB | Large Apps |
| `memory.medium` | 2 | 8GB | 40GB | DB/Cache |
| `memory.large` | 4 | 16GB | 80GB | Large DB |
| `memory.xlarge` | 8 | 32GB | 160GB | In-Memory |
| `cpu.medium` | 4 | 4GB | 60GB | Compute |
| `cpu.large` | 8 | 8GB | 120GB | ML/Encoding |

---

## 📦 Template Reference

| Template | Includes |
|----------|----------|
| `blank` | Ubuntu Server + basic tools |
| `nginx` | Web Server + Certbot + UFW |
| `docker` | Docker Engine + Compose |
| `nodejs` | Node.js 20 + npm + pm2 |
| `python` | Python 3 + pip + virtualenv |
| `postgresql` | PostgreSQL 14+ |

---

## 🔧 Common Workflows

### Create Web Server
```bash
./ghost create web-1 --flavor compute.medium --template nginx
# Wait 30s for boot
./ghost ssh web-1
# Visit: http://<vm-ip>
```

### Create Development Stack
```bash
./ghost create dev-backend --flavor compute.small --template nodejs
./ghost create dev-database --flavor memory.medium --template postgresql
./ghost create dev-cache --flavor nano.small --template blank
```

### Create CI/CD Runners
```bash
for i in {1..3}; do
  ./ghost create ci-runner-$i --flavor cpu.medium --template docker
done
```

### Backup & Restore
```bash
# Create snapshot
./scripts/backup/snapshot-create.sh <vm-name>

# Restore from snapshot
./scripts/backup/snapshot-restore.sh <vm-name> <snapshot-name>
```

---

## 🐛 Troubleshooting Quick Fixes

### Permission Denied Error (Common!)
```bash
# If you get "Permission denied" on VM creation:
# 1. Fix ownership and permissions
sudo chown -R libvirt-qemu:kvm /var/lib/libvirt/images/
sudo ./bootstrap/fix-permissions.sh
sudo ./bootstrap/fix-apparmor.sh

# 2. Restart libvirt
sudo systemctl restart libvirtd

# 3. Clean up broken VM if exists
virsh undefine <vm-name> 2>/dev/null

# 4. Retry creation
./ghost create <vm-name> --flavor <flavor> --template <template>
```

### VM Won't Start
```bash
sudo systemctl restart libvirtd
virsh list --all
virsh start <name>
```

### Can't SSH
```bash
# Wait for boot
sleep 30

# Check IP
virsh domifaddr <name>

# Test ping
ping <vm-ip>
```

### Permission Denied
```bash
sudo ./bootstrap/fix-permissions.sh
# Log out and log back in
```

### Out of Disk Space
```bash
df -h /var/lib/libvirt/images/
./ghost delete <unused-vm>
virsh vol-list default
```

---

## 📁 Important File Locations

| Path | Purpose |
|------|---------|
| `/var/lib/libvirt/images/` | VM disk images |
| `environments/<env>/instances.auto.tfvars.json` | VM definitions |
| `data/logs/cloud.log` | Operation logs |
| `terraform/terraform.tfstate` | Infrastructure state |
| `templates/*.sh` | VM provisioning scripts |
| `flavors.yaml` | Instance size definitions |

---

## 🔐 Default Credentials

| User | Password | Notes |
|------|----------|-------|
| `ubuntu` | `ubuntu` | Change immediately! |

**After first login:**
```bash
./ghost inject-key <vm-name>
# Now SSH is passwordless!
```

---

## 🌐 Network Configuration

- **Network**: `192.168.122.0/24` (NAT)
- **Gateway**: `192.168.122.1` (host)
- **DHCP Range**: `192.168.122.2-254`
- **DNS**: Handled by libvirt

### Port Forwarding (to expose VM to internet)
```bash
# Forward host:8080 to VM:80
sudo iptables -t nat -A PREROUTING -p tcp --dport 8080 -j DNAT --to <vm-ip>:80
```

---

## 📊 Performance Tips

### Huge Pages (10% boost)
```bash
echo 1024 | sudo tee /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
```

### CPU Pinning
```bash
virsh edit <vm-name>
# Add: <vcpupin vcpu='0' cpuset='0'/>
```

### Storage Optimization
```bash
# Use SSD pool
sudo virsh pool-create-as ssd-pool dir --target /mnt/ssd-vms
```

---

## 📚 Documentation

- [README.md](README.md) - Full documentation
- [QUICKSTART.md](docs/QUICKSTART.md) - Getting started
- [ARCHITECTURE.md](docs/ARCHITECTURE.md) - System design
- [docs/runbooks/troubleshooting.md](docs/runbooks/troubleshooting.md) - Detailed fixes

---

## 🆘 Getting Help

1. Check `./ghost status`
2. Review logs: `cat data/logs/cloud.log`
3. Check VM console: `virsh console <name>`
4. Cloud-init logs: `./ghost ssh <name>` → `sudo cat /var/log/cloud-init-output.log`
5. Open GitHub issue

---

**Ghost Cloud v1.1.0** | [GitHub](https://github.com/opskraken/kronos) | [License: MIT](LICENSE)
