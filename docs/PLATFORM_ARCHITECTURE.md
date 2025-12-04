# Ghost Cloud Platform - Complete Architecture & Design

> **Your Personal Distributed Cloud Platform**  
> Multi-node VM management with intelligent resource allocation over private Headscale network

---

## 📋 Table of Contents

1. [Vision & Goals](#vision--goals)
2. [System Architecture](#system-architecture)
3. [**Onboarding New PCs to Your Cloud**](#onboarding-new-pcs-to-your-cloud) ⭐
4. [Core Components](#core-components)
5. [Communication Flow](#communication-flow)
6. [Networking Architecture](#networking-architecture)
7. [VM Lifecycle Workflows](#vm-lifecycle-workflows)
8. [Resource Scheduling](#resource-scheduling)
9. [Data Management](#data-management)
10. [Technology Stack](#technology-stack)
11. [Implementation Roadmap](#implementation-roadmap)
12. [Security Architecture](#security-architecture)
13. [Monitoring & Operations](#monitoring--operations)

---

## 🖥️ Onboarding New PCs to Your Cloud

> **Use Case**: You want to use idle CPU/RAM from other people's PCs (friends, family, office computers) to run your VMs.

### Overview

When someone wants to contribute their PC to your cloud, you need to:

1. **Connect their PC** to your Headscale VPN
2. **Install Ghost Agent** on their PC
3. **Configure resource limits** (how much CPU/RAM they want to share)
4. **Agent auto-registers** with your API and starts accepting VMs

---

### Step-by-Step Onboarding Process

#### **Step 1: Connect PC to Headscale Network**

**On the user's PC (Linux/Mac/Windows):**

```bash
# Install Tailscale client
curl -fsSL https://tailscale.com/install.sh | sh

# Connect to YOUR Headscale server
sudo tailscale up --login-server=https://your-headscale-server.com:8080
```

**On your Control PC (Headscale server):**

```bash
# List pending nodes
headscale nodes list

# You'll see something like:
# ID | Name          | User | IP           | Status
# 5  | johns-laptop  | -    | -            | pending

# Approve the node
headscale nodes register --user ghost-cloud --key <node-key>

# Verify it's connected
headscale nodes list
# ID | Name          | User        | IP          | Status
# 5  | johns-laptop  | ghost-cloud | 100.64.0.15 | online

# Test connectivity
ping 100.64.0.15
```

✅ **PC is now on your private network!**

---

#### **Step 2: Install Prerequisites on User's PC**

**Install KVM/Libvirt (for running VMs):**

```bash
# Ubuntu/Debian
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients bridge-utils

# Start libvirt
sudo systemctl enable --now libvirtd

# Add user to libvirt group (so agent can manage VMs)
sudo usermod -aG libvirt $USER
sudo usermod -aG kvm $USER

# Log out and log back in for group changes
```

**Verify KVM works:**

```bash
# Check if KVM is available
kvm-ok
# Expected: "KVM acceleration can be used"

# List VMs (should be empty)
virsh list --all
```

---

#### **Step 3: Install Ghost Agent**

**Option A: Download Pre-built Binary (Recommended)**

```bash
# Download agent binary from your release server
wget https://your-server.com/ghost-agent-linux-amd64 -O ghost-agent
chmod +x ghost-agent
sudo mv ghost-agent /usr/local/bin/

# Verify
ghost-agent --version
```

**Option B: Build from Source**

```bash
# Clone your repository
git clone https://github.com/yourusername/ghost-cloud.git
cd ghost-cloud/cmd/ghost-agent

# Build
go build -o ghost-agent

# Install
sudo mv ghost-agent /usr/local/bin/
```

---

#### **Step 4: Configure Agent**

**Create config file:**

```bash
sudo mkdir -p /etc/ghost
sudo nano /etc/ghost/agent.yaml
```

**Configuration (`/etc/ghost/agent.yaml`):**

```yaml
agent:
  # Unique name for this PC
  name: "johns-laptop"

  # Your API service URL (over Headscale)
  api_url: "https://100.64.0.1:8080"

  # How often to send heartbeat
  heartbeat_interval: 30s

libvirt:
  # Libvirt connection URI
  uri: "qemu:///system"

  # Storage pool for VM disks
  storage_pool: "default"

  # Network for VMs
  network: "default"

resources:
  # Reserve resources for user's own use
  # Agent will only offer remaining resources to your cloud

  reserved_cpu: 2 # Keep 2 cores for user
  reserved_ram_gb: 4 # Keep 4GB RAM for user
  reserved_disk_gb: 50 # Keep 50GB disk for user

  # Example: If PC has 8 CPU, 16GB RAM, 500GB disk
  # Agent will offer: 6 CPU, 12GB RAM, 450GB disk

security:
  # TLS certificate for secure communication
  tls_cert: "/etc/ghost/certs/agent.crt"
  tls_key: "/etc/ghost/certs/agent.key"
  tls_ca: "/etc/ghost/certs/ca.crt"

logging:
  level: "info"
  output: "/var/log/ghost/agent.log"
```

**Key Configuration Points:**

- **`reserved_cpu/ram/disk`**: How much to keep for the PC owner
- **`api_url`**: Your control PC's Headscale IP
- **`name`**: Unique identifier for this PC

---

#### **Step 5: Generate TLS Certificates (Security)**

**On your Control PC, generate certificates for the new agent:**

```bash
# Create certificate for johns-laptop
./scripts/generate-agent-cert.sh johns-laptop

# This creates:
# - certs/johns-laptop.crt
# - certs/johns-laptop.key

# Copy to user's PC
scp certs/johns-laptop.crt ubuntu@100.64.0.15:/tmp/
scp certs/johns-laptop.key ubuntu@100.64.0.15:/tmp/
scp certs/ca.crt ubuntu@100.64.0.15:/tmp/
```

**On user's PC:**

```bash
# Move certificates to proper location
sudo mkdir -p /etc/ghost/certs
sudo mv /tmp/johns-laptop.crt /etc/ghost/certs/agent.crt
sudo mv /tmp/johns-laptop.key /etc/ghost/certs/agent.key
sudo mv /tmp/ca.crt /etc/ghost/certs/ca.crt

# Set permissions
sudo chmod 600 /etc/ghost/certs/agent.key
sudo chmod 644 /etc/ghost/certs/agent.crt
sudo chmod 644 /etc/ghost/certs/ca.crt
```

---

#### **Step 6: Start Ghost Agent**

**Create systemd service (runs agent automatically):**

```bash
sudo nano /etc/systemd/system/ghost-agent.service
```

**Service file:**

```ini
[Unit]
Description=Ghost Cloud Agent
After=network.target libvirtd.service
Requires=libvirtd.service

[Service]
Type=simple
User=root
ExecStart=/usr/local/bin/ghost-agent --config /etc/ghost/agent.yaml
Restart=always
RestartSec=10

# Logging
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
```

**Enable and start:**

```bash
# Reload systemd
sudo systemctl daemon-reload

# Enable (start on boot)
sudo systemctl enable ghost-agent

# Start now
sudo systemctl start ghost-agent

# Check status
sudo systemctl status ghost-agent

# View logs
sudo journalctl -u ghost-agent -f
```

---

#### **Step 7: Verify Agent Registration**

**On user's PC, check agent logs:**

```bash
sudo journalctl -u ghost-agent -n 50

# You should see:
# [INFO] Connected to Libvirt
# [INFO] Registering with API at https://100.64.0.1:8080
# [INFO] Registration successful, host_id: abc-123-def
# [INFO] Starting heartbeat loop
# [INFO] Heartbeat sent: 6 CPU, 12GB RAM available
```

**On your Control PC, verify in database:**

```bash
# Check if PC appears in your cloud
ghost list-hosts

# Output:
# NAME           IP            CPU    RAM     DISK    STATUS
# gaming-pc      100.64.0.10   16/16  64/64   1000    online
# johns-laptop   100.64.0.15   6/8    12/16   450     online ← NEW!
```

**Or query API directly:**

```bash
curl https://100.64.0.1:8080/api/v1/hosts \
  -H "Authorization: Bearer $TOKEN"

# Response includes johns-laptop:
{
  "hosts": [
    {
      "id": "abc-123-def",
      "name": "johns-laptop",
      "headscale_ip": "100.64.0.15",
      "total_cpu": 8,
      "available_cpu": 6,
      "total_ram_gb": 16,
      "available_ram_gb": 12,
      "status": "online",
      "last_heartbeat": "2025-12-03T23:40:00Z"
    }
  ]
}
```

✅ **PC is now part of your cloud and ready to run VMs!**

---

### What Happens Next?

**Automatic VM Placement:**

```bash
# You create a VM
$ ghost create web-1 --flavor small

# Scheduler checks all PCs:
# - gaming-pc: 16 CPU free
# - johns-laptop: 6 CPU free ← Has resources!

# VM might get placed on johns-laptop
✅ VM 'web-1' created on johns-laptop
   IP: 192.168.122.5
```

**Agent automatically:**

1. Receives command from API
2. Creates VM using Libvirt
3. Reports back when done
4. Updates available resources (6 CPU → 4 CPU)

---

### User Experience (PC Owner's Perspective)

**What the PC owner sees:**

```bash
# Check what VMs are running on their PC
virsh list

# Output:
# Id   Name    State
# 1    web-1   running
# 2    db-1    running

# Check resource usage
htop
# They'll see VMs using CPU/RAM, but within limits (reserved resources protected)
```

**They can:**

- See VMs running: `virsh list`
- Check logs: `sudo journalctl -u ghost-agent -f`
- Stop agent temporarily: `sudo systemctl stop ghost-agent`
- Adjust resource limits: Edit `/etc/ghost/agent.yaml` and restart

**They cannot:**

- Delete VMs directly (agent will recreate them)
- Access VM data (VMs are isolated)
- See other PCs in your cloud

---

### Resource Protection

**How reserved resources work:**

```
PC has: 8 CPU, 16GB RAM, 500GB disk

Config:
  reserved_cpu: 2
  reserved_ram_gb: 4
  reserved_disk_gb: 50

Agent reports to API:
  available_cpu: 6      (8 - 2)
  available_ram_gb: 12  (16 - 4)
  available_disk_gb: 450 (500 - 50)

Scheduler will NEVER allocate more than:
  6 CPU, 12GB RAM, 450GB disk on this PC

User always has 2 CPU + 4GB RAM for their own use!
```

---

### Security Considerations

**What PC owners should know:**

1. **VMs are isolated**: They can't access owner's files
2. **Network is private**: Only your Headscale network, not public internet
3. **TLS encrypted**: All communication with API is encrypted
4. **Resource limits**: Agent enforces reserved resources
5. **Can stop anytime**: `sudo systemctl stop ghost-agent`

**What you should do:**

1. **Only onboard trusted PCs**: Friends, family, your own machines
2. **Use TLS certificates**: Prevent unauthorized agents
3. **Monitor resource usage**: Check if PCs are overloaded
4. **Set reasonable limits**: Don't take all their resources

---

### Automation: One-Command Onboarding

**Create a setup script for easy onboarding:**

```bash
#!/bin/bash
# onboard-pc.sh - Run this on new PC to join cloud

set -e

echo "🚀 Ghost Cloud - PC Onboarding"
echo "================================"

# 1. Install Tailscale
echo "📦 Installing Tailscale..."
curl -fsSL https://tailscale.com/install.sh | sh

# 2. Connect to Headscale
echo "🔗 Connecting to Headscale..."
read -p "Enter Headscale server URL: " HEADSCALE_URL
sudo tailscale up --login-server=$HEADSCALE_URL

echo "⏳ Waiting for approval..."
echo "   Ask admin to run: headscale nodes register --user ghost-cloud --key <key>"
read -p "Press Enter when approved..."

# 3. Install KVM
echo "📦 Installing KVM/Libvirt..."
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients bridge-utils
sudo systemctl enable --now libvirtd
sudo usermod -aG libvirt $USER
sudo usermod -aG kvm $USER

# 4. Download agent
echo "📥 Downloading Ghost Agent..."
wget https://your-server.com/ghost-agent-linux-amd64 -O ghost-agent
chmod +x ghost-agent
sudo mv ghost-agent /usr/local/bin/

# 5. Configure
echo "⚙️  Configuring agent..."
read -p "Enter PC name: " PC_NAME
read -p "Enter API URL (e.g., https://100.64.0.1:8080): " API_URL
read -p "Reserved CPU cores: " RESERVED_CPU
read -p "Reserved RAM (GB): " RESERVED_RAM

sudo mkdir -p /etc/ghost
cat <<EOF | sudo tee /etc/ghost/agent.yaml
agent:
  name: "$PC_NAME"
  api_url: "$API_URL"
  heartbeat_interval: 30s

libvirt:
  uri: "qemu:///system"
  storage_pool: "default"
  network: "default"

resources:
  reserved_cpu: $RESERVED_CPU
  reserved_ram_gb: $RESERVED_RAM
  reserved_disk_gb: 50

logging:
  level: "info"
  output: "/var/log/ghost/agent.log"
EOF

# 6. Get certificates
echo "🔐 Downloading certificates..."
read -p "Enter admin's IP for certificate transfer: " ADMIN_IP
scp $ADMIN_IP:/tmp/certs/$PC_NAME.* /tmp/
scp $ADMIN_IP:/tmp/certs/ca.crt /tmp/

sudo mkdir -p /etc/ghost/certs
sudo mv /tmp/$PC_NAME.crt /etc/ghost/certs/agent.crt
sudo mv /tmp/$PC_NAME.key /etc/ghost/certs/agent.key
sudo mv /tmp/ca.crt /etc/ghost/certs/ca.crt
sudo chmod 600 /etc/ghost/certs/agent.key

# 7. Install systemd service
echo "🔧 Installing systemd service..."
cat <<EOF | sudo tee /etc/systemd/system/ghost-agent.service
[Unit]
Description=Ghost Cloud Agent
After=network.target libvirtd.service
Requires=libvirtd.service

[Service]
Type=simple
User=root
ExecStart=/usr/local/bin/ghost-agent --config /etc/ghost/agent.yaml
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable ghost-agent
sudo systemctl start ghost-agent

echo "✅ Onboarding complete!"
echo ""
echo "Check status: sudo systemctl status ghost-agent"
echo "View logs: sudo journalctl -u ghost-agent -f"
echo ""
echo "⚠️  IMPORTANT: Log out and log back in for group permissions!"
```

**Usage:**

```bash
# On new PC:
curl https://your-server.com/onboard-pc.sh | bash
```

---

### Monitoring Onboarded PCs

**Check all PCs in your cloud:**

```bash
$ ghost list-hosts

NAME           IP            CPU      RAM       DISK     STATUS    LAST_SEEN
gaming-pc      100.64.0.10   16/16    64/64     1000     online    10s ago
johns-laptop   100.64.0.15   6/8      12/16     450      online    15s ago
office-pc      100.64.0.20   4/4      8/8       200      online    20s ago
old-server     100.64.0.25   8/8      32/32     800      offline   5m ago ← OFFLINE!
```

**Check VMs on specific PC:**

```bash
$ ghost list --host johns-laptop

NAME     STATUS    IP              CPU   RAM
web-1    running   192.168.122.5   2     4GB
db-1     running   192.168.122.6   2     4GB
```

---

### Removing a PC from Your Cloud

**If someone wants to leave:**

```bash
# On their PC:
sudo systemctl stop ghost-agent
sudo systemctl disable ghost-agent

# Disconnect from Headscale
sudo tailscale down

# On your Control PC:
# Mark host as offline (API will detect no heartbeat)
# Or manually remove:
ghost remove-host johns-laptop
```

**API automatically:**

- Detects no heartbeat after 2 minutes
- Marks host as offline
- Marks all VMs on that host as "unreachable"
- Scheduler stops placing new VMs there

---

### Summary: Onboarding Checklist

- [ ] Connect PC to Headscale VPN
- [ ] Approve PC on Headscale server
- [ ] Install KVM/Libvirt on PC
- [ ] Install Ghost Agent binary
- [ ] Configure agent (name, API URL, resource limits)
- [ ] Generate and install TLS certificates
- [ ] Create systemd service
- [ ] Start agent
- [ ] Verify registration in API
- [ ] Test by creating a VM

**Time required**: ~15-30 minutes per PC (can be automated to ~5 minutes)

---

### 📦 Creating an All-in-One Installer Bundle

> **Goal**: Package everything (Tailscale, KVM, Ghost Agent) into a single installer for easy deployment.

Instead of manually installing each component, you can create a **single installer script** that users run with one command:

```bash
curl -fsSL https://your-server.com/install.sh | sudo bash
```

This bundles:

- ✅ Tailscale client
- ✅ KVM/Libvirt packages
- ✅ Ghost Agent binary
- ✅ Configuration templates
- ✅ Systemd service files
- ✅ Auto-configuration script

---

#### Option 1: Self-Extracting Shell Script (Recommended)

**Advantages:**

- Single file, works on any Linux distro
- No package manager dependencies
- Can embed binaries directly in the script
- Easy to distribute (just a URL)

**How it works:**

1. Script installs system dependencies (KVM, Tailscale)
2. Extracts embedded Ghost Agent binary
3. Configures everything interactively
4. Starts services automatically

---

#### Building the Installer

**Step 1: Create Installer Template**

Create `scripts/installer-template.sh`:

```bash
#!/bin/bash
# Ghost Cloud Agent - All-in-One Installer
# This script installs everything needed to join the Ghost Cloud

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "🚀 Ghost Cloud Agent - All-in-One Installer"
echo "============================================"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
   echo -e "${RED}Error: Please run as root${NC}"
   echo "Usage: sudo bash install.sh"
   exit 1
fi

# Detect OS
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
    OS_VERSION=$VERSION_ID
else
    echo -e "${RED}Cannot detect OS${NC}"
    exit 1
fi

echo -e "${GREEN}Detected OS: $OS $OS_VERSION${NC}"
echo ""

# 1. Install KVM/Libvirt
echo "📦 Step 1/5: Installing KVM/Libvirt..."
if [ "$OS" = "ubuntu" ] || [ "$OS" = "debian" ]; then
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
        qemu-kvm \
        libvirt-daemon-system \
        libvirt-clients \
        bridge-utils \
        cpu-checker
elif [ "$OS" = "fedora" ] || [ "$OS" = "rhel" ] || [ "$OS" = "centos" ]; then
    dnf install -y -q \
        qemu-kvm \
        libvirt \
        virt-install \
        bridge-utils
else
    echo -e "${YELLOW}Warning: Unsupported OS, attempting Ubuntu commands...${NC}"
    apt-get update -qq
    apt-get install -y -qq qemu-kvm libvirt-daemon-system libvirt-clients bridge-utils
fi

# Enable and start libvirt
systemctl enable --now libvirtd
echo -e "${GREEN}✓ KVM/Libvirt installed${NC}"

# Verify KVM
if kvm-ok &>/dev/null; then
    echo -e "${GREEN}✓ KVM acceleration available${NC}"
else
    echo -e "${YELLOW}⚠ KVM acceleration not available (VMs will be slower)${NC}"
fi
echo ""

# 2. Install Tailscale
echo "📦 Step 2/5: Installing Tailscale..."
if ! command -v tailscale &> /dev/null; then
    curl -fsSL https://tailscale.com/install.sh | sh
    echo -e "${GREEN}✓ Tailscale installed${NC}"
else
    echo -e "${GREEN}✓ Tailscale already installed${NC}"
fi
echo ""

# 3. Extract and install Ghost Agent binary
echo "📦 Step 3/5: Installing Ghost Agent..."

# Find where the embedded archive starts
ARCHIVE_LINE=$(awk '/^__ARCHIVE_BELOW__/ {print NR + 1; exit 0; }' "$0")

# Extract embedded binary
tail -n+$ARCHIVE_LINE "$0" | base64 -d | tar -xz -C /tmp

# Install binary
install -m 755 /tmp/ghost-agent /usr/local/bin/ghost-agent
rm -f /tmp/ghost-agent

# Verify installation
if ghost-agent --version &>/dev/null; then
    echo -e "${GREEN}✓ Ghost Agent installed${NC}"
else
    echo -e "${RED}✗ Ghost Agent installation failed${NC}"
    exit 1
fi
echo ""

# 4. Configure Ghost Agent
echo "⚙️  Step 4/5: Configuration"
echo ""

# Interactive prompts
read -p "Enter PC name (e.g., johns-laptop): " PC_NAME
read -p "Enter Headscale server URL (e.g., https://headscale.example.com:8080): " HEADSCALE_URL
read -p "Enter API URL (e.g., https://100.64.0.1:8080): " API_URL
read -p "Reserved CPU cores for this PC owner: " RESERVED_CPU
read -p "Reserved RAM (GB) for this PC owner: " RESERVED_RAM

# Create config directory
mkdir -p /etc/ghost
mkdir -p /var/log/ghost

# Generate config file
cat > /etc/ghost/agent.yaml <<EOF
agent:
  name: "$PC_NAME"
  api_url: "$API_URL"
  heartbeat_interval: 30s

libvirt:
  uri: "qemu:///system"
  storage_pool: "default"
  network: "default"

resources:
  reserved_cpu: $RESERVED_CPU
  reserved_ram_gb: $RESERVED_RAM
  reserved_disk_gb: 50

logging:
  level: "info"
  output: "/var/log/ghost/agent.log"
EOF

echo -e "${GREEN}✓ Configuration created${NC}"
echo ""

# 5. Create systemd service
echo "🔧 Step 5/5: Setting up systemd service..."

cat > /etc/systemd/system/ghost-agent.service <<EOF
[Unit]
Description=Ghost Cloud Agent
After=network.target libvirtd.service
Requires=libvirtd.service

[Service]
Type=simple
User=root
ExecStart=/usr/local/bin/ghost-agent --config /etc/ghost/agent.yaml
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd
systemctl daemon-reload
systemctl enable ghost-agent

echo -e "${GREEN}✓ Systemd service created${NC}"
echo ""

# Add current user to libvirt group
if [ -n "$SUDO_USER" ]; then
    usermod -aG libvirt "$SUDO_USER"
    usermod -aG kvm "$SUDO_USER"
    echo -e "${GREEN}✓ Added $SUDO_USER to libvirt and kvm groups${NC}"
fi

echo ""
echo "============================================"
echo -e "${GREEN}✅ Installation Complete!${NC}"
echo "============================================"
echo ""
echo "Next steps:"
echo ""
echo "1. Connect to Headscale VPN:"
echo "   sudo tailscale up --login-server=$HEADSCALE_URL"
echo ""
echo "2. On control PC, approve this node:"
echo "   headscale nodes list"
echo "   headscale nodes register --user ghost-cloud --key <key>"
echo ""
echo "3. Start Ghost Agent:"
echo "   sudo systemctl start ghost-agent"
echo ""
echo "4. Check status:"
echo "   sudo systemctl status ghost-agent"
echo "   sudo journalctl -u ghost-agent -f"
echo ""
echo "5. IMPORTANT: Log out and log back in for group permissions!"
echo ""

exit 0

__ARCHIVE_BELOW__
# Base64-encoded tar.gz of ghost-agent binary appended below
```

---

**Step 2: Create Build Script**

Create `scripts/build-installer.sh`:

```bash
#!/bin/bash
# Build the all-in-one installer with embedded binary

set -e

echo "🔨 Building Ghost Cloud Agent Installer"
echo "========================================"

# 1. Build Ghost Agent binary
echo "📦 Building Ghost Agent..."
cd "$(dirname "$0")/../cmd/ghost-agent"
GOOS=linux GOARCH=amd64 go build -o ghost-agent -ldflags="-s -w"
echo "✓ Binary built: $(du -h ghost-agent | cut -f1)"

# 2. Create tar archive
echo "📦 Creating archive..."
tar -czf /tmp/ghost-agent.tar.gz ghost-agent
rm ghost-agent

# 3. Encode to base64
echo "📦 Encoding to base64..."
base64 /tmp/ghost-agent.tar.gz > /tmp/ghost-agent.tar.gz.b64

# 4. Combine template + binary
echo "📦 Creating installer..."
cd "$(dirname "$0")"
cat installer-template.sh > ghost-agent-installer.sh
cat /tmp/ghost-agent.tar.gz.b64 >> ghost-agent-installer.sh

# 5. Make executable
chmod +x ghost-agent-installer.sh

# Cleanup
rm /tmp/ghost-agent.tar.gz /tmp/ghost-agent.tar.gz.b64

# Stats
INSTALLER_SIZE=$(du -h ghost-agent-installer.sh | cut -f1)
echo ""
echo "✅ Installer created: ghost-agent-installer.sh"
echo "   Size: $INSTALLER_SIZE"
echo ""
echo "Usage:"
echo "  sudo bash ghost-agent-installer.sh"
echo ""
echo "Or host it and use:"
echo "  curl -fsSL https://your-server.com/install.sh | sudo bash"
```

---

**Step 3: Build the Installer**

```bash
# Make build script executable
chmod +x scripts/build-installer.sh

# Build installer
./scripts/build-installer.sh

# Output: scripts/ghost-agent-installer.sh (single file, ~10-15MB)
```

---

#### Distributing the Installer

**Option A: Direct Download**

```bash
# Host on your server
scp scripts/ghost-agent-installer.sh user@your-server.com:/var/www/html/install.sh

# Users run:
curl -fsSL https://your-server.com/install.sh | sudo bash
```

**Option B: GitHub Releases**

```bash
# Upload to GitHub releases
gh release create v1.0.0 scripts/ghost-agent-installer.sh

# Users run:
curl -fsSL https://github.com/you/ghost-cloud/releases/latest/download/ghost-agent-installer.sh | sudo bash
```

**Option C: Local Distribution**

```bash
# Copy to USB drive
cp scripts/ghost-agent-installer.sh /media/usb/

# On target PC:
sudo bash /media/usb/ghost-agent-installer.sh
```

---

#### User Experience

**What the user does:**

```bash
# Single command installation
curl -fsSL https://your-server.com/install.sh | sudo bash

# Interactive prompts:
# Enter PC name: johns-laptop
# Enter Headscale URL: https://headscale.example.com:8080
# Enter API URL: https://100.64.0.1:8080
# Reserved CPU: 2
# Reserved RAM: 4

# Output:
# 🚀 Ghost Cloud Agent - All-in-One Installer
# ============================================
#
# ✓ KVM/Libvirt installed
# ✓ Tailscale installed
# ✓ Ghost Agent installed
# ✓ Configuration created
# ✓ Systemd service created
#
# ✅ Installation Complete!
#
# Next steps:
# 1. Connect to Headscale...
# 2. Approve on control PC...
# 3. Start agent...
```

**Total time: ~5 minutes** (vs. 30 minutes manual installation)

---

#### Option 2: Debian Package (.deb)

For Ubuntu/Debian-specific deployment:

**Package Structure:**

```
ghost-agent_1.0.0_amd64/
├── DEBIAN/
│   ├── control              # Package metadata
│   ├── postinst             # Post-install script
│   ├── prerm                # Pre-removal script
│   └── postrm               # Post-removal script
├── usr/
│   └── local/
│       └── bin/
│           └── ghost-agent  # Binary
├── etc/
│   └── ghost/
│       └── agent.yaml.template
└── lib/
    └── systemd/
        └── system/
            └── ghost-agent.service
```

**Build Script:**

```bash
#!/bin/bash
# build-deb.sh - Create Debian package

VERSION="1.0.0"
ARCH="amd64"
PKG_NAME="ghost-agent_${VERSION}_${ARCH}"

# Create directory structure
mkdir -p $PKG_NAME/DEBIAN
mkdir -p $PKG_NAME/usr/local/bin
mkdir -p $PKG_NAME/etc/ghost
mkdir -p $PKG_NAME/lib/systemd/system

# Build binary
cd cmd/ghost-agent
go build -o ../../$PKG_NAME/usr/local/bin/ghost-agent

# Create control file
cat > $PKG_NAME/DEBIAN/control <<EOF
Package: ghost-agent
Version: $VERSION
Architecture: $ARCH
Maintainer: Your Name <you@example.com>
Depends: qemu-kvm, libvirt-daemon-system, libvirt-clients
Description: Ghost Cloud Agent
 Agent for Ghost Cloud distributed VM platform
EOF

# Create postinst script
cat > $PKG_NAME/DEBIAN/postinst <<'EOF'
#!/bin/bash
systemctl daemon-reload
systemctl enable ghost-agent
echo "Ghost Agent installed. Configure /etc/ghost/agent.yaml and start with: systemctl start ghost-agent"
EOF
chmod 755 $PKG_NAME/DEBIAN/postinst

# Build package
dpkg-deb --build $PKG_NAME

echo "✅ Created: ${PKG_NAME}.deb"
```

**Installation:**

```bash
# Install package
sudo dpkg -i ghost-agent_1.0.0_amd64.deb

# Install dependencies
sudo apt-get install -f
```

---

#### Option 3: Docker Container (Alternative)

Run Ghost Agent in a container:

**Dockerfile:**

```dockerfile
FROM ubuntu:22.04

# Install dependencies
RUN apt-get update && apt-get install -y \
    qemu-kvm \
    libvirt-daemon-system \
    libvirt-clients \
    curl

# Install Tailscale
RUN curl -fsSL https://tailscale.com/install.sh | sh

# Copy Ghost Agent
COPY ghost-agent /usr/local/bin/
RUN chmod +x /usr/local/bin/ghost-agent

# Copy config
COPY agent.yaml /etc/ghost/

# Start services
CMD ["/usr/local/bin/ghost-agent", "--config", "/etc/ghost/agent.yaml"]
```

**Usage:**

```bash
docker run -d \
  --name ghost-agent \
  --privileged \
  --network host \
  -v /var/run/libvirt:/var/run/libvirt \
  ghost-cloud/agent:latest
```

---

#### Comparison of Methods

| Method                     | Size   | Compatibility      | Ease of Use | Best For                   |
| -------------------------- | ------ | ------------------ | ----------- | -------------------------- |
| **Self-extracting script** | ~15MB  | All Linux          | ⭐⭐⭐⭐⭐  | General deployment         |
| **Debian package**         | ~10MB  | Ubuntu/Debian only | ⭐⭐⭐⭐    | Debian-based systems       |
| **Docker container**       | ~500MB | Requires Docker    | ⭐⭐⭐      | Containerized environments |

**Recommendation:** Use **self-extracting script** for maximum compatibility and ease of use.

---

#### Testing the Installer

**Test on fresh VM:**

```bash
# 1. Spin up test VM
multipass launch --name test-vm

# 2. Copy installer
multipass transfer ghost-agent-installer.sh test-vm:

# 3. Run installer
multipass exec test-vm -- sudo bash ghost-agent-installer.sh

# 4. Verify
multipass exec test-vm -- systemctl status ghost-agent
```

---

#### Updating the Installer

**When you release a new version:**

```bash
# 1. Update version in code
# 2. Rebuild installer
./scripts/build-installer.sh

# 3. Upload to server
scp scripts/ghost-agent-installer.sh user@server:/var/www/html/install.sh

# 4. Users get latest version automatically
curl -fsSL https://your-server.com/install.sh | sudo bash
```

---

### Summary: Bundled Installer

✅ **Single-command installation**
✅ **Includes all dependencies** (Tailscale, KVM, Agent)
✅ **Interactive configuration**
✅ **Automatic service setup**
✅ **Works on any Linux distro**

**User experience:**

```bash
# Before: 30 minutes, 20+ commands
# After: 5 minutes, 1 command
curl -fsSL https://your-server.com/install.sh | sudo bash
```

**Build once, deploy everywhere!** 🚀

---

## ☸️ Kubernetes/K3s Integration

> **Use Case**: Running K8s/K3s on top of Ghost Cloud for community project hosting and application deployment.

### Overview

You can use **Kubernetes (K8s)** or **K3s** (lightweight K8s) on top of your Ghost Cloud platform to deploy and manage containerized applications. This is perfect for:

- **Community project hosting**: Multiple users deploying different projects
- **Multi-tenant applications**: Isolated environments per project
- **Microservices**: Container orchestration
- **CI/CD pipelines**: Automated deployments

**Important:** K8s/K3s runs **inside VMs** created by Ghost Cloud. Ghost Cloud manages the VMs, K8s manages the applications inside those VMs.

---

### Architecture Options

There are two ways to integrate K8s with Ghost Cloud:

1. **Option A**: K8s as a tenant (simpler, recommended for most use cases)
2. **Option B**: K8s orchestrates VM creation (advanced, for dynamic scaling)

---

## Option A: K8s as a Tenant (Recommended)

> **Summary**: You create VMs using Ghost Cloud, then install K3s on those VMs. K3s is just another workload running on your infrastructure.

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    Ghost Cloud Platform                         │
│                                                                 │
│  Ghost API manages all VMs across distributed PCs              │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐ │
│  │  K3s Cluster Subnet (100.64.1.0/24)                       │ │
│  │                                                           │ │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │ │
│  │  │   VM-k3s-1   │  │   VM-k3s-2   │  │   VM-k3s-3   │   │ │
│  │  │ 100.64.1.10  │  │ 100.64.1.11  │  │ 100.64.1.12  │   │ │
│  │  │              │  │              │  │              │   │ │
│  │  │ K3s Master   │  │ K3s Worker   │  │ K3s Worker   │   │ │
│  │  │              │  │              │  │              │   │ │
│  │  │ ┌──────────┐ │  │ ┌──────────┐ │  │ ┌──────────┐ │   │ │
│  │  │ │Project A │ │  │ │Project B │ │  │ │Project C │ │   │ │
│  │  │ │(Pod)     │ │  │ │(Pod)     │ │  │ │(Pod)     │ │   │ │
│  │  │ └──────────┘ │  │ └──────────┘ │  │ └──────────┘ │   │ │
│  │  └──────────────┘  └──────────────┘  └──────────────┘   │ │
│  └───────────────────────────────────────────────────────────┘ │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐ │
│  │  Database Subnet (100.64.2.0/24)                          │ │
│  │                                                           │ │
│  │  ┌──────────────┐  ┌──────────────┐                     │ │
│  │  │   VM-db-1    │  │   VM-db-2    │                     │ │
│  │  │ 100.64.2.10  │  │ 100.64.2.11  │                     │ │
│  │  │              │  │              │                     │ │
│  │  │ PostgreSQL   │  │ MySQL        │                     │ │
│  │  └──────────────┘  └──────────────┘                     │ │
│  └───────────────────────────────────────────────────────────┘ │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐ │
│  │  Standalone VMs (100.64.3.0/24)                           │ │
│  │                                                           │ │
│  │  ┌──────────────┐  ┌──────────────┐                     │ │
│  │  │   VM-app-1   │  │   VM-app-2   │                     │ │
│  │  │ 100.64.3.10  │  │ 100.64.3.11  │                     │ │
│  │  │              │  │              │                     │ │
│  │  │ Legacy App   │  │ Monolith     │                     │ │
│  │  └──────────────┘  └──────────────┘                     │ │
│  └───────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

### How It Works

**Step 1: Create VMs for K3s**

```bash
# Create 3 VMs for K3s cluster
ghost create k3s-master --flavor large --template ubuntu
ghost create k3s-worker-1 --flavor medium --template ubuntu
ghost create k3s-worker-2 --flavor medium --template ubuntu

# VMs are created across your distributed PCs
# Ghost API assigns IPs from 100.64.1.0/24 subnet
```

**Step 2: Install K3s**

```bash
# SSH to master VM
ghost ssh k3s-master

# Install K3s master
curl -sfL https://get.k3s.io | sh -s - server \
  --cluster-init \
  --tls-san=100.64.1.10

# Get join token
sudo cat /var/lib/rancher/k3s/server/node-token

# On worker nodes
ghost ssh k3s-worker-1
curl -sfL https://get.k3s.io | K3S_URL=https://100.64.1.10:6443 \
  K3S_TOKEN=<token> sh -

ghost ssh k3s-worker-2
curl -sfL https://get.k3s.io | K3S_URL=https://100.64.1.10:6443 \
  K3S_TOKEN=<token> sh -
```

**Step 3: Deploy Applications**

```bash
# From your laptop (connected to Headscale)
export KUBECONFIG=/path/to/k3s.yaml

# Deploy a community project
kubectl apply -f project-a.yaml

# K3s schedules pods across worker VMs
kubectl get pods -o wide
```

### Database Schema (Extended)

Add subnet and project tracking to your existing schema:

```sql
-- Subnets table
CREATE TABLE subnets (
    id UUID PRIMARY KEY,
    name VARCHAR(50) NOT NULL,           -- 'k3s-cluster', 'databases', 'standalone'
    cidr VARCHAR(20) NOT NULL,           -- '100.64.1.0/24'
    purpose VARCHAR(100),                -- 'K3s cluster for community projects'
    created_at TIMESTAMP DEFAULT NOW()
);

-- Update VMs table to include subnet
ALTER TABLE vms ADD COLUMN subnet_id UUID REFERENCES subnets(id);

-- Projects table (for community hosting)
CREATE TABLE projects (
    id UUID PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    owner VARCHAR(100) NOT NULL,         -- Community member email
    type VARCHAR(20) NOT NULL,           -- 'k8s-pod', 'standalone-vm', 'database'
    deployment_target VARCHAR(50),       -- 'k3s-cluster', 'vm-app-1', etc.
    status VARCHAR(20) NOT NULL,         -- 'pending', 'deploying', 'running', 'stopped'
    created_at TIMESTAMP DEFAULT NOW()
);

-- IP allocations per subnet
CREATE TABLE ip_allocations (
    id UUID PRIMARY KEY,
    subnet_id UUID REFERENCES subnets(id),
    ip_address INET NOT NULL UNIQUE,
    vm_id UUID REFERENCES vms(id),
    status VARCHAR(20) NOT NULL,         -- 'available', 'allocated'
    allocated_at TIMESTAMP
);
```

### Headscale Subnet Configuration

Configure Headscale to route traffic between subnets:

```yaml
# On each compute PC running VMs, advertise routes
# PC-1 (running k3s-master)
sudo tailscale up --advertise-routes=100.64.1.0/24

# PC-2 (running databases)
sudo tailscale up --advertise-routes=100.64.2.0/24

# PC-3 (running standalone VMs)
sudo tailscale up --advertise-routes=100.64.3.0/24

# On Headscale server, approve routes
headscale routes enable -i <node-id> -r 100.64.1.0/24
headscale routes enable -i <node-id> -r 100.64.2.0/24
headscale routes enable -i <node-id> -r 100.64.3.0/24
```

### Community Project Deployment Workflow

**User submits project:**

```yaml
# project-manifest.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: project-a
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: project-a
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web-app
  template:
    metadata:
      labels:
        app: web-app
    spec:
      containers:
      - name: app
        image: node:18
        ports:
        - containerPort: 3000
        env:
        - name: DATABASE_URL
          value: "postgres://100.64.2.10:5432/projecta"
---
apiVersion: v1
kind: Service
metadata:
  name: web-app
  namespace: project-a
spec:
  type: LoadBalancer
  ports:
  - port: 80
    targetPort: 3000
  selector:
    app: web-app
```

**Deploy:**

```bash
kubectl apply -f project-manifest.yaml

# K3s creates pods on available worker VMs
kubectl get pods -n project-a -o wide
# NAME                       READY   STATUS    NODE
# web-app-5d7f8c9b4-abc123   1/1     Running   k3s-worker-1
# web-app-5d7f8c9b4-def456   1/1     Running   k3s-worker-2

# Access the service
kubectl get svc -n project-a
# NAME      TYPE           CLUSTER-IP      EXTERNAL-IP     PORT(S)
# web-app   LoadBalancer   10.43.123.45    100.64.1.100    80:30123/TCP
```

### Advantages of Option A

✅ **Simple**: K3s is just another workload on your VMs  
✅ **Flexible**: Mix K3s, standalone VMs, and databases  
✅ **Isolated**: Each subnet is separate  
✅ **Standard**: Use normal K3s/kubectl workflows  
✅ **Resource efficient**: K3s is lightweight (~512MB RAM)

### Disadvantages

❌ **Manual VM creation**: You create VMs manually for K3s  
❌ **Fixed capacity**: K3s cluster size is static  
❌ **No auto-scaling**: Can't automatically add worker nodes

---

## Option B: K8s Orchestrates VM Creation (Advanced)

> **Summary**: K8s operator calls Ghost API to create VMs dynamically when needed. K8s orchestrates, Ghost Cloud executes.

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    Control Plane (100.64.0.1)                   │
│                                                                 │
│  ┌──────────────────┐         ┌──────────────────┐            │
│  │   Ghost API      │◄────────┤  K8s Control     │            │
│  │                  │         │  Plane           │            │
│  │  - Creates VMs   │         │                  │            │
│  │  - Manages IPs   │         │  - Custom CRD    │            │
│  │  - Tracks state  │         │  - Operator      │            │
│  └────────┬─────────┘         └──────────────────┘            │
│           │                                                    │
│           │                                                    │
│  ┌────────▼──────────────────────────────────────────────┐    │
│  │              PostgreSQL Database                      │    │
│  │  - VMs, IPs, Projects, Deployments                    │    │
│  └───────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────┘
                          │
                          │ API calls
                          │
        ┌─────────────────┼─────────────────┐
        ▼                 ▼                 ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│   VM-1       │  │   VM-2       │  │   VM-3       │
│ 100.64.1.10  │  │ 100.64.1.11  │  │ 100.64.2.10  │
│              │  │              │  │              │
│ Project A    │  │ Project B    │  │ Database     │
│ (Node.js)    │  │ (Python)     │  │ (PostgreSQL) │
│              │  │              │  │              │
│ Created by   │  │ Created by   │  │ Created by   │
│ K8s Operator │  │ K8s Operator │  │ K8s Operator │
└──────────────┘  └──────────────┘  └──────────────┘
```

### How It Works

**Step 1: Define Custom Resource Definition (CRD)**

```yaml
# ghostvm-crd.yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: ghostvms.ghostcloud.io
spec:
  group: ghostcloud.io
  versions:
    - name: v1
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          type: object
          properties:
            spec:
              type: object
              properties:
                projectName:
                  type: string
                flavor:
                  type: string
                  enum: [small, medium, large]
                template:
                  type: string
                subnet:
                  type: string
                deployment:
                  type: object
                  properties:
                    type:
                      type: string
                      enum: [docker, binary, script]
                    source:
                      type: string
                    env:
                      type: object
  scope: Namespaced
  names:
    plural: ghostvms
    singular: ghostvm
    kind: GhostVM
```

**Step 2: User Submits Project**

```yaml
# my-project.yaml
apiVersion: ghostcloud.io/v1
kind: GhostVM
metadata:
  name: my-web-app
  namespace: community-projects
spec:
  projectName: "Johns Portfolio"
  flavor: medium
  template: ubuntu
  subnet: "100.64.1.0/24"
  deployment:
    type: docker
    source: "ghcr.io/john/portfolio:latest"
    env:
      DATABASE_URL: "postgres://100.64.2.10:5432/portfolio"
      PORT: "3000"
```

**Step 3: K8s Operator Workflow**

```go
// Simplified operator logic
func (r *GhostVMReconciler) Reconcile(ctx context.Context, req ctrl.Request) {
    // 1. Get GhostVM resource
    ghostVM := &ghostcloudv1.GhostVM{}
    r.Get(ctx, req.NamespacedName, ghostVM)
    
    // 2. Call Ghost API to create VM
    vmSpec := &api.VMCreateRequest{
        Name:     ghostVM.Name,
        Flavor:   ghostVM.Spec.Flavor,
        Template: ghostVM.Spec.Template,
        Subnet:   ghostVM.Spec.Subnet,
    }
    
    vm, err := ghostAPIClient.CreateVM(vmSpec)
    if err != nil {
        return ctrl.Result{}, err
    }
    
    // 3. Wait for VM to be ready
    vm, err = ghostAPIClient.WaitForVM(vm.ID, 5*time.Minute)
    
    // 4. Deploy application to VM via SSH
    err = deployToVM(vm.IP, ghostVM.Spec.Deployment)
    
    // 5. Update status
    ghostVM.Status.VMID = vm.ID
    ghostVM.Status.IPAddress = vm.IP
    ghostVM.Status.State = "Running"
    r.Status().Update(ctx, ghostVM)
    
    return ctrl.Result{}, nil
}
```

**Step 4: Deployment**

```bash
# User submits project
kubectl apply -f my-project.yaml

# Operator watches for new GhostVM resources
# Operator calls Ghost API: POST /api/v1/vms
# Ghost API creates VM on available PC
# Operator deploys app to VM via SSH
# VM is ready

# Check status
kubectl get ghostvm my-web-app
# NAME         VM-ID      IP            STATUS
# my-web-app   vm-abc123  100.64.1.15   Running

# Access logs
kubectl logs ghostvm/my-web-app
```

### Ghost API Extensions

Add endpoints for operator integration:

```go
// API endpoints for K8s operator
POST   /api/v1/vms                    // Create VM
GET    /api/v1/vms/{id}               // Get VM status
DELETE /api/v1/vms/{id}               // Delete VM
POST   /api/v1/vms/{id}/deploy        // Deploy app to VM
GET    /api/v1/vms/{id}/logs          // Get app logs
POST   /api/v1/subnets/{id}/allocate  // Allocate IP from subnet
```

### Database Schema for Option B

```sql
-- Deployments table
CREATE TABLE deployments (
    id UUID PRIMARY KEY,
    vm_id UUID REFERENCES vms(id),
    project_name VARCHAR(100) NOT NULL,
    deployment_type VARCHAR(20) NOT NULL,  -- 'docker', 'binary', 'script'
    source VARCHAR(255) NOT NULL,          -- Image URL, binary path, script URL
    env_vars JSONB,                        -- Environment variables
    status VARCHAR(20) NOT NULL,           -- 'deploying', 'running', 'failed'
    deployed_at TIMESTAMP,
    logs TEXT
);

-- K8s operator state
CREATE TABLE operator_state (
    id UUID PRIMARY KEY,
    ghostvm_name VARCHAR(100) NOT NULL,
    ghostvm_namespace VARCHAR(100) NOT NULL,
    vm_id UUID REFERENCES vms(id),
    last_reconcile TIMESTAMP,
    reconcile_count INT DEFAULT 0
);
```

### Advantages of Option B

✅ **Dynamic**: VMs created on-demand  
✅ **Automated**: No manual VM creation  
✅ **K8s-native**: Use kubectl for everything  
✅ **Scalable**: Automatically provision resources  
✅ **GitOps-friendly**: Declarative manifests

### Disadvantages

❌ **Complex**: Need to build custom operator  
❌ **Overhead**: K8s + operator + Ghost API  
❌ **Debugging**: More moving parts  
❌ **Learning curve**: Requires K8s operator knowledge

---

## Comparison: Option A vs Option B

| Feature | Option A (K3s as Tenant) | Option B (K8s Orchestrates) |
|---------|--------------------------|------------------------------|
| **Complexity** | ⭐⭐ Simple | ⭐⭐⭐⭐⭐ Complex |
| **Setup Time** | ~1 hour | ~1 week (build operator) |
| **VM Creation** | Manual (`ghost create`) | Automatic (operator) |
| **Scaling** | Manual | Automatic |
| **Use Case** | Fixed workloads | Dynamic workloads |
| **Best For** | Community hosting, stable apps | Auto-scaling, multi-tenant SaaS |
| **Maintenance** | Low | High |

---

## Recommended Approach

### Start with Option A

**For most use cases, Option A is recommended:**

1. Create 3-5 VMs for K3s cluster
2. Install K3s
3. Deploy community projects as K8s pods
4. Use separate VMs for databases
5. Mix K3s and standalone VMs as needed

**When to use Option B:**

- You need automatic VM provisioning
- You have highly dynamic workloads
- You want full GitOps integration
- You have resources to build/maintain operator

---

## Implementation Example (Option A)

### Complete Setup Script

```bash
#!/bin/bash
# setup-k3s-cluster.sh - Set up K3s on Ghost Cloud

set -e

echo "🚀 Setting up K3s cluster on Ghost Cloud"

# 1. Create VMs
echo "📦 Creating VMs..."
ghost create k3s-master --flavor large --template ubuntu
ghost create k3s-worker-1 --flavor medium --template ubuntu
ghost create k3s-worker-2 --flavor medium --template ubuntu

# Wait for VMs to be ready
sleep 60

# 2. Get VM IPs
MASTER_IP=$(ghost list | grep k3s-master | awk '{print $4}')
WORKER1_IP=$(ghost list | grep k3s-worker-1 | awk '{print $4}')
WORKER2_IP=$(ghost list | grep k3s-worker-2 | awk '{print $4}')

echo "Master IP: $MASTER_IP"
echo "Worker 1 IP: $WORKER1_IP"
echo "Worker 2 IP: $WORKER2_IP"

# 3. Install K3s on master
echo "📦 Installing K3s master..."
ghost ssh k3s-master << 'EOF'
curl -sfL https://get.k3s.io | sh -s - server \
  --cluster-init \
  --tls-san=$(hostname -I | awk '{print $1}')
EOF

# 4. Get join token
echo "🔑 Getting join token..."
TOKEN=$(ghost ssh k3s-master "sudo cat /var/lib/rancher/k3s/server/node-token")

# 5. Install K3s on workers
echo "📦 Installing K3s workers..."
ghost ssh k3s-worker-1 << EOF
curl -sfL https://get.k3s.io | K3S_URL=https://$MASTER_IP:6443 \
  K3S_TOKEN=$TOKEN sh -
EOF

ghost ssh k3s-worker-2 << EOF
curl -sfL https://get.k3s.io | K3S_URL=https://$MASTER_IP:6443 \
  K3S_TOKEN=$TOKEN sh -
EOF

# 6. Get kubeconfig
echo "📝 Getting kubeconfig..."
ghost ssh k3s-master "sudo cat /etc/rancher/k3s/k3s.yaml" > k3s.yaml
sed -i "s/127.0.0.1/$MASTER_IP/g" k3s.yaml

echo ""
echo "✅ K3s cluster ready!"
echo ""
echo "Export kubeconfig:"
echo "  export KUBECONFIG=$(pwd)/k3s.yaml"
echo ""
echo "Verify cluster:"
echo "  kubectl get nodes"
```

### Usage

```bash
# Run setup
./setup-k3s-cluster.sh

# Export kubeconfig
export KUBECONFIG=./k3s.yaml

# Verify
kubectl get nodes
# NAME           STATUS   ROLES                  AGE
# k3s-master     Ready    control-plane,master   5m
# k3s-worker-1   Ready    <none>                 3m
# k3s-worker-2   Ready    <none>                 3m

# Deploy a project
kubectl create namespace project-a
kubectl apply -f project-a.yaml -n project-a
```

---

## Summary

**Two integration options:**

1. **Option A (Recommended)**: K3s runs on VMs created by Ghost Cloud
   - Simple, stable, production-ready
   - Perfect for community hosting
   - 1-hour setup

2. **Option B (Advanced)**: K8s operator creates VMs via Ghost API
   - Complex, dynamic, auto-scaling
   - Requires custom operator development
   - 1-week+ setup

**Choose Option A** unless you specifically need dynamic VM provisioning.

---



### What You're Building

A **private cloud platform** where you can manage virtual machines across multiple physical computers (PCs) in different locations, all connected through a secure private network.

**Core Capabilities:**

- **Distributed VM Management**: Run VMs on any of your PCs (home desktop, office server, old laptop)
- **Automatic Resource Discovery**: System finds which PC has available CPU/RAM/disk
- **CLI-Driven**: Simple commands like `ghost create web-1 --flavor medium`
- **Private Network**: All communication over Headscale VPN (your own private network)
- **Single-Tenant**: Built for you, no multi-user complexity

**Real-World Scenario:**

```
You have:
- Gaming PC at home (powerful: 16 CPU, 64GB RAM)
- Old laptop in office (modest: 4 CPU, 8GB RAM)
- Server at friend's house (medium: 8 CPU, 32GB RAM)

You want:
- Run `ghost create database-1 --flavor large` from your laptop
- System automatically picks gaming PC (has most resources)
- VM gets created there
- You can SSH to it from anywhere
```

---

## 🏗️ System Architecture

### High-Level Overview

![Ghost Cloud Platform Architecture](images/ghost_cloud_architecture.png)

*Visual representation of the complete Ghost Cloud architecture showing control plane, Headscale VPN network, and distributed compute nodes with VMs.*

---

### Network Topology

![Ghost Cloud Network Topology](images/ghost_cloud_network.png)

*Detailed network diagram showing subnets (K3s cluster, databases, standalone VMs) and communication flows across the Headscale VPN.*

---

### Architecture Description


```
┌──────────────────────────────────────────────────────────────────────┐
│                        YOUR LAPTOP (Anywhere)                        │
│                                                                      │
│  ┌────────────────────────────────────────────────────────────────┐ │
│  │  Ghost CLI                                                      │ │
│  │  $ ghost create web-1 --flavor medium --template nginx         │ │
│  │  $ ghost list                                                   │ │
│  │  $ ghost ssh web-1                                              │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                                                                      │
└──────────────────────────────┬───────────────────────────────────────┘
                               │
                               │ HTTPS over Headscale VPN
                               │
                ┌──────────────┴──────────────┐
                │   Headscale VPN Network     │
                │   100.64.0.0/10             │
                │   (Private, Encrypted)      │
                └──────────────┬──────────────┘
                               │
        ┌──────────────────────┼──────────────────────┐
        │                      │                      │
        ▼                      ▼                      ▼
┌───────────────┐      ┌───────────────┐      ┌───────────────┐
│  CONTROL PC   │      │  COMPUTE PC 1 │      │  COMPUTE PC 2 │
│ 100.64.0.1    │      │ 100.64.0.10   │      │ 100.64.0.11   │
│               │      │               │      │               │
│ ┌───────────┐ │      │ ┌───────────┐ │      │ ┌───────────┐ │
│ │ Ghost API │ │      │ │   Agent   │ │      │ │   Agent   │ │
│ │  Service  │ │      │ │           │ │      │ │           │ │
│ └─────┬─────┘ │      │ └─────┬─────┘ │      │ └─────┬─────┘ │
│       │       │      │       │       │      │       │       │
│ ┌─────▼─────┐ │      │ ┌─────▼─────┐ │      │ ┌─────▼─────┐ │
│ │PostgreSQL │ │      │ │  Libvirt  │ │      │ │  Libvirt  │ │
│ │ Database  │ │      │ │    KVM    │ │      │ │    KVM    │ │
│ └───────────┘ │      │ └─────┬─────┘ │      │ └─────┬─────┘ │
│               │      │       │       │      │       │       │
│               │      │  ┌────▼────┐  │      │  ┌────▼────┐  │
│               │      │  │   VMs   │  │      │  │   VMs   │  │
│               │      │  │ ┌─┐ ┌─┐ │  │      │  │ ┌─┐ ┌─┐ │  │
│               │      │  │ │1│ │2│ │  │      │  │ │3│ │4│ │  │
│               │      │  │ └─┘ └─┘ │  │      │  │ └─┘ └─┘ │  │
│               │      │  └─────────┘  │      │  └─────────┘  │
└───────────────┘      └───────────────┘      └───────────────┘
```

### Component Responsibilities

| Component       | Location        | Role                               | Technology            |
| --------------- | --------------- | ---------------------------------- | --------------------- |
| **Ghost CLI**   | Your laptop     | User interface, sends commands     | Go binary             |
| **Ghost API**   | Control PC      | Brain: schedules VMs, tracks state | Go + Gin + PostgreSQL |
| **Ghost Agent** | Each compute PC | Worker: creates/manages VMs        | Go + libvirt-go       |
| **Headscale**   | Control PC      | Private VPN server                 | Headscale daemon      |
| **PostgreSQL**  | Control PC      | Stores VM info, PC resources       | PostgreSQL 15+        |
| **Libvirt/KVM** | Each compute PC | Virtualization engine              | KVM/QEMU              |

---

## 🧩 Core Components

### 1. Ghost CLI (Command-Line Interface)

**Purpose**: Your primary way to interact with the cloud platform.

**What It Does:**

- Parses your commands (`create`, `list`, `ssh`, `delete`)
- Validates input (VM names, flavors, templates)
- Communicates with Ghost API over Headscale network
- Displays formatted output
- Handles SSH connections to VMs

**User Experience:**

```bash
# Create a VM
$ ghost create web-1 --flavor medium --template nginx
✅ VM 'web-1' created on gaming-pc
   IP: 192.168.122.5
   SSH: ghost ssh web-1

# List all VMs across all PCs
$ ghost list
NAME     HOST        STATE    IP              CREATED
web-1    gaming-pc   running  192.168.122.5   2m ago
db-1     office-pc   running  192.168.122.8   1h ago

# SSH to VM (CLI figures out which PC it's on)
$ ghost ssh web-1
Connecting to web-1 (gaming-pc)...
ubuntu@web-1:~$

# Delete VM
$ ghost delete web-1
⚠️  WARNING: This will permanently delete 'web-1'
Are you sure? [y/N] y
✅ VM 'web-1' deleted
```

**Technical Details:**

- **Language**: Go (compiles to single binary, cross-platform)
- **Configuration**: Stored in `~/.ghost/config.yaml`
- **Authentication**: API token stored in `~/.ghost/credentials`
- **Communication**: HTTPS REST API calls to Ghost API service

---

### 2. Ghost API Service (Control Plane)

**Purpose**: Central orchestration service that manages the entire cloud.

**What It Does:**

- **Accepts requests** from CLI (create VM, list VMs, etc.)
- **Schedules VMs**: Decides which PC should run each VM based on available resources
- **Tracks state**: Maintains database of all VMs and PCs
- **Coordinates agents**: Sends commands to agents on compute PCs
- **Provides queries**: Returns VM information to CLI

**Architecture:**

```
┌─────────────────────────────────────────────────────────┐
│                    Ghost API Service                    │
│                                                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐ │
│  │   REST API   │  │  Scheduler   │  │  DB Manager  │ │
│  │              │  │              │  │              │ │
│  │ - Create VM  │  │ - Find host  │  │ - Store VMs  │ │
│  │ - List VMs   │  │ - Bin-pack   │  │ - Store hosts│ │
│  │ - Delete VM  │  │ - Spread     │  │ - Queries    │ │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘ │
│         │                 │                 │         │
│         └─────────────────┼─────────────────┘         │
│                           │                           │
│                    ┌──────▼──────┐                    │
│                    │ PostgreSQL  │                    │
│                    │  Database   │                    │
│                    └─────────────┘                    │
└─────────────────────────────────────────────────────────┘
```

**Database Schema:**

```sql
-- Tracks all your PCs
CREATE TABLE hosts (
    id UUID PRIMARY KEY,
    name VARCHAR(100) NOT NULL,           -- "gaming-pc", "office-laptop"
    headscale_ip INET NOT NULL,           -- 100.64.0.10
    total_cpu INT NOT NULL,               -- 16 cores
    total_ram_gb INT NOT NULL,            -- 64 GB
    total_disk_gb INT NOT NULL,           -- 1000 GB
    available_cpu INT NOT NULL,           -- 8 cores (currently free)
    available_ram_gb INT NOT NULL,        -- 32 GB (currently free)
    available_disk_gb INT NOT NULL,       -- 500 GB (currently free)
    status VARCHAR(20) NOT NULL,          -- 'online', 'offline', 'maintenance'
    last_heartbeat TIMESTAMP,             -- Last time agent checked in
    created_at TIMESTAMP DEFAULT NOW()
);

-- Tracks all VMs
CREATE TABLE vms (
    id UUID PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL,    -- "web-1"
    host_id UUID REFERENCES hosts(id),    -- Which PC is it on?
    flavor VARCHAR(50) NOT NULL,          -- "medium"
    template VARCHAR(50) NOT NULL,        -- "nginx"
    vcpu INT NOT NULL,                    -- 4 cores
    ram_gb INT NOT NULL,                  -- 8 GB
    disk_gb INT NOT NULL,                 -- 80 GB
    ip_address INET,                      -- 192.168.122.5
    status VARCHAR(20) NOT NULL,          -- 'creating', 'running', 'stopped'
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- VM flavors (sizes)
CREATE TABLE flavors (
    name VARCHAR(50) PRIMARY KEY,         -- "small", "medium", "large"
    vcpu INT NOT NULL,
    ram_gb INT NOT NULL,
    disk_gb INT NOT NULL,
    description TEXT
);
```

**API Endpoints:**

```
POST   /api/v1/vms              Create new VM
GET    /api/v1/vms              List all VMs
GET    /api/v1/vms/{name}       Get VM details
DELETE /api/v1/vms/{name}       Delete VM
POST   /api/v1/vms/{name}/start Start VM
POST   /api/v1/vms/{name}/stop  Stop VM

GET    /api/v1/hosts            List all compute PCs
GET    /api/v1/hosts/{id}       Get PC details
GET    /api/v1/status           Cluster status
```

---

### 3. Ghost Agent (Compute Node Worker)

**Purpose**: Runs on each PC that can host VMs. Does the actual work of creating and managing VMs.

**What It Does:**

- **Registers** with API service on startup
- **Reports resources** every 30 seconds (heartbeat): "I have X CPU, Y RAM, Z disk available"
- **Receives commands** from API: "Create this VM", "Delete that VM"
- **Manages VMs** using Libvirt/KVM
- **Reports status** back to API

**Agent Lifecycle:**

```
┌─────────────────────────────────────────────────────────┐
│                      Agent Startup                      │
└───────────────────────┬─────────────────────────────────┘
                        │
                        ▼
        ┌───────────────────────────────┐
        │ 1. Connect to Libvirt         │
        │    (qemu:///system)           │
        └───────────┬───────────────────┘
                    │
                    ▼
        ┌───────────────────────────────┐
        │ 2. Register with API          │
        │    POST /api/v1/hosts         │
        │    {name, ip, resources}      │
        └───────────┬───────────────────┘
                    │
                    ▼
        ┌───────────────────────────────┐
        │ 3. Start Heartbeat Loop       │
        │    Every 30 seconds:          │
        │    - Calculate free resources │
        │    - Send to API              │
        └───────────┬───────────────────┘
                    │
                    ▼
        ┌───────────────────────────────┐
        │ 4. Listen for Commands        │
        │    gRPC server on port 9090   │
        │    - CreateVM                 │
        │    - DeleteVM                 │
        │    - StartVM                  │
        │    - StopVM                   │
        └───────────────────────────────┘
```

**Heartbeat Message:**

```json
{
  "host_id": "550e8400-e29b-41d4-a716-446655440000",
  "timestamp": "2025-12-03T23:00:00Z",
  "resources": {
    "total_cpu": 16,
    "available_cpu": 8,
    "total_ram_gb": 64,
    "available_ram_gb": 32,
    "total_disk_gb": 1000,
    "available_disk_gb": 500
  },
  "vms": [
    {
      "id": "vm-uuid-1",
      "name": "web-1",
      "state": "running",
      "ip": "192.168.122.5"
    }
  ]
}
```

**VM Creation Process:**

```
API calls agent.CreateVM(spec)
         │
         ▼
┌─────────────────────────────────────────┐
│ 1. Download base image (if needed)      │
│    Ubuntu 22.04 cloud image             │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 2. Create VM disk (COW from base)       │
│    /var/lib/libvirt/images/web-1.qcow2  │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 3. Generate cloud-init config           │
│    - Set hostname                       │
│    - Create user (ubuntu)               │
│    - Run template script (nginx)        │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 4. Create VM in Libvirt                 │
│    virsh define web-1.xml               │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 5. Start VM                             │
│    virsh start web-1                    │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 6. Wait for IP (DHCP)                   │
│    Timeout: 60 seconds                  │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 7. Report back to API                   │
│    VM created, IP: 192.168.122.5        │
└─────────────────────────────────────────┘
```

---

## 🔄 Communication Flow

### Complete VM Creation Flow

```
┌──────────┐         ┌──────────┐         ┌──────────┐         ┌──────────┐
│   CLI    │         │   API    │         │ Scheduler│         │  Agent   │
│ (Laptop) │         │(Control) │         │          │         │ (PC-1)   │
└────┬─────┘         └────┬─────┘         └────┬─────┘         └────┬─────┘
     │                    │                    │                    │
     │ POST /api/v1/vms   │                    │                    │
     │ {name: "web-1",    │                    │                    │
     │  flavor: "medium"} │                    │                    │
     ├───────────────────>│                    │                    │
     │                    │                    │                    │
     │                    │ Find host with     │                    │
     │                    │ 4 CPU + 8GB RAM    │                    │
     │                    ├───────────────────>│                    │
     │                    │                    │                    │
     │                    │                    │ Query DB:          │
     │                    │                    │ PC-1: 8 CPU free ✓ │
     │                    │                    │ PC-2: 2 CPU free ✗ │
     │                    │                    │                    │
     │                    │ Use PC-1           │                    │
     │                    │<───────────────────┤                    │
     │                    │                    │                    │
     │                    │ gRPC: CreateVM(spec)                    │
     │                    ├────────────────────────────────────────>│
     │                    │                    │                    │
     │                    │                    │                    │ Create disk
     │                    │                    │                    │ Generate cloud-init
     │                    │                    │                    │ Start VM
     │                    │                    │                    │ Wait for IP...
     │                    │                    │                    │
     │                    │ VM created, IP: 192.168.122.5           │
     │                    │<────────────────────────────────────────┤
     │                    │                    │                    │
     │                    │ Update DB:         │                    │
     │                    │ status=running     │                    │
     │                    │                    │                    │
     │ Response:          │                    │                    │
     │ {id, name, ip,     │                    │                    │
     │  host, status}     │                    │                    │
     │<───────────────────┤                    │                    │
     │                    │                    │                    │
     ▼                    ▼                    ▼                    ▼
```

### SSH Connection Flow

```
┌──────────┐         ┌──────────┐         ┌──────────┐         ┌──────────┐
│   CLI    │         │   API    │         │ Headscale│         │    VM    │
│ (Laptop) │         │          │         │   VPN    │         │  (PC-1)  │
└────┬─────┘         └────┬─────┘         └────┬─────┘         └────┬─────┘
     │                    │                    │                    │
     │ ghost ssh web-1    │                    │                    │
     │                    │                    │                    │
     │ GET /api/v1/vms/   │                    │                    │
     │     web-1          │                    │                    │
     ├───────────────────>│                    │                    │
     │                    │                    │                    │
     │ Response:          │                    │                    │
     │ {host: "PC-1",     │                    │                    │
     │  host_ip:          │                    │                    │
     │  "100.64.0.10",    │                    │                    │
     │  vm_ip:            │                    │                    │
     │  "192.168.122.5"}  │                    │                    │
     │<───────────────────┤                    │                    │
     │                    │                    │                    │
     │ SSH via Headscale  │                    │                    │
     │ to 100.64.0.10     │                    │                    │
     ├────────────────────────────────────────>│                    │
     │                    │                    │                    │
     │                    │                    │ Route to PC-1      │
     │                    │                    │                    │
     │ Then SSH to VM     │                    │                    │
     │ at 192.168.122.5   │                    │                    │
     ├────────────────────────────────────────────────────────────>│
     │                    │                    │                    │
     │                    │                    │    SSH Session     │
     │<────────────────────────────────────────────────────────────┤
     │                    │                    │                    │
     ▼                    ▼                    ▼                    ▼
```

---

## 🌐 Networking Architecture

### Headscale VPN Network

**What is Headscale?**

- Open-source, self-hosted alternative to Tailscale
- Creates a private VPN connecting all your devices
- Works through NAT/firewalls automatically
- Encrypted, secure communication
- Each device gets a private IP (100.64.0.x)

**Network Topology:**

```
┌─────────────────────────────────────────────────────────────┐
│              Headscale VPN (100.64.0.0/10)                  │
│                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │  Control PC  │  │ Compute PC-1 │  │ Compute PC-2 │     │
│  │ 100.64.0.1   │  │ 100.64.0.10  │  │ 100.64.0.11  │     │
│  │              │  │              │  │              │     │
│  │ - API        │  │ - Agent      │  │ - Agent      │     │
│  │ - Database   │  │ - Libvirt    │  │ - Libvirt    │     │
│  │ - Headscale  │  │              │  │              │     │
│  └──────────────┘  └──────┬───────┘  └──────┬───────┘     │
│                           │                 │             │
│                    ┌──────▼─────────────────▼──────┐      │
│                    │   NAT Network (per PC)        │      │
│                    │   192.168.122.0/24            │      │
│                    │                               │      │
│                    │  ┌────┐  ┌────┐  ┌────┐      │      │
│                    │  │VM-1│  │VM-2│  │VM-3│      │      │
│                    │  │.5  │  │.6  │  │.7  │      │      │
│                    │  └────┘  └────┘  └────┘      │      │
│                    └───────────────────────────────┘      │
│                                                           │
│  ┌──────────────┐                                        │
│  │ Your Laptop  │                                        │
│  │ 100.64.0.50  │                                        │
│  │              │                                        │
│  │ - CLI        │                                        │
│  └──────────────┘                                        │
└─────────────────────────────────────────────────────────────┘
```

**Setup Process:**

1. **Install Headscale on Control PC:**

```bash
wget https://github.com/juanfont/headscale/releases/download/v0.22.3/headscale_0.22.3_linux_amd64
sudo mv headscale /usr/local/bin/
sudo mkdir -p /etc/headscale

# Create config
cat > /etc/headscale/config.yaml <<EOF
server_url: https://headscale.yourdomain.com:8080
listen_addr: 0.0.0.0:8080
ip_prefixes:
  - 100.64.0.0/10
EOF

# Start Headscale
sudo headscale serve
```

2. **Connect Each PC:**

```bash
# On each PC (including control PC):
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up --login-server=http://<control-pc-public-ip>:8080

# On control PC, approve each node:
headscale nodes list
headscale nodes register --user ghost --key <node-key>
```

3. **Verify Connectivity:**

```bash
# From any PC, ping others:
ping 100.64.0.1   # Control PC
ping 100.64.0.10  # Compute PC-1
ping 100.64.0.11  # Compute PC-2
```

### VM Networking

**NAT Network (Default):**

- Each PC has its own NAT network: `192.168.122.0/24`
- VMs get IPs via DHCP: `192.168.122.5`, `192.168.122.6`, etc.
- VMs can access internet through host
- SSH requires jump host: `ssh -J user@100.64.0.10 ubuntu@192.168.122.5`

**Why NAT?**

- Simple to set up
- VMs are isolated per host
- No IP conflicts between hosts
- Works out of the box with Libvirt

---

## 🔄 VM Lifecycle Workflows

### 1. Creating a VM

**User Command:**

```bash
$ ghost create web-1 --flavor medium --template nginx
```

**Step-by-Step Process:**

```
Step 1: CLI Validates Input
├─ Check flavor exists (medium = 4 CPU, 8GB RAM, 80GB disk)
├─ Check template exists (nginx.sh)
└─ Generate API request

Step 2: CLI → API
├─ POST https://100.64.0.1:8080/api/v1/vms
├─ Headers: Authorization: Bearer <token>
└─ Body: {name: "web-1", flavor: "medium", template: "nginx"}

Step 3: API Validates & Schedules
├─ Check VM name not already used
├─ Call Scheduler: Find host with 4 CPU + 8GB RAM free
├─ Scheduler queries database:
│   ├─ PC-1 (gaming-pc): 8 CPU free, 32GB RAM free ✓
│   ├─ PC-2 (office-pc): 2 CPU free, 4GB RAM free ✗
│   └─ Decision: Use PC-1
├─ Reserve resources in database
└─ Create VM record (status: creating)

Step 4: API → Agent (PC-1)
├─ gRPC call: CreateVM(vm_spec)
└─ Wait for response (async)

Step 5: Agent Creates VM
├─ Download base image (if not cached)
│   └─ Ubuntu 22.04 cloud image
├─ Create VM disk (COW from base)
│   └─ /var/lib/libvirt/images/web-1.qcow2 (80GB)
├─ Generate cloud-init ISO
│   ├─ Hostname: web-1
│   ├─ User: ubuntu (with sudo)
│   ├─ Password: ubuntu (temporary)
│   └─ Run template: nginx.sh
├─ Define VM in Libvirt
│   ├─ 4 vCPU
│   ├─ 8192 MB RAM
│   ├─ Disk: web-1.qcow2
│   └─ Network: default (NAT)
├─ Start VM
│   └─ virsh start web-1
└─ Wait for IP (up to 60 seconds)
    └─ Poll: virsh domifaddr web-1

Step 6: Agent → API
├─ Report: VM created successfully
├─ IP: 192.168.122.5
└─ Status: running

Step 7: API Updates Database
├─ Update VM record
│   ├─ status: running
│   ├─ ip: 192.168.122.5
│   └─ host_id: PC-1
└─ Update host resources
    ├─ available_cpu: 8 → 4
    └─ available_ram_gb: 32 → 24

Step 8: API → CLI
└─ Response: {id, name, host, ip, status}

Step 9: CLI Displays Result
✅ VM 'web-1' created on gaming-pc
   IP: 192.168.122.5
   SSH: ghost ssh web-1
```

### 2. Listing VMs

**User Command:**

```bash
$ ghost list
```

**Process:**

```
CLI → API: GET /api/v1/vms
API → Database: SELECT * FROM vms
Database → API: Return all VM records
API → CLI: JSON array of VMs
CLI → User: Formatted table

Output:
NAME     HOST        STATE    IP              CREATED
web-1    gaming-pc   running  192.168.122.5   2m ago
db-1     office-pc   running  192.168.122.8   1h ago
app-1    gaming-pc   stopped  192.168.122.6   3h ago
```

### 3. SSH to VM

**User Command:**

```bash
$ ghost ssh web-1
```

**Process:**

```
Step 1: CLI → API
└─ GET /api/v1/vms/web-1

Step 2: API → Database
└─ SELECT * FROM vms WHERE name = 'web-1'

Step 3: API → CLI
└─ Response: {
     name: "web-1",
     host: "gaming-pc",
     host_ip: "100.64.0.10",
     vm_ip: "192.168.122.5",
     status: "running"
   }

Step 4: CLI Establishes SSH
├─ Method: Jump host (ProxyJump)
├─ Command: ssh -J ubuntu@100.64.0.10 ubuntu@192.168.122.5
└─ User sees: ubuntu@web-1:~$
```

### 4. Deleting a VM

**User Command:**

```bash
$ ghost delete web-1
```

**Process:**

```
Step 1: CLI Confirms
└─ Prompt: "⚠️  WARNING: This will permanently delete 'web-1'. Are you sure? [y/N]"

Step 2: CLI → API
└─ DELETE /api/v1/vms/web-1

Step 3: API → Database
└─ Get VM details (which host?)

Step 4: API → Agent (PC-1)
└─ gRPC: DeleteVM(web-1)

Step 5: Agent Deletes VM
├─ Stop VM: virsh destroy web-1
├─ Undefine VM: virsh undefine web-1 --remove-all-storage
└─ Delete disk: rm /var/lib/libvirt/images/web-1.qcow2

Step 6: Agent → API
└─ Report: VM deleted

Step 7: API Updates Database
├─ Delete VM record
└─ Update host resources
    ├─ available_cpu: 4 → 8
    └─ available_ram_gb: 24 → 32

Step 8: API → CLI
└─ Response: Success

Step 9: CLI Displays
└─ ✅ VM 'web-1' deleted
```

---

## 📊 Resource Scheduling

### Scheduler Algorithm

**Goal**: Decide which PC should run a new VM.

**Inputs:**

- VM requirements (CPU, RAM, disk)
- List of available PCs with current resources

**Output:**

- Selected PC (or error if no PC has resources)

**Algorithm (Bin-Packing Strategy):**

```
function SelectHost(vm_requirements):
    # Step 1: Get all online PCs
    hosts = database.GetOnlineHosts()

    # Step 2: Filter - only PCs with enough resources
    eligible = []
    for host in hosts:
        if host.available_cpu >= vm.cpu AND
           host.available_ram >= vm.ram AND
           host.available_disk >= vm.disk:
            eligible.append(host)

    # Step 3: Check if any PC qualifies
    if len(eligible) == 0:
        return ERROR: "No PC has enough resources"

    # Step 4: Score each PC
    # Bin-packing: prefer PCs that are already fuller
    # (better resource utilization)
    for host in eligible:
        cpu_used_percent = (host.total_cpu - host.available_cpu) / host.total_cpu
        ram_used_percent = (host.total_ram - host.available_ram) / host.total_ram

        # Higher score = more full = preferred
        host.score = (cpu_used_percent + ram_used_percent) / 2

    # Step 5: Select PC with highest score
    selected = max(eligible, key=lambda h: h.score)

    return selected
```

**Example:**

```
VM Requirements: 4 CPU, 8GB RAM, 80GB disk

Available PCs:
┌────────────┬───────────┬───────────┬──────────┬───────┐
│ PC         │ Total CPU │ Free CPU  │ Free RAM │ Score │
├────────────┼───────────┼───────────┼──────────┼───────┤
│ gaming-pc  │ 16        │ 8 (50%)   │ 32GB     │ 0.50  │ ← Selected
│ office-pc  │ 8         │ 6 (75%)   │ 16GB     │ 0.25  │
│ old-laptop │ 4         │ 2 (50%)   │ 4GB      │ ✗     │ (not enough RAM)
└────────────┴───────────┴───────────┴──────────┴───────┘

Decision: Use gaming-pc (highest score = most utilized)
```

**Alternative Strategies:**

1. **Spread (Even Distribution):**

   - Score = available_cpu (higher = preferred)
   - Distributes VMs evenly across PCs
   - Better for load balancing

2. **Affinity (Keep Together):**

   - Prefer PC that already has related VMs
   - Example: Keep all database VMs on same PC

3. **Cost-Based:**
   - Prefer cheaper/older hardware first
   - Save powerful PCs for demanding workloads

---

## 💾 Data Management

### Database Design

**PostgreSQL Schema:**

```sql
-- Hosts table: Your PCs
CREATE TABLE hosts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(100) NOT NULL UNIQUE,
    headscale_ip INET NOT NULL,
    total_cpu INT NOT NULL,
    total_ram_gb INT NOT NULL,
    total_disk_gb INT NOT NULL,
    available_cpu INT NOT NULL,
    available_ram_gb INT NOT NULL,
    available_disk_gb INT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'online',
    last_heartbeat TIMESTAMP,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- VMs table: Your virtual machines
CREATE TABLE vms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(100) NOT NULL UNIQUE,
    host_id UUID NOT NULL REFERENCES hosts(id) ON DELETE CASCADE,
    flavor VARCHAR(50) NOT NULL,
    template VARCHAR(50) NOT NULL,
    vcpu INT NOT NULL,
    ram_gb INT NOT NULL,
    disk_gb INT NOT NULL,
    ip_address INET,
    status VARCHAR(20) NOT NULL DEFAULT 'creating',
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Flavors table: VM sizes
CREATE TABLE flavors (
    name VARCHAR(50) PRIMARY KEY,
    vcpu INT NOT NULL,
    ram_gb INT NOT NULL,
    disk_gb INT NOT NULL,
    description TEXT
);

-- Insert default flavors
INSERT INTO flavors VALUES
    ('small', 2, 4, 40, 'Small workloads'),
    ('medium', 4, 8, 80, 'General purpose'),
    ('large', 8, 16, 160, 'Large applications');

-- Indexes for performance
CREATE INDEX idx_vms_host_id ON vms(host_id);
CREATE INDEX idx_vms_status ON vms(status);
CREATE INDEX idx_hosts_status ON hosts(status);
```

### State Synchronization

**Problem**: Database might be out of sync with reality.

**Solution**: Agent heartbeat updates database every 30 seconds.

**Heartbeat Process:**

```
Every 30 seconds, Agent:
1. Queries Libvirt: List all VMs and their states
2. Calculates available resources
3. Sends to API:
   {
     host_id: "uuid",
     resources: {cpu, ram, disk},
     vms: [{name, state, ip}, ...]
   }
4. API updates database:
   - Update host.available_cpu, available_ram, available_disk
   - Update vm.status, vm.ip for each VM
   - Update host.last_heartbeat
```

**Handling Offline PCs:**

```
API checks every minute:
- If host.last_heartbeat > 2 minutes ago:
  - Mark host.status = 'offline'
  - Mark all VMs on that host as 'unreachable'
```

---

## 🛠️ Technology Stack

### Recommended Stack

| Layer              | Technology           | Justification                                  |
| ------------------ | -------------------- | ---------------------------------------------- |
| **CLI**            | Go                   | Single binary, cross-platform, fast            |
| **API Service**    | Go + Gin framework   | High performance, great concurrency, type-safe |
| **Agent**          | Go + libvirt-go      | Native Libvirt bindings, low overhead          |
| **Database**       | PostgreSQL 15+       | ACID, JSON support, mature, reliable           |
| **API Protocol**   | REST (CLI↔API)       | Simple, HTTP-friendly, easy debugging          |
| **Agent Protocol** | gRPC (API↔Agent)     | Fast, bidirectional, type-safe                 |
| **Virtualization** | KVM/QEMU/Libvirt     | Production-grade, same as AWS/GCP              |
| **VM Init**        | Cloud-init           | Industry standard, flexible                    |
| **VPN**            | Headscale            | Self-hosted, secure, works through NAT         |
| **Monitoring**     | Prometheus + Grafana | Industry standard, rich ecosystem              |

### Why Go?

**Advantages:**

- **Single binary**: Just copy one file to deploy
- **Fast**: Compiled, efficient
- **Concurrency**: Goroutines perfect for handling many agents
- **Type-safe**: Catch errors at compile time
- **Cross-platform**: Works on Linux, macOS, Windows
- **Great libraries**: libvirt-go, gRPC, Gin, GORM

**Alternative: Python**

- Easier to write (faster development)
- More libraries available
- Good for prototyping
- **Recommendation**: Start with Python, migrate to Go later if needed

---

## 🚀 Implementation Roadmap

### Phase 1: Foundation (Week 1-2)

**Goal**: Get basic system working with 2 PCs.

**Tasks:**

- [ ] Set up Headscale server on control PC
- [ ] Connect 2 PCs to Headscale network
- [ ] Create PostgreSQL database and schema
- [ ] Build API service skeleton
  - [ ] HTTP server with Gin
  - [ ] Database connection (GORM)
  - [ ] Basic endpoints: POST /vms, GET /vms
- [ ] Build agent skeleton
  - [ ] Connect to Libvirt
  - [ ] Register with API
  - [ ] Send heartbeat every 30s
- [ ] Test: Agent successfully reports resources to API

**Deliverable**: API can track 2 PCs and their resources.

---

### Phase 2: VM Creation (Week 3-4)

**Goal**: Create VMs from CLI.

**Tasks:**

- [ ] Implement scheduler in API
  - [ ] Bin-packing algorithm
  - [ ] Resource reservation
- [ ] Implement VM creation in agent
  - [ ] Download base images
  - [ ] Create VM via Libvirt
  - [ ] Wait for IP assignment
- [ ] Build CLI
  - [ ] `ghost create` command
  - [ ] `ghost list` command
  - [ ] API client library
- [ ] Test: End-to-end VM creation

**Deliverable**: `ghost create test-vm` works end-to-end.

---

### Phase 3: VM Management (Week 5-6)

**Goal**: Full VM lifecycle.

**Tasks:**

- [ ] Agent: Implement start/stop/delete
- [ ] CLI: `ghost ssh` command
- [ ] CLI: `ghost delete` command
- [ ] API: Track VM state changes
- [ ] Test: Create → SSH → Delete workflow

**Deliverable**: Complete VM lifecycle management.

---

### Phase 4: Production Features (Week 7-8)

**Goal**: Make it reliable and observable.

**Tasks:**

- [ ] Add Prometheus metrics
  - [ ] API: request rate, error rate
  - [ ] Agent: resource usage, VM count
- [ ] Add structured logging (JSON logs)
- [ ] Error handling and retries
- [ ] Agent auto-restart (systemd)
- [ ] Database backups (daily)
- [ ] Write documentation

**Deliverable**: Production-ready system.

---

### Phase 5: Scale Testing (Week 9-10)

**Goal**: Test with 5+ PCs, 50+ VMs.

**Tasks:**

- [ ] Add 3 more PCs to cluster
- [ ] Create 50 VMs
- [ ] Monitor performance
- [ ] Optimize slow queries
- [ ] Load test API
- [ ] Fix bugs

**Deliverable**: Proven scalability.

---

## 🔐 Security Architecture

### Authentication

**API Authentication (CLI → API):**

```
1. User runs: ghost login
2. CLI prompts for credentials
3. API generates JWT token (expires in 90 days)
4. CLI stores token in ~/.ghost/credentials
5. All subsequent requests include: Authorization: Bearer <token>
```

**Agent Authentication (API → Agent):**

```
1. Each agent has TLS certificate signed by your CA
2. API only accepts connections from trusted certificates (mTLS)
3. Agent presents certificate on every gRPC call
```

### Network Security

**Headscale ACLs:**

```json
{
  "acls": [
    {
      "action": "accept",
      "src": ["tag:cli"],
      "dst": ["tag:api:8080"]
    },
    {
      "action": "accept",
      "src": ["tag:api"],
      "dst": ["tag:agent:9090"]
    },
    {
      "action": "accept",
      "src": ["tag:cli"],
      "dst": ["tag:vm:22"]
    }
  ],
  "tagOwners": {
    "tag:cli": ["user@ghost.local"],
    "tag:api": ["autogroup:admin"],
    "tag:agent": ["autogroup:admin"]
  }
}
```

**Firewall Rules (iptables on each PC):**

```bash
# Allow Headscale VPN
sudo iptables -A INPUT -i tailscale0 -j ACCEPT

# Allow localhost
sudo iptables -A INPUT -i lo -j ACCEPT

# Allow established connections
sudo iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Drop everything else
sudo iptables -A INPUT -j DROP
```

### VM Security

**SSH Access:**

- Password authentication disabled after first boot
- SSH keys injected via cloud-init
- Only accessible via Headscale network

---

## 📊 Monitoring & Operations

### Metrics Collection

**Prometheus Metrics:**

```
# API Metrics
ghost_api_requests_total{method, path, status}
ghost_api_request_duration_seconds{method, path}
ghost_vms_total{status}
ghost_hosts_total{status}

# Agent Metrics
ghost_agent_heartbeat_success_total
ghost_agent_cpu_total
ghost_agent_cpu_available
ghost_agent_ram_gb_total
ghost_agent_ram_gb_available
ghost_agent_vms_total

# VM Metrics
ghost_vm_cpu_usage_percent{vm, host}
ghost_vm_ram_usage_gb{vm, host}
ghost_vm_disk_io_bytes_total{vm, host, direction}
```

**Grafana Dashboards:**

1. **Cluster Overview:**

   - Total VMs (running, stopped)
   - Total hosts (online, offline)
   - Resource utilization (CPU, RAM, disk)
   - API request rate

2. **Per-Host View:**

   - Resource usage over time
   - VMs on this host
   - Heartbeat status

3. **Per-VM View:**
   - CPU usage
   - RAM usage
   - Disk I/O
   - Network I/O

### Logging

**Structured Logs (JSON):**

```json
{
  "timestamp": "2025-12-03T23:00:00Z",
  "level": "info",
  "component": "api",
  "message": "VM created",
  "vm_name": "web-1",
  "host": "gaming-pc",
  "duration_ms": 45000
}
```

**Centralized Logging:**

- All components send logs to Loki
- Query logs via Grafana
- Set up alerts for errors

---

## 🎯 Success Criteria

### MVP (Minimum Viable Product)

- ✅ Create VM from CLI
- ✅ VM automatically placed on PC with resources
- ✅ SSH to VM
- ✅ Delete VM
- ✅ List all VMs

### Production Ready

- ✅ All MVP features
- ✅ Monitoring (Prometheus + Grafana)
- ✅ Centralized logging
- ✅ Auto-recovery (agents restart on failure)
- ✅ Database backups
- ✅ Complete documentation

### Advanced Features (Future)

- ⬜ VM migration (move VM between PCs)
- ⬜ Load balancing (distribute VMs evenly)
- ⬜ VM snapshots (backup/restore)
- ⬜ Auto-scaling (create VMs based on load)
- ⬜ Web UI (in addition to CLI)

---

## 📚 Next Steps

### 1. Set up Headscale (1-2 hours)

- Install on control PC
- Connect all PCs
- Verify connectivity

### 2. Build API skeleton (1 day)

- HTTP server
- Database connection
- Health check endpoint

### 3. Build Agent skeleton (1 day)

- Connect to API
- Send heartbeat
- Report resources

### 4. Implement VM creation (2-3 days)

- Scheduler logic
- Agent creates VM via Libvirt
- End-to-end test

### 5. Build CLI (1 day)

- Parse commands
- Call API
- Display results

**Total MVP time: 1-2 weeks**

---

**This is your cloud platform. Build it step by step. Start simple, add features as needed. Good luck! 🚀**
