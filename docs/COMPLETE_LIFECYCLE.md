# Ghost Cloud Platform - Complete End-to-End Lifecycle

> **A complete walkthrough from zero to running community projects on your distributed cloud platform.**

This document walks you through the entire journey of building and operating Ghost Cloud, from initial setup to hosting community projects.

---

## 📖 Table of Contents

1. [Phase 1: Building Your Infrastructure](#phase-1-building-your-infrastructure)
2. [Phase 2: Onboarding Compute PCs](#phase-2-onboarding-compute-pcs)
3. [Phase 3: Setting Up K3s](#phase-3-setting-up-k3s-for-community-projects)
4. [Phase 4: Community Member Deploys Project](#phase-4-community-member-deploys-project)
5. [Phase 5: Scaling with More Projects](#phase-5-more-community-projects)
6. [Complete Data Flow Example](#complete-data-flow-example)
7. [Resource Tracking](#resource-tracking)
8. [Summary](#summary-the-complete-picture)

---

## 📊 Visual Overview

### Complete Lifecycle Flowchart

![Ghost Cloud Complete Lifecycle](images/ghost_cloud_lifecycle.png)

*End-to-end journey from infrastructure setup (Week 1) to running community projects (Week 4+), showing all 5 phases and data flow.*

---

### Request Flow Sequence Diagram

![Ghost Cloud Request Flow](images/ghost_cloud_request_flow.png)

*Detailed sequence diagram showing a complete HTTP request journey through the platform - from user's browser through Headscale VPN, K3s LoadBalancer, application pod, to PostgreSQL database and back. Total round trip: 40ms.*

---

## Phase 1: Building Your Infrastructure

**Timeline:** Week 1-2  
**Goal:** Set up control plane and core components

### Step 1: Set Up Control PC

**What you do:**

```bash
# On your main PC (will be control plane)
# Install Headscale (VPN server)
wget https://github.com/juanfont/headscale/releases/download/v0.22.3/headscale_0.22.3_linux_amd64
sudo mv headscale /usr/local/bin/
sudo mkdir -p /etc/headscale

# Configure Headscale
cat > /etc/headscale/config.yaml <<EOF
server_url: https://your-public-ip:8080
listen_addr: 0.0.0.0:8080
ip_prefixes:
  - 100.64.0.0/10
EOF

# Start Headscale
sudo headscale serve &

# Install PostgreSQL (for Ghost API database)
sudo apt install postgresql-15

# Create database
sudo -u postgres createdb ghost_cloud
```

**What you have now:**

- ✅ Headscale VPN server running (your private network backbone)
- ✅ PostgreSQL database ready
- ✅ Control PC IP: 100.64.0.1 (on Headscale network)

---

### Step 2: Build Ghost Cloud Components

**What you do:**

```bash
# Clone your Ghost Cloud repository
git clone https://github.com/you/ghost-cloud.git
cd ghost-cloud

# Build Ghost API (control plane)
cd cmd/ghost-api
go build -o ghost-api

# Build Ghost Agent (runs on compute PCs)
cd ../ghost-agent
go build -o ghost-agent

# Build Ghost CLI (your command-line tool)
cd ../ghost-cli
go build -o ghost

# Install CLI globally
sudo mv ghost /usr/local/bin/
```

**What you have now:**

- ✅ `ghost-api` binary (control plane)
- ✅ `ghost-agent` binary (for compute PCs)
- ✅ `ghost` CLI (your interface)

---

### Step 3: Start Ghost API

**What you do:**

```bash
# Create config
cat > /etc/ghost/api.yaml <<EOF
api:
  listen_addr: "0.0.0.0:8080"
  database_url: "postgres://localhost:5432/ghost_cloud"

headscale:
  network: "100.64.0.0/10"

scheduler:
  algorithm: "bin-packing"  # Fill up PCs efficiently
EOF

# Start Ghost API
./ghost-api --config /etc/ghost/api.yaml &

# API is now listening on 100.64.0.1:8080
```

**What you have now:**

- ✅ Ghost API running and ready to manage VMs
- ✅ Database initialized with tables (hosts, vms, subnets, projects)

---

## Phase 2: Onboarding Compute PCs

**Timeline:** Week 2  
**Goal:** Add distributed PCs to your cloud

### Step 4: Add Friend's PC to Your Cloud

**Your friend (John) wants to contribute his idle PC:**

```bash
# On John's PC, run your installer
curl -fsSL https://your-server.com/install.sh | sudo bash

# Installer prompts:
# Enter PC name: johns-laptop
# Enter Headscale URL: https://your-public-ip:8080
# Enter API URL: https://100.64.0.1:8080
# Reserved CPU: 2 (John keeps 2 cores for himself)
# Reserved RAM: 4 (John keeps 4GB for himself)
```

**What the installer does:**

1. Installs KVM/Libvirt
2. Installs Tailscale, connects to your Headscale
3. Installs Ghost Agent
4. Configures resource limits
5. Starts agent as systemd service

**On your control PC, you approve:**

```bash
# See pending connection
headscale nodes list
# ID | Name          | User | IP           | Status
# 2  | johns-laptop  | -    | -            | pending

# Approve it
headscale nodes register --user ghost-cloud --key <key>

# Verify
headscale nodes list
# ID | Name          | User        | IP          | Status
# 2  | johns-laptop  | ghost-cloud | 100.64.0.10 | online

# Ping John's PC through VPN
ping 100.64.0.10
# PING 100.64.0.10: 64 bytes from 100.64.0.10: icmp_seq=1 ttl=64 time=12.3 ms
```

**What happens automatically:**

1. Ghost Agent on John's PC connects to Ghost API
2. Agent registers: "I'm johns-laptop, I have 6 CPU, 12GB RAM available"
3. API stores in database:
   ```sql
   INSERT INTO hosts (name, headscale_ip, total_cpu, available_cpu, ...)
   VALUES ('johns-laptop', '100.64.0.10', 8, 6, ...);
   ```
4. Agent sends heartbeat every 30 seconds with updated resources

**What you have now:**

- ✅ Your control PC (100.64.0.1)
- ✅ John's laptop (100.64.0.10) - 6 CPU, 12GB RAM available
- ✅ All connected via Headscale VPN

---

### Step 5: Add More PCs

**Repeat for more friends/family:**

```bash
# Sarah's gaming PC
curl -fsSL https://your-server.com/install.sh | sudo bash
# Gets IP: 100.64.0.11, offers 14 CPU, 48GB RAM

# Office old server
curl -fsSL https://your-server.com/install.sh | sudo bash
# Gets IP: 100.64.0.12, offers 8 CPU, 16GB RAM
```

**Check your cloud:**

```bash
ghost list-hosts

# NAME           IP            CPU      RAM      DISK     STATUS
# control-pc     100.64.0.1    -        -        -        control
# johns-laptop   100.64.0.10   6/8      12/16    400/500  online
# sarahs-pc      100.64.0.11   14/16    48/64    800/1000 online
# office-server  100.64.0.12   8/8      16/16    200/500  online
```

**What you have now:**

- ✅ Distributed cloud with 4 PCs
- ✅ Total: 28 CPU, 76GB RAM available
- ✅ All connected, all reporting resources

---

## Phase 3: Setting Up K3s for Community Projects

**Timeline:** Week 3  
**Goal:** Create K3s cluster for containerized applications

### Step 6: Create VMs for K3s Cluster

**What you do:**

```bash
# Create 3 VMs for K3s (containerized apps)
ghost create k3s-master --flavor large --template ubuntu
# Scheduler picks: sarahs-pc (has most resources)
# VM created: 100.64.1.10

ghost create k3s-worker-1 --flavor medium --template ubuntu
# Scheduler picks: office-server
# VM created: 100.64.1.11

ghost create k3s-worker-2 --flavor medium --template ubuntu
# Scheduler picks: johns-laptop
# VM created: 100.64.1.12

# Create 2 VMs for databases
ghost create db-postgres --flavor medium --template ubuntu
# VM created: 100.64.2.10

ghost create db-mysql --flavor medium --template ubuntu
# VM created: 100.64.2.11
```

**What happens behind the scenes:**

#### 1. CLI → API Request

```
POST /api/v1/vms
{
  "name": "k3s-master",
  "flavor": "large",
  "template": "ubuntu"
}
```

#### 2. API Scheduler Decision

```
Query: Which PC has 8 CPU + 16GB RAM + 160GB disk?

Available PCs:
- johns-laptop: 6 CPU available ✗ (not enough)
- sarahs-pc: 14 CPU available ✓
- office-server: 8 CPU available ✓

Bin-packing score (prefer fuller PCs):
- sarahs-pc: 0.2 (20% utilized)
- office-server: 0.5 (50% utilized)

Decision: Use office-server (higher utilization = better packing)
```

#### 3. API → Agent Communication

```
gRPC call to Agent on office-server:
CreateVM({
  name: "k3s-master",
  vcpu: 8,
  ram_gb: 16,
  disk_gb: 160,
  template: "ubuntu"
})
```

#### 4. Agent Creates VM

```bash
# Download Ubuntu cloud image (if not cached)
wget https://cloud-images.ubuntu.com/.../ubuntu-22.04.qcow2

# Create VM disk (copy-on-write from base image)
qemu-img create -f qcow2 -F qcow2 \
  -b base-ubuntu-22.04.qcow2 \
  k3s-master.qcow2 160G

# Generate cloud-init config
cat > cloud-init.yaml <<EOF
#cloud-config
hostname: k3s-master
users:
  - name: ubuntu
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - ssh-rsa AAAA...
EOF

# Create VM in Libvirt
virsh define k3s-master.xml
virsh start k3s-master

# Wait for IP assignment (DHCP)
IP=$(virsh domifaddr k3s-master | grep ipv4 | awk '{print $4}')
# IP: 100.64.1.10
```

#### 5. Agent → API Response

```
gRPC response:
{
  "status": "success",
  "vm_id": "uuid-abc-123",
  "ip_address": "100.64.1.10"
}
```

#### 6. API Updates Database

```sql
-- Update VM record
UPDATE vms
SET status='running', ip_address='100.64.1.10'
WHERE name='k3s-master';

-- Update host resources
UPDATE hosts
SET available_cpu = available_cpu - 8,
    available_ram_gb = available_ram_gb - 16
WHERE name='office-server';
```

**What you have now:**

- ✅ 5 VMs running across your distributed cloud
- ✅ K3s subnet: 100.64.1.0/24 (3 VMs)
- ✅ Database subnet: 100.64.2.0/24 (2 VMs)

---

### Step 7: Install K3s

**What you do:**

```bash
# Run automated setup script
./setup-k3s-cluster.sh

# Script does:
# 1. SSH to k3s-master, install K3s server
# 2. Get join token
# 3. SSH to workers, install K3s agents
# 4. Download kubeconfig
# 5. Configure kubectl

# Verify
export KUBECONFIG=./k3s.yaml
kubectl get nodes

# NAME           STATUS   ROLES                  AGE
# k3s-master     Ready    control-plane,master   2m
# k3s-worker-1   Ready    <none>                 1m
# k3s-worker-2   Ready    <none>                 1m
```

**What you have now:**

- ✅ K3s cluster running on your Ghost Cloud VMs
- ✅ Ready to deploy containerized applications

---

## Phase 4: Community Member Deploys Project

**Timeline:** Week 4  
**Goal:** First community project goes live

### Step 8: Community Member Submits Project

**Alice from your community wants to deploy her portfolio website:**

```yaml
# alice-portfolio.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: alice-portfolio
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: alice-portfolio
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: app
          image: ghcr.io/alice/portfolio:latest
          ports:
            - containerPort: 3000
          env:
            - name: DATABASE_URL
              value: "postgres://100.64.2.10:5432/alice_portfolio"
            - name: NODE_ENV
              value: "production"
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: alice-portfolio
spec:
  type: LoadBalancer
  ports:
    - port: 80
      targetPort: 3000
  selector:
    app: web
```

**Alice deploys:**

```bash
kubectl apply -f alice-portfolio.yaml
```

**What happens:**

#### 1. K3s Creates Resources

```
✓ Namespace "alice-portfolio" created
✓ Deployment "web" created (2 replicas)
✓ Service "web" created (LoadBalancer)
```

#### 2. K3s Scheduler Assigns Pods

```
K3s Scheduler: "Need to run 2 pods"

Available worker nodes:
- k3s-worker-1 (on office-server): 4 CPU free
- k3s-worker-2 (on johns-laptop): 4 CPU free

Decision:
- Pod 1 → k3s-worker-1 (on office-server)
- Pod 2 → k3s-worker-2 (on johns-laptop)
```

#### 3. Pods Start

```
On k3s-worker-1:
- Pull image: ghcr.io/alice/portfolio:latest
- Create container
- Start application
- Assign pod IP: 10.42.1.5

On k3s-worker-2:
- Pull image: ghcr.io/alice/portfolio:latest
- Create container
- Start application
- Assign pod IP: 10.42.2.8
```

#### 4. Service Created

```
LoadBalancer service created:
- Cluster IP: 10.43.123.45
- External IP: 100.64.1.100
- Port: 80 → 3000
```

**Alice checks status:**

```bash
kubectl get pods -n alice-portfolio -o wide

# NAME                   READY   STATUS    NODE           IP
# web-5d7f8c9b4-abc123   1/1     Running   k3s-worker-1   10.42.1.5
# web-5d7f8c9b4-def456   1/1     Running   k3s-worker-2   10.42.2.8

kubectl get svc -n alice-portfolio

# NAME   TYPE           CLUSTER-IP      EXTERNAL-IP     PORT(S)
# web    LoadBalancer   10.43.123.45    100.64.1.100    80:30123/TCP
```

**Alice accesses her site:**

```bash
# From her laptop (connected to Headscale)
curl http://100.64.1.100
# <html>Welcome to Alice's Portfolio!</html>
```

**What you have now:**

- ✅ Alice's project running on 2 pods
- ✅ Pods distributed across johns-laptop and office-server
- ✅ Connected to database on sarahs-pc
- ✅ Accessible from anywhere on Headscale network

---

## Phase 5: More Community Projects

**Timeline:** Ongoing  
**Goal:** Scale to multiple projects

### Step 9: Bob Deploys a Python API

```bash
# Bob's project
kubectl apply -f bob-api.yaml

# K3s schedules:
# - 3 pods across available workers
# - Connects to MySQL at 100.64.2.11
# - Gets LoadBalancer IP: 100.64.1.101
```

### Step 10: Carol Deploys a Database-Heavy App

```bash
# Carol needs a dedicated VM (not containerized)
ghost create carol-app --flavor large --template ubuntu

# VM created: 100.64.3.10 (standalone subnet)
# Carol SSHs in, installs her app manually
ghost ssh carol-app
```

---

## Complete Data Flow Example

Let's trace **one complete request** from start to finish when a user visits Alice's portfolio:

### Request Journey

```
┌─────────────────────────────────────────────────────────────┐
│ 1. User's Browser                                           │
│    http://100.64.1.100                                      │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 2. Headscale VPN Network                                    │
│    Routes request through encrypted tunnel                  │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 3. K3s LoadBalancer Service (100.64.1.100)                  │
│    Picks one of 2 backend pods                             │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 4. Pod (on johns-laptop VM)                                 │
│    IP: 10.42.2.8                                            │
│    Container receives HTTP request                          │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 5. Application Code                                         │
│    Node.js app queries database                             │
│    SELECT * FROM portfolio_items                            │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 6. PostgreSQL VM (100.64.2.10 on sarahs-pc)                │
│    Executes query, returns data                             │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 7. Application Code                                         │
│    Renders HTML with data                                   │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 8. Response travels back                                    │
│    Pod → K3s → Headscale → User's Browser                   │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│ 9. User's Browser                                           │
│    ✅ Displays Alice's Portfolio                            │
└─────────────────────────────────────────────────────────────┘
```

### Physical Journey

```
User's Laptop (anywhere)
    ↓ (via Headscale VPN)
johns-laptop (John's house)
    ↓ (VM running K3s worker)
    ↓ (Pod with Alice's app)
    ↓ (database query)
sarahs-pc (Sarah's house)
    ↓ (VM running PostgreSQL)
    ↓ (returns data)
johns-laptop
    ↓ (renders response)
User's Laptop
    ✅ (displays page)
```

**All over encrypted VPN, all automatic, all transparent!**

---

## Resource Tracking

At any moment, you can see the complete state of your cloud:

### All Hosts

```bash
ghost list-hosts

# NAME           IP            CPU      RAM      DISK     VMs    STATUS
# control-pc     100.64.0.1    -        -        -        0      control
# johns-laptop   100.64.0.10   2/8      4/16     100/500  2      online
# sarahs-pc      100.64.0.11   6/16     16/64    200/1000 3      online
# office-server  100.64.0.12   2/8      4/16     100/500  2      online
```

### All VMs

```bash
ghost list

# NAME           HOST           IP            STATUS    PROJECT
# k3s-master     office-server  100.64.1.10   running   k3s-cluster
# k3s-worker-1   office-server  100.64.1.11   running   k3s-cluster
# k3s-worker-2   johns-laptop   100.64.1.12   running   k3s-cluster
# db-postgres    sarahs-pc      100.64.2.10   running   databases
# db-mysql       sarahs-pc      100.64.2.11   running   databases
# carol-app      sarahs-pc      100.64.3.10   running   standalone
```

### All K8s Pods

```bash
kubectl get pods --all-namespaces -o wide

# NAMESPACE         NAME                   NODE           IP          STATUS
# alice-portfolio   web-abc123             k3s-worker-1   10.42.1.5   Running
# alice-portfolio   web-def456             k3s-worker-2   10.42.2.8   Running
# bob-api           api-ghi789             k3s-worker-1   10.42.1.6   Running
# bob-api           api-jkl012             k3s-worker-2   10.42.2.9   Running
# bob-api           api-mno345             k3s-worker-1   10.42.1.7   Running
```

### Resource Utilization

```bash
# Database query
SELECT
  h.name,
  h.total_cpu,
  h.available_cpu,
  (h.total_cpu - h.available_cpu) as used_cpu,
  COUNT(v.id) as vm_count
FROM hosts h
LEFT JOIN vms v ON h.id = v.host_id
GROUP BY h.id;

# NAME           TOTAL  AVAILABLE  USED  VMs
# johns-laptop   8      2          6     2
# sarahs-pc      16     6          10    3
# office-server  8      2          6     2
```

---

## Summary: The Complete Picture

### What You Built

#### 1. Infrastructure Layer (Ghost Cloud)

- **Distributed VMs** across multiple PCs
- **Automatic resource discovery** via agent heartbeats
- **Intelligent scheduling** (bin-packing algorithm)
- **Private networking** (Headscale VPN)
- **Centralized management** (Ghost API + PostgreSQL)

#### 2. Platform Layer (K3s)

- **Container orchestration** for community projects
- **Multi-tenant isolation** (namespaces per project)
- **Load balancing** (K3s services)
- **Auto-healing** (K3s restarts failed pods)
- **Resource limits** (CPU/RAM quotas per namespace)

#### 3. Application Layer (Community Projects)

- **Alice's portfolio** (Node.js, 2 replicas)
- **Bob's API** (Python, 3 replicas)
- **Carol's app** (standalone VM)
- **Shared databases** (PostgreSQL, MySQL)

### The Magic

**For users:**

```bash
kubectl apply -f project.yaml
```

**Behind the scenes:**

1. Ghost Cloud manages VMs across distributed PCs
2. K3s orchestrates containers within those VMs
3. Headscale connects everything securely
4. PostgreSQL tracks all state
5. Agents report resources every 30 seconds
6. Scheduler optimizes VM placement
7. LoadBalancers route traffic
8. Everything just works!

### Key Flows

#### VM Creation Flow

```
CLI → API → Scheduler → Agent → Libvirt → VM → Database Update
```

#### App Deployment Flow

```
kubectl → K3s API → Scheduler → Kubelet → Container Runtime → Pod
```

#### Request Handling Flow

```
User → Headscale → K3s Service → Pod → Database → Response
```

#### Resource Update Flow

```
Agent → Heartbeat (every 30s) → API → Database
```

### Architecture in Numbers

**Your Cloud:**

- 4 PCs (1 control, 3 compute)
- 7 VMs total
- 3 subnets (K3s, databases, standalone)
- 28 CPU cores available
- 76 GB RAM available
- 5+ community projects running

**Network:**

- 1 Headscale VPN (100.64.0.0/10)
- 3 VM subnets (100.64.1-3.0/24)
- All encrypted, all private

**Software Stack:**

- Ghost Cloud (Go)
- K3s (Kubernetes)
- PostgreSQL (state)
- Headscale (networking)
- Libvirt/KVM (virtualization)

---

## What's Next?

### Immediate Next Steps

1. **Add more PCs**: Scale to 10+ compute nodes
2. **Deploy more projects**: Grow community
3. **Set up monitoring**: Prometheus + Grafana
4. **Implement backups**: VM snapshots, database backups
5. **Add CI/CD**: Automate deployments

### Future Enhancements

1. **VM migration**: Move VMs between PCs
2. **Auto-scaling**: Add K3s workers dynamically
3. **Web UI**: Visual dashboard for management
4. **Billing**: Track resource usage per project
5. **Multi-region**: Connect multiple Headscale networks

---

**This is your complete distributed cloud platform!** 🚀

From idle PCs to production-grade community hosting, all managed through simple commands, all connected through your private network.

**Start building today!**
