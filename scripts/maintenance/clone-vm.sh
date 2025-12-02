#!/bin/bash
# Clone an existing VM

SOURCE_VM=$1
TARGET_VM=$2

if [ -z "$SOURCE_VM" ] || [ -z "$TARGET_VM" ]; then
    echo "Usage: $0 <source-vm> <target-vm>"
    echo ""
    echo "Available VMs:"
    virsh list --all --name
    exit 1
fi

echo "Cloning VM: $SOURCE_VM -> $TARGET_VM"
echo ""

# Check if source VM exists
if ! virsh dominfo "$SOURCE_VM" &>/dev/null; then
    echo "❌ Source VM '$SOURCE_VM' not found"
    exit 1
fi

# Check if target already exists
if virsh dominfo "$TARGET_VM" &>/dev/null; then
    echo "❌ Target VM '$TARGET_VM' already exists"
    exit 1
fi

read -p "Continue cloning? [y/N]: " -n 1 -r
echo

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled"
    exit 0
fi

# Clone the VM
virt-clone \
    --original "$SOURCE_VM" \
    --name "$TARGET_VM" \
    --auto-clone

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ VM cloned successfully: $TARGET_VM"
    echo ""
    echo "Start the VM with: virsh start $TARGET_VM"
else
    echo "❌ Failed to clone VM"
    exit 1
fi
