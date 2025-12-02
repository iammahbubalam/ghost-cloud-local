# Backup & Restore Runbook

Procedures for managing VM backups.

## Automated Backups

Backups are stored in `/var/lib/libvirt/backups/`.

### Create a Backup

To manually backup all running VMs:

```bash
sudo ./scripts/backup/backup-vms.sh
```

### Schedule Backups

To enable daily backups, add to crontab (`sudo crontab -e`):

```bash
# Run daily backup at 3 AM
0 3 * * * /home/morphosis/projects/ghost-cloud/scripts/backup/backup-vms.sh >> /var/log/ghost-backup.log 2>&1
```

## Restore

To restore a VM from a backup file:

1. **Stop the VM:**

   ```bash
   ./ghost stop <vm-name>
   ```

2. **Run Restore Script:**
   ```bash
   sudo ./scripts/backup/restore-vms.sh <backup-file.tar.gz>
   ```

## Snapshots

For quick rollbacks before changes:

1. **Create Snapshot:**

   ```bash
   sudo ./scripts/backup/snapshot-create.sh <vm-name> <snapshot-name>
   ```

2. **Revert to Snapshot:**
   ```bash
   sudo ./scripts/backup/snapshot-restore.sh <vm-name> <snapshot-name>
   ```
