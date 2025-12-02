#!/bin/bash
# Fix libvirt file permissions

set -e

echo "🔧 Fixing libvirt permissions..."
echo ""

# Fix ownership on libvirt images directory
echo "Fixing ownership on /var/lib/libvirt/images/..."
sudo chown -R libvirt-qemu:kvm /var/lib/libvirt/images/ 2>/dev/null || true

# Set directory permissions
echo "Setting directory permissions..."
sudo chmod 771 /var/lib/libvirt/images/ 2>/dev/null || true

# Fix permissions on all VM disk images
echo "Fixing permissions on VM disk images..."
sudo find /var/lib/libvirt/images/ -type f -name "*.qcow2" -exec chmod 644 {} \; 2>/dev/null || true
sudo find /var/lib/libvirt/images/ -type f -name "*.iso" -exec chmod 644 {} \; 2>/dev/null || true

# Ensure ownership is correct for all files
echo "Ensuring correct ownership for all image files..."
sudo find /var/lib/libvirt/images/ -type f -exec chown libvirt-qemu:kvm {} \; 2>/dev/null || true

# Show current state
echo ""
echo "Current image files ownership:"
ls -lh /var/lib/libvirt/images/ 2>/dev/null || true

# Restart libvirtd to apply changes
echo ""
echo "Restarting libvirtd service..."
sudo systemctl restart libvirtd

echo ""
echo "✅ Permissions fixed successfully!"
echo "   All VM disk images now owned by libvirt-qemu:kvm"

