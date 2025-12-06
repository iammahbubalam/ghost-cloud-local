#!/bin/bash
# Emergency fix for permission denied errors
# Run this if VM creation fails with "Permission denied"

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

echo "========================================="
echo "  🚨 Emergency Permission Fix"
echo "========================================="
echo ""
echo "This will fix the common 'Permission denied' error"
echo "when creating VMs with Ghost Cloud."
echo ""

# Get VM name if provided
VM_NAME="$1"

if [ -n "$VM_NAME" ]; then
    echo "Target VM: $VM_NAME"
    echo ""
fi

# Step 1: Fix all file ownership
echo "Step 1/5: Fixing file ownership..."
sudo chown -R libvirt-qemu:kvm /var/lib/libvirt/images/
echo "✅ Done"
echo ""

# Step 2: Fix permissions
echo "Step 2/5: Running permission fix script..."
sudo "$PROJECT_ROOT/bootstrap/fix-permissions.sh"
echo ""

# Step 3: Fix AppArmor
echo "Step 3/5: Configuring AppArmor..."
sudo "$PROJECT_ROOT/bootstrap/fix-apparmor.sh"
echo ""

# Step 4: Restart libvirt
echo "Step 4/5: Restarting libvirt service..."
sudo systemctl restart libvirtd
sleep 2
echo "✅ Done"
echo ""

# Step 5: Clean up broken VM if specified
if [ -n "$VM_NAME" ]; then
    echo "Step 5/5: Cleaning up broken VM definition..."
    virsh undefine "$VM_NAME" 2>/dev/null || true
    echo "✅ Done"
    echo ""
    echo "========================================="
    echo "  ✅ Fix Complete!"
    echo "========================================="
    echo ""
    echo "Now retry VM creation:"
    echo "  ./ghost create $VM_NAME --flavor <flavor> --template <template>"
else
    echo "Step 5/5: Skipped (no VM name provided)"
    echo ""
    echo "========================================="
    echo "  ✅ Fix Complete!"
    echo "========================================="
    echo ""
    echo "If you have a broken VM, run:"
    echo "  virsh undefine <vm-name>"
    echo ""
    echo "Then retry creation:"
    echo "  ./ghost create <vm-name> --flavor <flavor> --template <template>"
fi
echo ""
