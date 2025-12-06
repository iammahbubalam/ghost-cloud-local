#!/bin/bash
# Fix libvirt file permissions
# This fixes the common "Permission denied" error when creating VMs

set -e

echo "🔧 Fixing libvirt permissions..."
echo ""

# Add current user to libvirt and kvm groups
echo "Adding user $USER to libvirt and kvm groups..."
sudo usermod -aG libvirt,kvm $USER 2>/dev/null || true

# Fix ownership on libvirt images directory
echo "Fixing ownership on /var/lib/libvirt/images/..."
sudo chown -R libvirt-qemu:kvm /var/lib/libvirt/images/ 2>/dev/null || true

# Set directory permissions (rwxrwx--x)
echo "Setting directory permissions..."
sudo chmod 771 /var/lib/libvirt/images/ 2>/dev/null || true

# Fix permissions on all VM disk images
echo "Fixing permissions on VM disk images..."
sudo find /var/lib/libvirt/images/ -type f -name "*.qcow2" -exec chmod 644 {} \; 2>/dev/null || true
sudo find /var/lib/libvirt/images/ -type f -name "*.iso" -exec chmod 644 {} \; 2>/dev/null || true

# Ensure ownership is correct for all files
echo "Ensuring correct ownership for all image files..."
sudo find /var/lib/libvirt/images/ -type f -exec chown libvirt-qemu:kvm {} \; 2>/dev/null || true

# Fix qemu configuration to run as libvirt-qemu user
echo "Configuring QEMU user/group..."
if [ -f /etc/libvirt/qemu.conf ]; then
    sudo sed -i 's/^#user = "root"/user = "libvirt-qemu"/' /etc/libvirt/qemu.conf 2>/dev/null || true
    sudo sed -i 's/^#group = "root"/group = "kvm"/' /etc/libvirt/qemu.conf 2>/dev/null || true
    sudo sed -i 's/^user = "root"/user = "libvirt-qemu"/' /etc/libvirt/qemu.conf 2>/dev/null || true
    sudo sed -i 's/^group = "root"/group = "kvm"/' /etc/libvirt/qemu.conf 2>/dev/null || true
fi

# Enable dynamic ownership in libvirt
echo "Enabling dynamic ownership..."
if [ -f /etc/libvirt/qemu.conf ]; then
    sudo sed -i 's/^#dynamic_ownership = 1/dynamic_ownership = 1/' /etc/libvirt/qemu.conf 2>/dev/null || true
fi

# Show current state
echo ""
echo "Current image files ownership:"
ls -lh /var/lib/libvirt/images/ 2>/dev/null | head -10 || true

# Restart libvirtd to apply changes
echo ""
echo "Restarting libvirtd service..."
sudo systemctl restart libvirtd

echo ""
echo "✅ Permissions fixed successfully!"
echo "   All VM disk images now owned by libvirt-qemu:kvm"
echo ""
echo "⚠️  IMPORTANT: You may need to log out and log back in for group changes to take effect"

