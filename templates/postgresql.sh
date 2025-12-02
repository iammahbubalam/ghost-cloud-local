#!/bin/bash
# PostgreSQL database template

set -e

echo "=== Installing PostgreSQL Database ==="

# Update system
sudo apt-get update

# Install PostgreSQL
sudo apt-get install -y postgresql postgresql-contrib

# Configure PostgreSQL for remote access
sudo sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" /etc/postgresql/*/main/postgresql.conf

# Enable and start PostgreSQL
sudo systemctl enable postgresql
sudo systemctl start postgresql

# Create database and user (change password in production!)
sudo -u postgres psql -c "CREATE USER ghost WITH PASSWORD 'ghost123';"
sudo -u postgres psql -c "CREATE DATABASE ghostdb OWNER ghost;"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE ghostdb TO ghost;"

echo "=== PostgreSQL Database Ready ==="
echo "Database: ghostdb"
echo "User: ghost"
echo "Password: ghost123"
echo "⚠️  Change password in production!"
