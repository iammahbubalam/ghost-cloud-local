#!/bin/bash
# Disable AppArmor for libvirt

set -e

echo "Configuring AppArmor for libvirt..."

# Disable AppArmor profiles for libvirt
sudo ln -s /etc/apparmor.d/usr.sbin.libvirtd /etc/apparmor.d/disable/ 2>/dev/null || true
sudo apparmor_parser -R /etc/apparmor.d/usr.sbin.libvirtd 2>/dev/null || true

# Restart libvirtd
sudo systemctl restart libvirtd

echo "✅ AppArmor configured for libvirt"
