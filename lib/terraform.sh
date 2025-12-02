#!/bin/bash

# Source common functions if not already sourced
if [ -z "$NC" ]; then
    source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
fi

# Apply Terraform configuration
tf_apply() {
    local target="$1"
    local args=""
    
    if [ -n "$target" ]; then
        args="-target=$target"
    fi
    
    log "Running Terraform apply..."
    if ! terraform apply -auto-approve $args; then
        fail "Terraform apply failed"
    fi
}

# Destroy Terraform resources
tf_destroy() {
    local target="$1"
    local args=""
    
    if [ -n "$target" ]; then
        args="-target=$target"
    fi
    
    log "Running Terraform destroy..."
    if ! terraform destroy -auto-approve $args; then
        fail "Terraform destroy failed"
    fi
}

# Get Terraform output
tf_output() {
    local key="$1"
    terraform output -json 2>/dev/null | jq -r ".$key.value // empty"
}

# Get VM IP from Terraform state
tf_get_vm_ip() {
    local name="$1"
    terraform output -json 2>/dev/null | jq -r ".instances.value.\"$name\".private_ip // empty"
}

# Initialize Terraform if needed
tf_init() {
    if [ ! -d ".terraform" ]; then
        log "Initializing Terraform..."
        terraform init >/dev/null
    fi
}
