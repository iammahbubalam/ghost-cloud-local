# Instance Flavors Guide

Ghost Cloud offers a variety of instance types (flavors) optimized for different workloads.

## Flavor Series

| Series        | Optimized For      | Description                                                                                                                    |
| ------------- | ------------------ | ------------------------------------------------------------------------------------------------------------------------------ |
| **Burstable** | Variable Workloads | Shared CPU instances ideal for development, testing, and low-traffic apps. CPU performance can burst but is limited over time. |
| **Compute**   | General Purpose    | Balanced CPU and RAM. Dedicated vCPUs for consistent performance. Good for web servers, application servers.                   |
| **Memory**    | Memory Intensive   | High RAM-to-CPU ratio. Ideal for databases, caches (Redis/Memcached), and in-memory processing.                                |
| **CPU**       | Compute Intensive  | High CPU-to-RAM ratio. Ideal for video encoding, machine learning inference, and batch processing.                             |

## Available Flavors

### Burstable Series

| Flavor Name   | vCPU | RAM    | Disk  | Best For                      |
| ------------- | ---- | ------ | ----- | ----------------------------- |
| `nano.micro`  | 1    | 512 MB | 10 GB | Microservices, static sites   |
| `nano.small`  | 1    | 1 GB   | 20 GB | Dev environments, small apps  |
| `nano.medium` | 2    | 2 GB   | 40 GB | Medium traffic sites, testing |

### Compute Series

| Flavor Name      | vCPU | RAM   | Disk   | Best For                    |
| ---------------- | ---- | ----- | ------ | --------------------------- |
| `compute.small`  | 2    | 4 GB  | 40 GB  | Production web servers      |
| `compute.medium` | 4    | 8 GB  | 80 GB  | High-traffic APIs, backends |
| `compute.large`  | 8    | 16 GB | 160 GB | Large monolithic apps       |

### Memory Series

| Flavor Name     | vCPU | RAM   | Disk   | Best For                         |
| --------------- | ---- | ----- | ------ | -------------------------------- |
| `memory.medium` | 2    | 8 GB  | 40 GB  | Small databases (Postgres/MySQL) |
| `memory.large`  | 4    | 16 GB | 80 GB  | Production databases             |
| `memory.xlarge` | 8    | 32 GB | 160 GB | Large in-memory datasets         |

### CPU Series

| Flavor Name  | vCPU | RAM  | Disk   | Best For                    |
| ------------ | ---- | ---- | ------ | --------------------------- |
| `cpu.medium` | 4    | 4 GB | 60 GB  | CI/CD runners, batch jobs   |
| `cpu.large`  | 8    | 8 GB | 120 GB | Video processing, analytics |

## Choosing a Flavor

- **Start small:** Begin with `nano.small` or `compute.small` and resize later if needed.
- **Databases:** Always prefer **Memory** series for production databases.
- **Development:** Use **Burstable** series to save resources.
