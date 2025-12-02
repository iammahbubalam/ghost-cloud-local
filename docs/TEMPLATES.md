# Templates Guide

Templates in Ghost Cloud allow you to pre-configure VMs with software and settings automatically upon creation.

## Available Templates

| Template     | Description         | Installed Software                          |
| ------------ | ------------------- | ------------------------------------------- |
| `blank`      | Basic Ubuntu Server | `curl`, `wget`, `git`, `vim`, `htop`        |
| `nginx`      | Web Server Stack    | Nginx, Certbot, UFW firewall                |
| `docker`     | Container Host      | Docker Engine, Docker Compose, `ctop`       |
| `nodejs`     | Node.js Environment | Node.js v20, Yarn, PM2, TypeScript          |
| `python`     | Python Environment  | Python 3.10, pip, venv, common libs         |
| `postgresql` | Database Server     | PostgreSQL 14, configured for remote access |

## Using Templates

Specify the template when creating a VM:

```bash
./ghost create my-app --template nodejs
```

## Creating Custom Templates

Templates are simple Bash scripts located in `templates/`. They are executed by `cloud-init` during the first boot of the VM.

### Steps to Create a New Template:

1. **Create a script file:**
   Create a new `.sh` file in the `templates/` directory.

   ```bash
   touch templates/my-custom-stack.sh
   ```

2. **Add setup logic:**
   The script runs as **root**. Add commands to install packages, configure files, etc.

   **Example `templates/my-custom-stack.sh`:**

   ```bash
   #!/bin/bash

   # Update system
   apt-get update && apt-get upgrade -y

   # Install packages
   apt-get install -y redis-server

   # Configure Redis
   sed -i 's/bind 127.0.0.1/bind 0.0.0.0/' /etc/redis/redis.conf
   systemctl restart redis-server

   echo "Custom stack installation complete!"
   ```

3. **Use your template:**
   ```bash
   ./ghost create redis-vm --template my-custom-stack
   ```

## Best Practices

- **Idempotency:** Write scripts so they can run multiple times without breaking things (though they usually run once).
- **Non-interactive:** Ensure `apt-get install` uses `-y` and `DEBIAN_FRONTEND=noninteractive` to avoid prompts.
- **Logging:** Output is captured in `/var/log/cloud-init-output.log` inside the VM.
