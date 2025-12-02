# Troubleshooting Guide

Common issues and solutions for Ghost Cloud.

## SSH Connection Issues

### "Connection refused"

**Symptom:** `ssh: connect to host ... port 22: Connection refused`
**Cause:** The VM is still booting, or the SSH service hasn't started yet.
**Solution:**

1. Wait 30-60 seconds and try again.
2. Check VM status: `./ghost list`
3. If persistent, check console: `./scripts/monitoring/vm-console.sh <vm-name>`

### "Permission denied (publickey)"

**Symptom:** SSH prompts for password or fails with permission denied.
**Cause:** Your SSH key is not in the VM's `authorized_keys`.
**Solution:**

1. Login with password first:
   ```bash
   ./ghost ssh <vm-name>
   # Password: ubuntu
   ```
2. Inject your key:
   ```bash
   ./ghost inject-key <vm-name>
   ```

## VM Creation Issues

### "Permission denied" on disk image

**Symptom:** VM fails to start with "Could not open ... Permission denied".
**Cause:** Libvirt/QEMU cannot access the disk image file.
**Solution:**
Run the permission fix script:

```bash
sudo ./bootstrap/fix-permissions.sh
```

### "Domain not found"

**Symptom:** `error: failed to get domain '...'`
**Cause:** The VM was not created successfully or was deleted.
**Solution:**
Check Terraform state:

```bash
cd terraform
terraform list
```

If state is out of sync, try: `terraform refresh`

## Terraform Issues

### "Lock file" error

**Symptom:** `Error acquiring the state lock`
**Cause:** A previous Terraform command crashed or is still running.
**Solution:**

1. Check for running terraform processes: `ps aux | grep terraform`
2. If none, force unlock (use ID from error message):
   ```bash
   cd terraform
   terraform force-unlock <LOCK_ID>
   ```
