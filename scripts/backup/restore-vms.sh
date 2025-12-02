#!/bin/bash
# Restore VM from backup

BACKUP_DIR="/var/lib/libvirt/backups"

echo "========================================  "
echo "Ghost Cloud - VM Restore"
echo "========================================"
echo ""

# List available backups
echo "Available backups:"
sudo ls -lh "$BACKUP_DIR" 2>/dev/null || {
    echo "No backups found in $BACKUP_DIR"
    exit 1
}

echo ""
read -p "Enter backup filename to restore: " BACKUP_FILE

if [ ! -f "$BACKUP_DIR/$BACKUP_FILE" ]; then
    echo "❌ Backup file not found"
    exit 1
fi

# Extract VM name from backup filename
VM_NAME=$(echo "$BACKUP_FILE" | cut -d'-' -f1)

echo ""
echo "Restoring VM: $VM_NAME"
echo "From: $BACKUP_FILE"
echo ""
read -p "Continue? [y/N]: " -n 1 -r
echo

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled"
    exit 0
fi

# Copy backup to images directory
RESTORE_PATH="/var/lib/libvirt/images/${VM_NAME}-restored.qcow2"
sudo cp "$BACKUP_DIR/$BACKUP_FILE" "$RESTORE_PATH"

echo "✅ VM restored to: $RESTORE_PATH"
echo ""
echo "To use this VM, create a new instance with this disk"
