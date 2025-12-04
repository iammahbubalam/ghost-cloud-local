# VM Creation Technical Guide

> **How Ghost Cloud API Launches VMs on Remote PCs**

This document provides a deep technical dive into the VM creation process, showing exactly how the Ghost API communicates with remote agents to launch VMs across your distributed cloud.

---

## 📊 Visual Overview

### Complete VM Creation Flow

![VM Creation Flow](images/vm_creation_flow.png)

*Complete 9-step flow from user command to running VM, showing CLI → API → Scheduler → Agent → Libvirt → VM creation and response back to user.*

---

### gRPC Communication Architecture

![gRPC Communication](images/grpc_communication.png)

*Detailed view of gRPC communication between Ghost API and Ghost Agent over Headscale VPN, including security mechanisms (mTLS/JWT) and agent registration flow.*

---

### Agent-Libvirt Interaction

![Agent Libvirt Interaction](images/agent_libvirt_interaction.png)

*Step-by-step process of how the Ghost Agent uses Libvirt to create a KVM virtual machine, from downloading cloud images to assigning IP addresses.*

---

## 🔄 Complete Flow Breakdown

### Step 1: User Command

```bash
ghost create web-1 --flavor medium
```

**What happens:**
- User executes CLI command
- CLI parses arguments
- Prepares REST API request

---

### Step 2: CLI → API (REST)

```http
POST https://100.64.0.1:8080/api/v1/vms
Content-Type: application/json

{
  "name": "web-1",
  "flavor": "medium",
  "template": "ubuntu"
}
```

**Code (CLI side):**

```go
// cmd/ghost-cli/commands/create.go
func createVM(name, flavor string) error {
    req := &CreateVMRequest{
        Name:     name,
        Flavor:   flavor,
        Template: "ubuntu",
    }
    
    resp, err := http.Post(
        apiURL + "/api/v1/vms",
        "application/json",
        jsonBody(req),
    )
    
    // Handle response...
}
```

---

### Step 3: API Scheduler

**What happens:**
1. API receives request
2. Scheduler queries database for available hosts
3. Applies scheduling algorithm (bin-packing)
4. Selects best host

**Code (API side):**

```go
// internal/scheduler/scheduler.go
func (s *Scheduler) SelectHost(flavor Flavor) (*models.Host, error) {
    // 1. Query database for hosts with enough resources
    var hosts []models.Host
    s.db.Where("available_cpu >= ? AND available_ram_gb >= ? AND status = ?",
        flavor.CPU, flavor.RAM, "online").Find(&hosts)
    
    if len(hosts) == 0 {
        return nil, errors.New("no available hosts")
    }
    
    // 2. Apply bin-packing algorithm (prefer fuller hosts)
    sort.Slice(hosts, func(i, j int) bool {
        utilizationI := float64(hosts[i].TotalCPU - hosts[i].AvailableCPU) / float64(hosts[i].TotalCPU)
        utilizationJ := float64(hosts[j].TotalCPU - hosts[j].AvailableCPU) / float64(hosts[j].TotalCPU)
        return utilizationI > utilizationJ
    })
    
    // 3. Return host with highest utilization
    return &hosts[0], nil
}
```

**Database Query:**

```sql
SELECT * FROM hosts 
WHERE available_cpu >= 4 
  AND available_ram_gb >= 8 
  AND available_disk_gb >= 80
  AND status = 'online'
ORDER BY (total_cpu - available_cpu) DESC
LIMIT 1;

-- Result: johns-laptop (100.64.0.10)
```

---

### Step 4: API → Agent (gRPC)

**What happens:**
1. API establishes gRPC connection to selected agent
2. Connection goes through Headscale VPN (encrypted)
3. API calls `CreateVM` RPC method

**Code (API side):**

```go
// cmd/ghost-api/handlers/vm_handler.go
func (h *VMHandler) CreateVM(w http.ResponseWriter, r *http.Request) {
    // ... parse request, run scheduler ...
    
    // Connect to agent via gRPC
    conn, err := grpc.Dial(
        host.HeadscaleIP + ":9090",  // e.g., "100.64.0.10:9090"
        grpc.WithTransportCredentials(h.tlsCredentials),
    )
    if err != nil {
        http.Error(w, "Failed to connect to agent", 500)
        return
    }
    defer conn.Close()
    
    // Create gRPC client
    client := agentpb.NewAgentServiceClient(conn)
    
    // Call CreateVM RPC
    ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
    defer cancel()
    
    resp, err := client.CreateVM(ctx, &agentpb.CreateVMRequest{
        Name:     req.Name,
        Vcpu:     flavor.CPU,
        RamGb:    flavor.RAM,
        DiskGb:   flavor.Disk,
        Template: req.Template,
    })
    
    if err != nil {
        http.Error(w, "Failed to create VM: " + err.Error(), 500)
        return
    }
    
    // ... continue with database update ...
}
```

**gRPC Protocol Definition:**

```protobuf
// pkg/agentpb/agent.proto
syntax = "proto3";

package agentpb;

service AgentService {
  rpc CreateVM(CreateVMRequest) returns (CreateVMResponse);
  rpc DeleteVM(DeleteVMRequest) returns (DeleteVMResponse);
  rpc StartVM(StartVMRequest) returns (StartVMResponse);
  rpc StopVM(StopVMRequest) returns (StopVMResponse);
  rpc GetVMStatus(GetVMStatusRequest) returns (GetVMStatusResponse);
}

message CreateVMRequest {
  string name = 1;
  int32 vcpu = 2;
  int32 ram_gb = 3;
  int32 disk_gb = 4;
  string template = 5;
}

message CreateVMResponse {
  string vm_id = 1;
  string ip_address = 2;
  string status = 3;
  string error = 4;
}
```

**Network Path:**

```
API (100.64.0.1) 
    ↓
Tailscale daemon (encrypts packet)
    ↓
Headscale VPN tunnel (100.64.0.0/10)
    ↓
Tailscale daemon on johns-laptop (decrypts packet)
    ↓
Agent gRPC server (100.64.0.10:9090)
```

---

### Step 5: Agent Creates VM

**What happens:**
1. Agent receives gRPC request
2. Downloads Ubuntu cloud image (if not cached)
3. Creates VM disk using copy-on-write
4. Generates cloud-init configuration
5. Defines VM in Libvirt
6. Starts VM
7. Waits for IP address assignment

**Code (Agent side):**

```go
// cmd/ghost-agent/server/vm_service.go
package server

import (
    "context"
    "fmt"
    "os/exec"
    "time"
    
    "github.com/you/ghost-cloud/pkg/agentpb"
    "libvirt.org/go/libvirt"
)

type VMService struct {
    libvirtConn *libvirt.Connect
    imageCache  string
}

func (s *VMService) CreateVM(ctx context.Context, req *agentpb.CreateVMRequest) (*agentpb.CreateVMResponse, error) {
    // 1. Download cloud image (if not cached)
    baseImagePath, err := s.ensureCloudImage(req.Template)
    if err != nil {
        return nil, fmt.Errorf("failed to get cloud image: %w", err)
    }
    
    // 2. Create VM disk (copy-on-write from base image)
    diskPath := fmt.Sprintf("/var/lib/libvirt/images/%s.qcow2", req.Name)
    cmd := exec.Command("qemu-img", "create", 
        "-f", "qcow2",
        "-F", "qcow2",
        "-b", baseImagePath,
        diskPath,
        fmt.Sprintf("%dG", req.DiskGb),
    )
    if err := cmd.Run(); err != nil {
        return nil, fmt.Errorf("failed to create disk: %w", err)
    }
    
    // 3. Generate cloud-init config
    cloudInitISO, err := s.generateCloudInit(req.Name)
    if err != nil {
        return nil, fmt.Errorf("failed to generate cloud-init: %w", err)
    }
    
    // 4. Generate Libvirt XML
    vmXML := s.generateVMXML(req.Name, req.Vcpu, req.RamGb, diskPath, cloudInitISO)
    
    // 5. Define VM in Libvirt
    domain, err := s.libvirtConn.DomainDefineXML(vmXML)
    if err != nil {
        return nil, fmt.Errorf("failed to define VM: %w", err)
    }
    
    // 6. Start VM
    if err := domain.Create(); err != nil {
        return nil, fmt.Errorf("failed to start VM: %w", err)
    }
    
    // 7. Wait for IP address (up to 2 minutes)
    ipAddress, err := s.waitForIP(domain, 2*time.Minute)
    if err != nil {
        return nil, fmt.Errorf("failed to get IP: %w", err)
    }
    
    // 8. Return response
    return &agentpb.CreateVMResponse{
        VmId:      req.Name,
        IpAddress: ipAddress,
        Status:    "running",
    }, nil
}

func (s *VMService) ensureCloudImage(template string) (string, error) {
    imagePath := fmt.Sprintf("%s/base-%s.qcow2", s.imageCache, template)
    
    // Check if already cached
    if _, err := os.Stat(imagePath); err == nil {
        return imagePath, nil
    }
    
    // Download image
    imageURL := fmt.Sprintf("https://cloud-images.ubuntu.com/releases/22.04/release/ubuntu-22.04-server-cloudimg-amd64.qcow2")
    cmd := exec.Command("wget", "-O", imagePath, imageURL)
    if err := cmd.Run(); err != nil {
        return "", err
    }
    
    return imagePath, nil
}

func (s *VMService) generateCloudInit(vmName string) (string, error) {
    cloudInitYAML := fmt.Sprintf(`#cloud-config
hostname: %s
users:
  - name: ubuntu
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - %s
`, vmName, s.getSSHPublicKey())
    
    // Write cloud-init config
    configPath := fmt.Sprintf("/tmp/%s-cloud-init.yaml", vmName)
    os.WriteFile(configPath, []byte(cloudInitYAML), 0644)
    
    // Create ISO
    isoPath := fmt.Sprintf("/var/lib/libvirt/cloud-init/%s-cloud-init.iso", vmName)
    cmd := exec.Command("cloud-localds", isoPath, configPath)
    if err := cmd.Run(); err != nil {
        return "", err
    }
    
    return isoPath, nil
}

func (s *VMService) generateVMXML(name string, vcpu, ramGb int32, diskPath, cloudInitISO string) string {
    return fmt.Sprintf(`
<domain type='kvm'>
  <name>%s</name>
  <memory unit='GiB'>%d</memory>
  <vcpu>%d</vcpu>
  <os>
    <type arch='x86_64'>hvm</type>
    <boot dev='hd'/>
  </os>
  <features>
    <acpi/>
    <apic/>
  </features>
  <cpu mode='host-passthrough'/>
  <devices>
    <disk type='file' device='disk'>
      <driver name='qemu' type='qcow2'/>
      <source file='%s'/>
      <target dev='vda' bus='virtio'/>
    </disk>
    <disk type='file' device='cdrom'>
      <source file='%s'/>
      <target dev='sda' bus='sata'/>
      <readonly/>
    </disk>
    <interface type='network'>
      <source network='default'/>
      <model type='virtio'/>
    </interface>
    <serial type='pty'>
      <target port='0'/>
    </serial>
    <console type='pty'>
      <target type='serial' port='0'/>
    </console>
    <graphics type='vnc' port='-1' autoport='yes'/>
  </devices>
</domain>
`, name, ramGb, vcpu, diskPath, cloudInitISO)
}

func (s *VMService) waitForIP(domain *libvirt.Domain, timeout time.Duration) (string, error) {
    deadline := time.Now().Add(timeout)
    
    for time.Now().Before(deadline) {
        // Query domain for network interfaces
        ifaces, err := domain.ListAllInterfaceAddresses(
            libvirt.DOMAIN_INTERFACE_ADDRESSES_SRC_LEASE,
        )
        
        if err == nil && len(ifaces) > 0 && len(ifaces[0].Addrs) > 0 {
            return ifaces[0].Addrs[0].Addr, nil
        }
        
        time.Sleep(1 * time.Second)
    }
    
    return "", fmt.Errorf("timeout waiting for IP address")
}
```

**File System Operations:**

```bash
# 1. Download base image (first time only)
/var/lib/libvirt/images/base-ubuntu-22.04.qcow2  (2.5 GB)

# 2. Create VM disk (copy-on-write, initially ~200KB)
/var/lib/libvirt/images/web-1.qcow2  (80 GB virtual, ~200KB actual)

# 3. Create cloud-init ISO
/var/lib/libvirt/cloud-init/web-1-cloud-init.iso  (~1 MB)
```

---

### Step 6: Agent → API (gRPC Response)

**What happens:**
1. Agent completes VM creation
2. Agent sends gRPC response back to API
3. Response includes VM ID, IP address, status

**gRPC Response:**

```protobuf
CreateVMResponse {
  vm_id: "web-1"
  ip_address: "100.64.1.15"
  status: "running"
}
```

**Network Path (return):**

```
Agent (100.64.0.10:9090)
    ↓
Tailscale daemon (encrypts response)
    ↓
Headscale VPN tunnel
    ↓
Tailscale daemon on control PC (decrypts response)
    ↓
API (100.64.0.1:8080)
```

---

### Step 7: API Updates Database

**What happens:**
1. API receives successful response from agent
2. API updates VM record in database
3. API updates host resource availability

**Code (API side):**

```go
// cmd/ghost-api/handlers/vm_handler.go (continued)

// Create VM record in database
vm := &models.VM{
    ID:        uuid.New(),
    Name:      req.Name,
    HostID:    host.ID,
    IPAddress: resp.IpAddress,
    VCPU:      flavor.CPU,
    RAMGb:     flavor.RAM,
    DiskGb:    flavor.Disk,
    Status:    "running",
    CreatedAt: time.Now(),
}

if err := h.db.Create(vm).Error; err != nil {
    http.Error(w, "Failed to save VM", 500)
    return
}

// Update host resources
host.AvailableCPU -= flavor.CPU
host.AvailableRAM -= flavor.RAM
host.AvailableDisk -= flavor.Disk

if err := h.db.Save(host).Error; err != nil {
    http.Error(w, "Failed to update host", 500)
    return
}
```

**SQL Queries:**

```sql
-- Insert VM record
INSERT INTO vms (id, name, host_id, ip_address, vcpu, ram_gb, disk_gb, status, created_at)
VALUES ('uuid-abc-123', 'web-1', 'host-uuid-456', '100.64.1.15', 4, 8, 80, 'running', NOW());

-- Update host resources
UPDATE hosts 
SET available_cpu = available_cpu - 4,
    available_ram_gb = available_ram_gb - 8,
    available_disk_gb = available_disk_gb - 80
WHERE id = 'host-uuid-456';
```

---

### Step 8: API → CLI (REST Response)

**What happens:**
1. API sends HTTP response to CLI
2. Response includes VM details

**HTTP Response:**

```http
HTTP/1.1 200 OK
Content-Type: application/json

{
  "id": "uuid-abc-123",
  "name": "web-1",
  "host": "johns-laptop",
  "ip_address": "100.64.1.15",
  "vcpu": 4,
  "ram_gb": 8,
  "disk_gb": 80,
  "status": "running",
  "created_at": "2024-12-04T21:55:00Z"
}
```

---

### Step 9: CLI Displays Result

**What happens:**
1. CLI receives response
2. CLI formats output for user
3. User sees success message

**Code (CLI side):**

```go
// cmd/ghost-cli/commands/create.go (continued)

var vm VMResponse
json.NewDecoder(resp.Body).Decode(&vm)

// Display success message
fmt.Printf("✅ VM '%s' created on %s\n", vm.Name, vm.Host)
fmt.Printf("   IP: %s\n", vm.IPAddress)
fmt.Printf("   Resources: %d CPU, %d GB RAM, %d GB Disk\n", 
    vm.VCPU, vm.RAMGb, vm.DiskGb)
fmt.Printf("   Status: %s\n", vm.Status)
```

**Terminal Output:**

```
✅ VM 'web-1' created on johns-laptop
   IP: 100.64.1.15
   Resources: 4 CPU, 8 GB RAM, 80 GB Disk
   Status: running
```

---

## 🔐 Security Mechanisms

### Option 1: mTLS (Mutual TLS)

**Setup:**

```bash
# Generate CA certificate
openssl genrsa -out ca.key 4096
openssl req -new -x509 -key ca.key -out ca.crt -days 3650

# Generate API certificate
openssl genrsa -out api.key 4096
openssl req -new -key api.key -out api.csr
openssl x509 -req -in api.csr -CA ca.crt -CAkey ca.key -out api.crt

# Generate Agent certificate
openssl genrsa -out agent.key 4096
openssl req -new -key agent.key -out agent.csr
openssl x509 -req -in agent.csr -CA ca.crt -CAkey ca.key -out agent.crt
```

**API Configuration:**

```go
// Load TLS credentials
creds, err := credentials.NewClientTLSFromFile(
    "/etc/ghost/certs/ca.crt",
    "agent.ghost.local",
)

// Dial with TLS
conn, err := grpc.Dial(
    host.HeadscaleIP + ":9090",
    grpc.WithTransportCredentials(creds),
)
```

**Agent Configuration:**

```go
// Load server certificate
creds, err := credentials.NewServerTLSFromFile(
    "/etc/ghost/certs/agent.crt",
    "/etc/ghost/certs/agent.key",
)

// Start gRPC server with TLS
server := grpc.NewServer(grpc.Creds(creds))
agentpb.RegisterAgentServiceServer(server, &VMService{})
server.Serve(listener)
```

### Option 2: JWT Token Authentication

**API Generates Token:**

```go
import "github.com/golang-jwt/jwt/v5"

func (h *VMHandler) generateToken(hostID string) (string, error) {
    token := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
        "host_id": hostID,
        "exp":     time.Now().Add(5 * time.Minute).Unix(),
        "iat":     time.Now().Unix(),
    })
    
    return token.SignedString([]byte(h.jwtSecret))
}

// Add token to gRPC metadata
md := metadata.Pairs("authorization", "Bearer " + token)
ctx := metadata.NewOutgoingContext(context.Background(), md)

resp, err := client.CreateVM(ctx, req)
```

**Agent Validates Token:**

```go
func (s *VMService) CreateVM(ctx context.Context, req *agentpb.CreateVMRequest) (*agentpb.CreateVMResponse, error) {
    // Extract token from metadata
    md, ok := metadata.FromIncomingContext(ctx)
    if !ok {
        return nil, status.Error(codes.Unauthenticated, "Missing metadata")
    }
    
    authHeader := md["authorization"]
    if len(authHeader) == 0 {
        return nil, status.Error(codes.Unauthenticated, "Missing token")
    }
    
    tokenString := strings.TrimPrefix(authHeader[0], "Bearer ")
    
    // Validate JWT
    token, err := jwt.Parse(tokenString, func(token *jwt.Token) (interface{}, error) {
        return []byte(s.jwtSecret), nil
    })
    
    if err != nil || !token.Valid {
        return nil, status.Error(codes.Unauthenticated, "Invalid token")
    }
    
    // Proceed with VM creation
    // ...
}
```

---

## 📡 Agent Registration Flow

### When Agent Starts

```go
// cmd/ghost-agent/main.go
func main() {
    // 1. Load configuration
    config := loadConfig("/etc/ghost/agent.yaml")
    
    // 2. Get Headscale IP
    headscaleIP := getHeadscaleIP()  // e.g., "100.64.0.10"
    
    // 3. Connect to API
    conn, err := grpc.Dial(
        config.APIURL,
        grpc.WithTransportCredentials(tlsCreds),
    )
    if err != nil {
        log.Fatal("Failed to connect to API:", err)
    }
    defer conn.Close()
    
    client := apipb.NewAPIServiceClient(conn)
    
    // 4. Register with API
    resp, err := client.RegisterHost(context.Background(), &apipb.RegisterHostRequest{
        Name:         config.Name,
        HeadscaleIP:  headscaleIP,
        TotalCPU:     runtime.NumCPU(),
        TotalRAM:     getTotalRAM(),
        TotalDisk:    getTotalDisk(),
    })
    
    if err != nil {
        log.Fatal("Failed to register:", err)
    }
    
    hostID := resp.HostId
    log.Printf("Registered with API, host ID: %s", hostID)
    
    // 5. Start gRPC server for receiving VM commands
    go startGRPCServer(":9090")
    
    // 6. Start heartbeat loop
    ticker := time.NewTicker(30 * time.Second)
    for range ticker.C {
        _, err := client.Heartbeat(context.Background(), &apipb.HeartbeatRequest{
            HostId:        hostID,
            AvailableCPU:  getAvailableCPU(),
            AvailableRAM:  getAvailableRAM(),
            AvailableDisk: getAvailableDisk(),
        })
        
        if err != nil {
            log.Printf("Heartbeat failed: %v", err)
        }
    }
}
```

### API Handles Registration

```go
// cmd/ghost-api/handlers/host_handler.go
func (h *HostHandler) RegisterHost(ctx context.Context, req *apipb.RegisterHostRequest) (*apipb.RegisterHostResponse, error) {
    // Create host record
    host := &models.Host{
        ID:            uuid.New(),
        Name:          req.Name,
        HeadscaleIP:   req.HeadscaleIP,
        TotalCPU:      req.TotalCPU,
        AvailableCPU:  req.TotalCPU,
        TotalRAM:      req.TotalRAM,
        AvailableRAM:  req.TotalRAM,
        TotalDisk:     req.TotalDisk,
        AvailableDisk: req.TotalDisk,
        Status:        "online",
        LastHeartbeat: time.Now(),
    }
    
    if err := h.db.Create(host).Error; err != nil {
        return nil, status.Error(codes.Internal, "Failed to register host")
    }
    
    return &apipb.RegisterHostResponse{
        HostId: host.ID.String(),
    }, nil
}
```

---

## 🎯 Summary

### Key Technologies

| Technology | Purpose | Port |
|------------|---------|------|
| **gRPC** | RPC between API and Agents | 9090 |
| **Headscale VPN** | Secure networking | N/A |
| **Libvirt** | VM management | N/A |
| **PostgreSQL** | State storage | 5432 |
| **REST API** | CLI ↔ API communication | 8080 |

### Communication Flow

```
User → CLI → API → Scheduler → Agent → Libvirt → KVM → VM
                ↓                  ↓
           PostgreSQL         Headscale VPN
```

### Timing

| Step | Duration | Notes |
|------|----------|-------|
| CLI → API | ~10ms | Local network |
| Scheduler | ~50ms | Database query |
| API → Agent | ~20ms | gRPC over VPN |
| Download Image | ~0s | Cached after first time |
| Create Disk | ~1s | Copy-on-write is fast |
| Start VM | ~30s | VM boot time |
| Wait for IP | ~10s | DHCP assignment |
| **Total** | **~60s** | First VM, ~40s after |

### The Magic

**No SSH required!**  
**No public IPs needed!**  
**No firewall configuration!**  
**No NAT traversal!**

Everything works through **Headscale VPN** using **gRPC**. The API simply calls a function on the remote agent as if it were local! 🚀

---

## 🔧 Implementation Checklist

- [ ] Set up gRPC protocol definitions (`.proto` files)
- [ ] Implement API scheduler
- [ ] Implement API gRPC client
- [ ] Implement Agent gRPC server
- [ ] Implement Agent Libvirt integration
- [ ] Set up TLS certificates (mTLS)
- [ ] Implement agent registration
- [ ] Implement heartbeat mechanism
- [ ] Add error handling and retries
- [ ] Add logging and monitoring
- [ ] Test VM creation flow end-to-end

---

**This is how Ghost Cloud creates VMs across your distributed infrastructure!** 🎉
