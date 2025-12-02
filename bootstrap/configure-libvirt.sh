#!/bin/bash
# Configure Libvirt networks and storage

set -e

echo "Configuring Libvirt..."

# Ensure libvirtd is enabled and started
echo "Starting libvirtd service..."
sudo systemctl enable libvirtd
sudo systemctl restart libvirtd  # Restart to ensure fresh start

# Wait for libvirtd to be fully ready
sleep 3

# Verify libvirtd is running
if ! systemctl is-active --quiet libvirtd; then
    echo "❌ Failed to start libvirtd"
    sudo systemctl status libvirtd
    exit 1
fi

echo "✅ Libvirtd is running"

# Check if default network exists
if ! sudo virsh net-list --all | grep -q "default"; then
    echo "Creating default network..."
    sudo virsh net-define /usr/share/libvirt/networks/default.xml
fi

# Start and autostart default network
sudo virsh net-start default 2>/dev/null || true
sudo virsh net-autostart default

# Check if default storage pool exists
if ! sudo virsh pool-list --all | grep -q "default"; then
    echo "Creating default storage pool..."
    sudo virsh pool-define-as default dir - - - - "/var/lib/libvirt/images"
    sudo virsh pool-build default
fi

# Start and autostart default storage pool
sudo virsh pool-start default 2>/dev/null || true
sudo virsh pool-autostart default

# Final verification
echo ""
echo "Verification:"
echo "  Libvirtd: $(systemctl is-active libvirtd)"
echo "  Default network: $(sudo virsh net-info default | grep Active | awk '{print $2}')"
echo "  Default pool: $(sudo virsh pool-info default | grep State | awk '{print $2}')"

echo ""
echo "✅ Libvirt configured successfully"
