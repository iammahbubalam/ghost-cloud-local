#!/bin/bash
# Node.js development environment template

set -e

echo "=== Installing Node.js Development Environment ==="

# Update system
sudo apt-get update

# Install Node.js 20.x
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs

# Install common global packages
sudo npm install -g \
    pm2 \
    yarn \
    typescript \
    ts-node \
    nodemon

echo "=== Node.js Environment Ready ==="
node --version
npm --version
