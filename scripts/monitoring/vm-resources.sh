#!/bin/bash
# Monitor VM resources (CPU, RAM, Disk)

VM_NAME=$1

if [ -z "$VM_NAME" ]; then
    echo "Monitoring all VMs..."
    VMS=$(virsh list --name)
else
    VMS="$VM_NAME"
fi

echo "========================================  "
echo "Ghost Cloud - Resource Monitor"
echo "========================================"
echo ""

for vm in $VMS; do
    if [ -z "$vm" ]; then
        continue
    fi
    
    echo "VM: $vm"
    echo "─────────────────────────────────────"
    
    # CPU usage
    CPU=$(virsh domstats "$vm" --cpu-total 2>/dev/null | grep "cpu.time" | awk '{print $2}')
    echo "  CPU Time: ${CPU:-N/A}"
    
    # Memory
    MEM_CURRENT=$(virsh dominfo "$vm" | grep "Used memory" | awk '{print $3, $4}')
    MEM_MAX=$(virsh dominfo "$vm" | grep "Max memory" | awk '{print $3, $4}')
    echo "  Memory: $MEM_CURRENT / $MEM_MAX"
    
    # Disk usage
    DISKS=$(virsh domblklist "$vm" --details 2>/dev/null | grep disk | awk '{print $4}')
    for disk in $DISKS; do
        if [ -f "$disk" ]; then
            SIZE=$(du -h "$disk" | cut -f1)
            echo "  Disk: $SIZE ($disk)"
        fi
    done
    
    # Network
    IP=$(virsh domifaddr "$vm" 2>/dev/null | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -1)
    echo "  IP: ${IP:-pending}"
    
    echo ""
done

echo "========================================"
