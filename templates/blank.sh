#!/bin/bash
# Blank template - Just Ubuntu with basic tools

set -e

echo "=== Blank Instance Setup ==="
echo "Installing basic utilities only..."

# Update system
sudo apt-get update

# Install basic tools
sudo apt-get install -y \
    curl \
    wget \
    git \
    vim \
    htop \
    net-tools

echo "=== Blank Instance Ready ==="
