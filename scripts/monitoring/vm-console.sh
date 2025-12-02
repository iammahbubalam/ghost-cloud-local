#!/bin/bash
# View VM console logs

VM_NAME=$1

if [ -z "$VM_NAME" ]; then
    echo "Usage: $0 <vm-name>"
    echo ""
    echo "Available VMs:"
    virsh list --all --name
    exit 1
fi

echo "========================================  "
echo "Console log for: $VM_NAME"
echo "========================================"
echo ""

# Show last 50 lines of console log
virsh console "$VM_NAME" --force 2>/dev/null &
CONSOLE_PID=$!

sleep 1

echo "Connected to console (Ctrl+] to exit)"
echo ""

wait $CONSOLE_PID
