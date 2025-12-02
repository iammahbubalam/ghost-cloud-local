#!/bin/bash

# Source common functions if not already sourced
if [ -z "$NC" ]; then
    source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
fi

# Interactive VM creation wizard
menu_create_vm() {
    echo "========================================"
    echo "   Ghost Cloud - Create New VM"
    echo "========================================"
    echo ""
    
    # 1. VM Name
    read -p "Enter VM Name: " vm_name
    if [ -z "$vm_name" ]; then
        fail "VM Name is required"
    fi
    
    # 2. Flavor Selection
    echo ""
    echo "Select Flavor:"
    echo "1) nano.small (1 vCPU, 1GB RAM)"
    echo "2) compute.medium (2 vCPU, 4GB RAM)"
    echo "3) compute.large (4 vCPU, 8GB RAM)"
    echo "4) memory.medium (2 vCPU, 8GB RAM)"
    echo "5) Custom..."
    
    read -p "Choice [1-5]: " flavor_choice
    
    case $flavor_choice in
        1) flavor="nano.small" ;;
        2) flavor="compute.medium" ;;
        3) flavor="compute.large" ;;
        4) flavor="memory.medium" ;;
        *) 
            read -p "Enter flavor name (e.g. cpu.large): " flavor
            ;;
    esac
    
    if [ -z "$flavor" ]; then
        flavor="nano.small"
    fi
    
    # 3. Template Selection
    echo ""
    echo "Select Template:"
    echo "1) blank (Basic Ubuntu)"
    echo "2) nginx (Web Server)"
    echo "3) docker (Docker Engine)"
    echo "4) nodejs (Node.js v20)"
    echo "5) python (Python Dev)"
    echo "6) Custom..."
    
    read -p "Choice [1-6]: " template_choice
    
    case $template_choice in
        1) template="blank" ;;
        2) template="nginx" ;;
        3) template="docker" ;;
        4) template="nodejs" ;;
        5) template="python" ;;
        *)
            read -p "Enter template name: " template
            ;;
    esac
    
    if [ -z "$template" ]; then
        template="blank"
    fi
    
    # Confirm
    echo ""
    echo "Summary:"
    echo "  Name:     $vm_name"
    echo "  Flavor:   $flavor"
    echo "  Template: $template"
    echo ""
    
    if confirm "Create this VM?" "Y"; then
        create_instance "$vm_name" "--flavor" "$flavor" "--template" "$template"
    else
        echo "Cancelled."
    fi
}
