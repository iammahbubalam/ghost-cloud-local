# Staging Environment

Production-like environment for final testing.

## Instances

- `staging-web-1`: Nginx web server (compute.small)
- `staging-app-1`: Node.js application (compute.small)
- `staging-db-1`: PostgreSQL database (memory.medium)

## Usage

```bash
cd ghost-cloud
./ghost env staging
./ghost create staging-web-1
```
