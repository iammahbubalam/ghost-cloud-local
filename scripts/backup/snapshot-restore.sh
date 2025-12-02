#!/bin/bash
# Restore VM from snapshot

VM_NAME=$1
SNAPSHOT_NAME=$2

if [ -z "$VM_NAME" ] || [ -z "$SNAPSHOT_NAME" ]; then
    echo "Usage: $0 <vm-name> <snapshot-name>"
    echo ""
    echo "Available VMs:"
    virsh list --all --name
    exit 1
fi

echo "Available snapshots for $VM_NAME:"
virsh snapshot-list "$VM_NAME"
echo ""

read -p "Restore $VM_NAME to snapshot $SNAPSHOT_NAME? [y/N]: " -n 1 -r
echo

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled"
    exit 0
fi

virsh snapshot-revert "$VM_NAME" "$SNAPSHOT_NAME"

if [ $? -eq 0 ]; then
    echo "✅ VM restored to snapshot: $SNAPSHOT_NAME"
else
    echo "❌ Failed to restore snapshot"
    exit 1
fi
