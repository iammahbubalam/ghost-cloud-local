#!/bin/bash
# Health check script

echo "========================================  "
echo "Ghost Cloud - Health Check"
echo "========================================"
echo ""

# Check libvirtd
echo "🔍 Checking libvirtd..."
if systemctl is-active --quiet libvirtd; then
    echo "   ✅ Libvirtd: Running"
else
    echo "   ❌ Libvirtd: NOT running"
fi

# Check default network
echo ""
echo "🔍 Checking network..."
if sudo virsh net-info default | grep -q "Active.*yes"; then
    echo "   ✅ Default network: Active"
else
    echo "   ❌ Default network: Inactive"
fi

# Check storage pool
echo ""
echo "🔍 Checking storage..."
if sudo virsh pool-info default | grep -q "State.*running"; then
    echo "   ✅ Default pool: Running"
else
    echo "   ❌ Default pool: Not running"
fi

# Check VMs
echo ""
echo "🔍 Checking VMs..."
RUNNING=$(virsh list --name | wc -l)
TOTAL=$(virsh list --all --name | wc -l)
echo "   Running VMs: $RUNNING / $TOTAL"

# Check disk space
echo ""
echo "🔍 Checking disk space..."
USAGE=$(df -h /var/lib/libvirt/images | tail -1 | awk '{print $5}' | sed 's/%//')
echo "   Disk usage: ${USAGE}%"

if [ "$USAGE" -gt 80 ]; then
    echo "   ⚠️  Warning: Disk usage above 80%"
else
    echo "   ✅ Disk space OK"
fi

echo ""
echo "========================================"
echo "Health check complete"
echo "========================================"
