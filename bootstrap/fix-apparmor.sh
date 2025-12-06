#!/bin/bash
# Configure AppArmor for libvirt
# This fixes permission denied errors when QEMU tries to access disk images

set -e

echo "Configuring AppArmor for libvirt..."

# Check if AppArmor is installed
if ! command -v apparmor_parser &> /dev/null; then
    echo "⚠️  AppArmor not installed, skipping..."
    exit 0
fi

# Set libvirt profiles to complain mode (less restrictive)
echo "Setting libvirt AppArmor profiles to complain mode..."
sudo aa-complain /etc/apparmor.d/usr.sbin.libvirtd 2>/dev/null || true
sudo aa-complain /etc/apparmor.d/usr.lib.libvirt.virt-aa-helper 2>/dev/null || true

# Alternative: Disable AppArmor profiles for libvirt completely (more permissive)
# Uncomment these lines if complain mode doesn't work:
# sudo ln -sf /etc/apparmor.d/usr.sbin.libvirtd /etc/apparmor.d/disable/ 2>/dev/null || true
# sudo apparmor_parser -R /etc/apparmor.d/usr.sbin.libvirtd 2>/dev/null || true

# Reload AppArmor profiles
echo "Reloading AppArmor profiles..."
sudo systemctl reload apparmor 2>/dev/null || true

# Restart libvirtd
echo "Restarting libvirtd..."
sudo systemctl restart libvirtd

echo "✅ AppArmor configured for libvirt (complain mode enabled)"
echo "   This allows libvirt to access disk images while still logging potential issues"
