# Ghost Cloud - Production Deployment

## One-Time Setup

Run these commands once when setting up a new Ghost Cloud server:

```bash
# 1. Install KVM and libvirt
./bootstrap/install.sh

# 2. Log out and log back in (for group permissions)

# 3. Fix file permissions
sudo ./bootstrap/fix-permissions.sh

# 4. Fix AppArmor
sudo ./bootstrap/fix-apparmor.sh

# 5. Initialize Terraform
cd terraform && terraform init
```

## Creating and Accessing VMs

```bash
# Step 1: Create a VM
./ghost create my-vm --flavor compute.medium --template nginx

# Step 2: Wait 30-40 seconds for boot

# Step 3: Login with password
./ghost ssh my-vm
# Password: ubuntu

# Step 4: (Inside VM) Verify it works, then logout
exit

# Step 5: Inject your SSH key for passwordless access
./ghost inject-key my-vm

# Step 6: Wait 15 seconds, then SSH again (now passwordless!)
./ghost ssh my-vm
```

## Workflow

1. **Create**: VMs boot with password authentication (ubuntu:ubuntu)
2. **Login**: Use password for first login
3. **Inject**: Run `ghost inject-key` to add your SSH key
4. **Done**: Passwordless SSH access from then on!

## Commands

```bash
ghost list              # List all VMs
ghost ssh <name>        # SSH into VM
ghost inject-key <name> # Add SSH key to VM
ghost delete <name>     # Delete VM
```
