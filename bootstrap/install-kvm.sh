#!/bin/bash
# Install KVM/QEMU/Libvirt

set -e

echo "Installing virtualization packages..."

# Update package list
sudo apt-get update

# Install KVM and related packages
sudo apt-get install -y \
    qemu-kvm \
    libvirt-daemon-system \
    libvirt-clients \
    bridge-utils \
    virtinst \
    virt-manager \
    cpu-checker \
    libguestfs-tools \
    libosinfo-bin \
    cloud-image-utils \
    qemu-utils \
    genisoimage

# Check virtualization support
if kvm-ok &>/dev/null; then
    echo "✅ KVM virtualization supported"
else
    echo "⚠️  Warning: KVM may not be fully supported"
fi

# Add user to libvirt groups
sudo usermod -aG libvirt $USER
sudo usermod -aG kvm $USER
sudo usermod -aG libvirt-qemu $USER

# Generate SSH key if it doesn't exist
if [ ! -f ~/.ssh/id_rsa ]; then
    echo "Generating SSH key pair..."
    ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N "" -C "ghost-cloud@$(hostname)"
    echo "✅ SSH key generated"
else
    echo "✅ SSH key already exists"
fi

echo "✅ KVM/QEMU/Libvirt installed"
