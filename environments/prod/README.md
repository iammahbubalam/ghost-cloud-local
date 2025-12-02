# Production Environment

Full production setup with redundancy.

## Instances

- `prod-web-1`, `prod-web-2`: Nginx web servers (compute.medium)
- `prod-app-1`: Node.js application (compute.medium)
- `prod-db-1`: PostgreSQL database (memory.large)

## Usage

```bash
cd ghost-cloud
./ghost env prod
./ghost create prod-web-1
```

## ⚠️ Important

Always test changes in staging before production deployment!
