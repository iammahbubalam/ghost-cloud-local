#!/bin/bash
# Python development environment template

set -e

echo "=== Installing Python Development Environment ==="

# Update system
sudo apt-get update

# Install Python and tools
sudo apt-get install -y \
    python3 \
    python3-pip \
    python3-venv \
    python3-dev \
    build-essential \
    libssl-dev \
    libffi-dev

# Upgrade pip
python3 -m pip install --upgrade pip

# Install common Python packages
python3 -m pip install \
    flask \
    django \
    fastapi \
    uvicorn \
    requests \
    pytest

echo "=== Python Environment Ready ==="
python3 --version
pip3 --version
