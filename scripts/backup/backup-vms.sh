#!/bin/bash
# Backup VMs script

set -e

BACKUP_DIR="/var/lib/libvirt/backups"
DATE=$(date +%Y%m%d-%H%M%S)

echo "========================================  "
echo "Ghost Cloud - VM Backup"
echo "========================================"

# Create backup directory
sudo mkdir -p "$BACKUP_DIR"

# Get list of running VMs
VMS=$(virsh list --name)

if [ -z "$VMS" ]; then
    echo "No running VMs to backup"
    exit 0
fi

echo "Backing up VMs..."
for vm in $VMS; do
    echo "  Backing up: $vm"
    
    # Get disk path
    DISK=$(virsh domblklist "$vm" --details | grep disk | awk '{print $4}' | head -1)
    
    if [ -n "$DISK" ]; then
        BACKUP_FILE="$BACKUP_DIR/${vm}-${DATE}.qcow2"
        sudo cp "$DISK" "$BACKUP_FILE"
        echo "    ✅ Backed up to: $BACKUP_FILE"
    fi
done

echo ""
echo "✅ Backup complete"
echo "Location: $BACKUP_DIR"
