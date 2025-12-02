#!/bin/bash
# Cleanup old/unused resources

set -e

echo "========================================  "
echo "Ghost Cloud - Cleanup"
echo "========================================"
echo ""

# Remove stopped/shut off VMs older than 7 days
echo "🧹 Checking for old stopped VMs..."
STOPPED_VMS=$(virsh list --all --name --state-shutoff)

if [ -n "$STOPPED_VMS" ]; then
    echo "Found stopped VMs:"
    echo "$STOPPED_VMS"
    echo ""
    read -p "Delete these stopped VMs? [y/N]: " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        for vm in $STOPPED_VMS; do
            echo "  Undefining: $vm"
            virsh undefine "$vm" --remove-all-storage || true
        done
        echo "✅ Cleaned up stopped VMs"
    else
        echo "Skipped"
    fi
else
    echo "No stopped VMs found"
fi

# Clean up old backups (older than 30 days)
echo ""
echo "🧹 Checking for old backups..."
BACKUP_DIR="/var/lib/libvirt/backups"

if [ -d "$BACKUP_DIR" ]; then
    OLD_BACKUPS=$(sudo find "$BACKUP_DIR" -name "*.qcow2" -mtime +30 2>/dev/null)
    
    if [ -n "$OLD_BACKUPS" ]; then
        echo "Found old backups (>30 days):"
        echo "$OLD_BACKUPS"
        echo ""
        read -p "Delete old backups? [y/N]: " -n 1 -r
        echo
        
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            sudo find "$BACKUP_DIR" -name "*.qcow2" -mtime +30 -delete
            echo "✅ Cleaned up old backups"
        else
            echo "Skipped"
        fi
    else
        echo "No old backups found"
    fi
fi

echo ""
echo "✅ Cleanup complete"
