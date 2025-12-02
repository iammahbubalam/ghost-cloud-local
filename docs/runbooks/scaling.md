# Scaling Runbook

Strategies for scaling applications on Ghost Cloud.

## Vertical Scaling (Resize)

Increase the resources (CPU/RAM) of an existing VM.

### Steps:

1. **Stop the VM:**

   ```bash
   ./ghost stop web-1
   ```

2. **Update Flavor:**
   Edit `terraform/modules/instance/main.tf` or use `virt-xml` (advanced).
   _Currently, the easiest way is to recreate the VM with a larger flavor if data is external._

3. **Resize Disk:**
   If you need more disk space:
   ```bash
   sudo ./scripts/maintenance/resize-disk.sh web-1 50G
   ```
   _Note: This expands the physical disk. You may need to resize the filesystem inside the VM._

## Horizontal Scaling (Add Nodes)

Add more VMs to distribute load.

### Steps:

1. **Create multiple instances:**

   ```bash
   ./ghost create web-1 --flavor compute.small --template nginx
   ./ghost create web-2 --flavor compute.small --template nginx
   ```

2. **Load Balancing:**
   _Feature not yet built-in._
   You can set up a dedicated Nginx load balancer VM:
   ```bash
   ./ghost create lb-1 --flavor nano.small --template nginx
   ```
   Then configure Nginx on `lb-1` to proxy traffic to `web-1` and `web-2`.
