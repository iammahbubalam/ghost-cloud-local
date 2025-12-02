# Networking Guide

Understanding Ghost Cloud networking.

## Architecture

Ghost Cloud uses a **NAT (Network Address Translation)** network provided by libvirt.

- **Network Name:** `default`
- **Subnet:** `192.168.122.0/24`
- **Gateway:** `192.168.122.1` (The host machine)
- **DHCP Range:** `192.168.122.2` - `192.168.122.254`

## Connectivity

### VM -> Internet

VMs have outbound internet access via the host's connection (NAT). They can download packages, clone git repos, etc.

### Host -> VM

The host can access VMs using their private IP (`192.168.122.x`).
Use `./ghost list` to see assigned IPs.

### VM -> VM

VMs can communicate with each other on the `192.168.122.0/24` network.
_Note: DNS resolution between VMs is not configured by default. Use IP addresses._

### Internet -> VM (Port Forwarding)

To expose a VM service (e.g., web server) to the outside world, you must set up port forwarding on the host.

**Example: Forward Host port 8080 to VM port 80**

```bash
iptables -t nat -A PREROUTING -p tcp --dport 8080 -j DNAT --to-destination <VM_IP>:80
iptables -A FORWARD -p tcp -d <VM_IP> --dport 80 -m state --state NEW,ESTABLISHED,RELATED -j ACCEPT
```
