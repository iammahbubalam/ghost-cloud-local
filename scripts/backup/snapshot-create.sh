#!/bin/bash
# Create VM snapshot

VM_NAME=$1
SNAPSHOT_NAME=${2:-"snapshot-$(date +%Y%m%d-%H%M%S)"}

if [ -z "$VM_NAME" ]; then
    echo "Usage: $0 <vm-name> [snapshot-name]"
    exit 1
fi

echo "Creating snapshot: $SNAPSHOT_NAME for VM: $VM_NAME"

virsh snapshot-create-as "$VM_NAME" "$SNAPSHOT_NAME" \
    --description "Snapshot created on $(date)" \
    --atomic

if [ $? -eq 0 ]; then
    echo "✅ Snapshot created: $SNAPSHOT_NAME"
    echo ""
    echo "List snapshots:"
    virsh snapshot-list "$VM_NAME"
else
    echo "❌ Failed to create snapshot"
    exit 1
fi
