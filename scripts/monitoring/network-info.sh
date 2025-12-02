#!/bin/bash
# Show network information

echo "========================================  "
echo "Ghost Cloud - Network Information"
echo "========================================"
echo ""

echo "Networks:"
echo "─────────────────────────────────────"
sudo virsh net-list --all

echo ""
echo "Network Details:"
echo "─────────────────────────────────────"

for net in $(sudo virsh net-list --name); do
    if [ -n "$net" ]; then
        echo ""
        echo "Network: $net"
        sudo virsh net-info "$net"
        echo ""
        echo "DHCP Leases:"
        sudo virsh net-dhcp-leases "$net" 2>/dev/null || echo "  No leases"
    fi
done

echo ""
echo "========================================"
