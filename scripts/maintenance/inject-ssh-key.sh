#!/bin/bash
# Inject SSH key directly into VM disk image
# Usage: ./inject-ssh-key.sh <vm-name> [ssh-key-path]

set -e

VM_NAME=$1
SSH_KEY_PATH="${2:-$HOME/.ssh/id_rsa.pub}"

if [ -z "$VM_NAME" ]; then
    echo "Usage: $0 <vm-name> [ssh-key-path]"
    exit 1
fi

DISK_PATH="/var/lib/libvirt/images/${VM_NAME}-root.qcow2"

if [ ! -f "$DISK_PATH" ]; then
    echo "❌ Disk not found: $DISK_PATH"
    exit 1
fi

if [ ! -f "$SSH_KEY_PATH" ]; then
    echo "❌ SSH key not found: $SSH_KEY_PATH"
    exit 1
fi

echo "🔧 Injecting SSH key into VM: $VM_NAME"
echo "   Disk: $DISK_PATH"
echo "   Key: $SSH_KEY_PATH"

# Stop VM if running
if virsh domstate "$VM_NAME" 2>/dev/null | grep -q "running"; then
    echo "   Stopping VM..."
    sudo virsh destroy "$VM_NAME"
    sleep 2
fi

# Inject SSH key using virt-customize
echo "   Injecting SSH key..."
sudo virt-customize -a "$DISK_PATH" \
    --ssh-inject ubuntu:file:"$SSH_KEY_PATH" \
    --selinux-relabel

# Start VM
echo "   Starting VM..."
sudo virsh start "$VM_NAME"

echo "✅ SSH key injected successfully!"
echo "   Wait 10-15 seconds for VM to boot, then:"
echo "   ./ghost ssh $VM_NAME"
