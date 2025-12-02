#!/bin/bash
# Ghost Cloud - Main Bootstrap Installer

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "========================================="
echo "  👻 Ghost Cloud Installation"
echo "========================================="
echo ""

# Check if running as root
if [ "$EUID" -eq 0 ]; then
    echo "❌ Please run as normal user, not as root"
    exit 1
fi

# Check OS
if [ ! -f /etc/os-release ]; then
    echo "❌ Unsupported operating system"
    exit 1
fi

source /etc/os-release
if [ "$ID" != "ubuntu" ]; then
    echo "⚠️  Warning: This installer is designed for Ubuntu"
    echo "   Your OS: $ID $VERSION_ID"
    read -p "Continue anyway? [y/N]: " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Step 1: Install KVM/QEMU/Libvirt
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 1/5: Installing KVM/QEMU/Libvirt..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
$SCRIPT_DIR/install-kvm.sh

# Step 2: Configure Libvirt
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 2/5: Configuring Libvirt..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
$SCRIPT_DIR/configure-libvirt.sh

# Step 3: Fix Permissions
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 3/5: Fixing Permissions..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
$SCRIPT_DIR/fix-permissions.sh

# Step 4: Fix AppArmor
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 4/5: Configuring AppArmor..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
$SCRIPT_DIR/fix-apparmor.sh

# Step 5: Install Terraform
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 5/5: Installing Terraform..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if ! command -v terraform &> /dev/null; then
    wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
    sudo apt update
    sudo apt install -y terraform
    echo "✅ Terraform installed"
else
    echo "✅ Terraform already installed"
fi

echo ""
echo "========================================="
echo "  ✅ Installation Complete!"
echo "========================================="
echo ""
echo "⚠️  IMPORTANT - Next Steps:"
echo "  1. Log out and log back in (required for group permissions)"
echo "  2. Run: cd $(dirname $SCRIPT_DIR)"
echo "  3. Run: ./cloud status"
echo ""
echo "After logging back in, you can create VMs:"
echo "  ./cloud create web-1 --flavor compute.medium --template nginx"
echo ""
