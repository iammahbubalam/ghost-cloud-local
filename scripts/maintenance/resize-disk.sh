#!/bin/bash
# Resize VM disk

VM_NAME=$1
NEW_SIZE=$2  # e.g., 100G

if [ -z "$VM_NAME" ] || [ -z "$NEW_SIZE" ]; then
    echo "Usage: $0 <vm-name> <new-size>"
    echo "Example: $0 web-1 100G"
    exit 1
fi

# Get disk path
DISK=$(virsh domblklist "$VM_NAME" --details | grep disk | awk '{print $4}' | head -1)

if [ -z "$DISK" ]; then
    echo "❌ Could not find disk for VM: $VM_NAME"
    exit 1
fi

echo "VM: $VM_NAME"
echo "Disk: $DISK"
echo "Current size: $(sudo qemu-img info "$DISK" | grep 'virtual size')"
echo "New size: $NEW_SIZE"
echo ""

read -p "Resize disk? [y/N]: " -n 1 -r
echo

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled"
    exit 0
fi

# Resize the disk
sudo qemu-img resize "$DISK" "$NEW_SIZE"

if [ $? -eq 0 ]; then
    echo "✅ Disk resized to $NEW_SIZE"
    echo ""
    echo "⚠️  Note: You may need to resize the filesystem inside the VM"
    echo "   Inside VM, run: sudo resize2fs /dev/vda1"
else
    echo "❌ Failed to resize disk"
    exit 1
fi
