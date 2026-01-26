# 🚀 Rocket.Chat Docker Configuration

Production-ready Docker configuration optimized for **local development on macOS** and **Raspberry Pi 5 deployment**.

## 📋 Table of Contents

- [Quick Start](#-quick-start)
- [Requirements](#-requirements)
- [Configuration](#-configuration)
- [Management Commands](#-management-commands)
- [Deployment Profiles](#-deployment-profiles)
- [Platform-Specific Setup](#-platform-specific-setup)
- [Monitoring](#-monitoring)
- [Backup & Restore](#-backup--restore)
- [Troubleshooting](#-troubleshooting)
- [Security Considerations](#-security-considerations)

## 🚀 Quick Start

```bash
# 1. Navigate to the docker directory
cd docker

# 2. Create environment file
cp .env.example .env

# 3. Make the management script executable
chmod +x rocketchat.sh

# 4. Start Rocket.Chat
./rocketchat.sh start

# 5. Access Rocket.Chat
open http://localhost:3000
```

First startup takes 2-3 minutes while MongoDB initializes the replica set.

## 📦 Requirements

### Minimum Requirements

| Platform | RAM | Storage | Docker |
|----------|-----|---------|--------|
| macOS (Development) | 8GB | 10GB | Docker Desktop 4.x |
| Raspberry Pi 5 | 4GB (8GB recommended) | 32GB+ | Docker CE |

### Software Requirements

- Docker Engine 24.x or later
- Docker Compose v2.x or later
- `bash` shell (for management script)

## ⚙️ Configuration

### Environment Variables

Copy `.env.example` to `.env` and customize:

```bash
cp .env.example .env
```

#### Key Settings

| Variable | Default | Description |
|----------|---------|-------------|
| `ROCKETCHAT_VERSION` | `latest` | Rocket.Chat version |
| `ROOT_URL` | `http://localhost:3000` | External URL |
| `ROCKETCHAT_PORT` | `3000` | Host port mapping |
| `MONGODB_VERSION` | `7.0` | MongoDB version |
| `LOG_LEVEL` | `1` | 0=debug, 1=info, 2=warn, 3=error |

#### Memory Configuration

**macOS Development (8GB+ RAM):**
```env
ROCKETCHAT_MEMORY_LIMIT=4G
MONGO_MEMORY_LIMIT=2G
OPLOG_SIZE_MB=128
```

**Raspberry Pi 5 (8GB RAM):**
```env
ROCKETCHAT_MEMORY_LIMIT=3G
MONGO_MEMORY_LIMIT=1G
OPLOG_SIZE_MB=64
```

**Raspberry Pi 5 (4GB RAM):**
```env
ROCKETCHAT_MEMORY_LIMIT=2G
MONGO_MEMORY_LIMIT=768M
OPLOG_SIZE_MB=32
```

## 🎮 Management Commands

The `rocketchat.sh` script provides easy management:

```bash
# Start services
./rocketchat.sh start              # Basic start
./rocketchat.sh start production   # With Traefik reverse proxy
./rocketchat.sh start monitoring   # With Prometheus & Grafana
./rocketchat.sh start full         # All services

# Control
./rocketchat.sh stop               # Stop all services
./rocketchat.sh restart            # Restart services
./rocketchat.sh status             # Show health status

# Logs
./rocketchat.sh logs               # All logs
./rocketchat.sh logs rocketchat    # Specific service

# Maintenance
./rocketchat.sh backup             # Create backup
./rocketchat.sh restore <file>     # Restore from backup
./rocketchat.sh update             # Pull latest & restart
./rocketchat.sh cleanup            # Remove unused resources
./rocketchat.sh reset              # Factory reset (⚠️ DELETES ALL DATA)

# Info
./rocketchat.sh platform           # Detect platform & recommendations
./rocketchat.sh help               # Show all commands
```

## 🏗️ Deployment Profiles

### Basic (Development - macOS)

```bash
./rocketchat.sh start
# or
docker compose up -d
```

Services:
- ✅ Rocket.Chat (AMD64 with Rosetta emulation on Apple Silicon)
- ✅ MongoDB (with replica set)

### Native ARM64 (Raspberry Pi 5)

```bash
# Build once (takes 20-40 minutes on Pi)
./rocketchat.sh build-arm64

# Start with native ARM64 image
./rocketchat.sh start arm64
# or
docker compose --profile arm64 up -d
```

Services:
- ✅ Rocket.Chat (native ARM64 - best performance)
- ✅ MongoDB (native ARM64)

### Production

```bash
./rocketchat.sh start production
# or
docker compose --profile production up -d
```

Additional services:
- ✅ Traefik reverse proxy
- ✅ Let's Encrypt SSL (configured via `ACME_EMAIL`)

### Monitoring

```bash
./rocketchat.sh start monitoring
# or
docker compose --profile monitoring up -d
```

Additional services:
- ✅ Prometheus (metrics collection)
- ✅ Grafana (visualization)
- ✅ MongoDB Exporter (database metrics)

### Full Stack

```bash
./rocketchat.sh start full
# or
docker compose --profile production --profile monitoring up -d
```

All services enabled.

## 🍎 Platform-Specific Setup

### macOS (Apple Silicon & Intel)

1. Install Docker Desktop from [docker.com](https://www.docker.com/products/docker-desktop)

2. Allocate resources in Docker Desktop:
   - Settings → Resources → Advanced
   - CPUs: 4+
   - Memory: 6GB+

3. Start Rocket.Chat:
   ```bash
   ./rocketchat.sh start
   ```

### Raspberry Pi 5

1. **Install Docker:**
   ```bash
   curl -fsSL https://get.docker.com | sh
   sudo usermod -aG docker $USER
   # Log out and back in
   ```

2. **Enable cgroups (for memory limits):**
   ```bash
   sudo nano /boot/firmware/cmdline.txt
   # Add at the end of the line:
   # cgroup_enable=memory cgroup_memory=1
   sudo reboot
   ```

3. **Clone and configure:**
   ```bash
   git clone https://github.com/RocketChat/Rocket.Chat.git
   cd Rocket.Chat/docker
   cp .env.example .env
   # Edit .env and uncomment Raspberry Pi settings
   nano .env
   ```

4. **Build native ARM64 image (recommended):**
   ```bash
   # This takes 20-40 minutes but gives best performance
   ./rocketchat.sh build-arm64
   ```

5. **Start services:**
   ```bash
   # Use native ARM64 build
   ./rocketchat.sh start arm64
   
   # Or use AMD64 emulation (slower, no build required)
   # ./rocketchat.sh start
   ```

6. **Optimize swap (for 4GB model):**
   ```bash
   sudo dphys-swapfile swapoff
   sudo nano /etc/dphys-swapfile
   # Set: CONF_SWAPSIZE=2048
   sudo dphys-swapfile setup
   sudo dphys-swapfile swapon
   ```

### ARM64 vs Emulation Comparison

| Aspect | Native ARM64 | AMD64 Emulation |
|--------|-------------|-----------------|
| **Setup Time** | 20-40 min build | Instant |
| **Performance** | ⭐⭐⭐⭐⭐ Native speed | ⭐⭐⭐ ~40-60% slower |
| **Memory Usage** | Lower | Higher |
| **Recommended For** | Production on Pi | Quick testing |

### Performance Tips for Raspberry Pi

1. **Use a fast SD card or SSD** - USB SSD recommended for best performance

2. **Enable zram compression:**
   ```bash
   sudo apt install zram-tools
   ```

3. **Monitor temperature:**
   ```bash
   vcgencmd measure_temp
   ```

4. **Use active cooling** - A fan or heatsink case is recommended

## 📊 Monitoring

When started with the monitoring profile:

- **Grafana**: http://localhost:4000 (admin/admin)
- **Prometheus**: http://localhost:9090

### Available Metrics

- MongoDB operations, connections, memory usage
- Container resource usage
- Custom Rocket.Chat metrics (if enabled)

## 💾 Backup & Restore

### Create Backup

```bash
./rocketchat.sh backup
# Backups stored in ./backups/
```

### Restore Backup

```bash
./rocketchat.sh restore ./backups/rocketchat-20240115-120000.archive
```

### Automated Backups (Cron)

Add to crontab for daily backups:
```bash
crontab -e
# Add:
0 3 * * * cd /path/to/docker && ./rocketchat.sh backup
```

## 🔧 Troubleshooting

### Rocket.Chat won't start

1. Check MongoDB is healthy:
   ```bash
   ./rocketchat.sh status
   docker logs rocketchat_mongo
   ```

2. Verify replica set initialized:
   ```bash
   docker exec rocketchat_mongo mongosh --eval "rs.status()"
   ```

3. Check Rocket.Chat logs:
   ```bash
   docker logs rocketchat
   ```

### MongoDB replica set issues

```bash
# Manually initialize replica set
docker exec rocketchat_mongo mongosh --eval "rs.initiate({_id: 'rs0', members: [{_id: 0, host: 'mongo:27017'}]})"
```

### Out of memory on Raspberry Pi

1. Reduce memory limits in `.env`
2. Increase swap size
3. Stop unnecessary services

### Connection refused

1. Wait for services to fully start (check health):
   ```bash
   ./rocketchat.sh status
   ```

2. Verify ports aren't in use:
   ```bash
   lsof -i :3000
   lsof -i :27017
   ```

### Reset everything

```bash
./rocketchat.sh reset
# This DELETES ALL DATA - use with caution!
```

## 🔒 Security Considerations

### For Production Deployment

1. **Change default credentials:**
   - Set `MONGO_ROOT_USER` and `MONGO_ROOT_PASSWORD`
   - Change Grafana admin password

2. **Enable HTTPS:**
   - Use the production profile with Traefik
   - Configure `ACME_EMAIL` for Let's Encrypt

3. **Restrict access:**
   - Configure firewall rules
   - Don't expose MongoDB port externally

4. **Regular backups:**
   - Set up automated backups
   - Test restore procedures

5. **Keep updated:**
   ```bash
   ./rocketchat.sh update
   ```

### Firewall Rules (Raspberry Pi)

```bash
sudo apt install ufw
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
```

## 📁 File Structure

```
docker/
├── docker-compose.yml          # Main compose file
├── Dockerfile.arm64            # Native ARM64 build for Raspberry Pi
├── .env.example                # Environment template
├── .env                        # Your configuration (git ignored)
├── rocketchat.sh               # Management script
├── mongo-init-replica.sh       # MongoDB init script
├── README.md                   # This file
├── backups/                    # Backup storage
└── monitoring/
    ├── prometheus.yml          # Prometheus config
    └── grafana/
        └── provisioning/
            ├── datasources/    # Grafana datasources
            └── dashboards/     # Grafana dashboards
```

## 📚 Additional Resources

- [Rocket.Chat Documentation](https://docs.rocket.chat/)
- [Rocket.Chat GitHub](https://github.com/RocketChat/Rocket.Chat)
- [MongoDB Documentation](https://docs.mongodb.com/)
- [Docker Documentation](https://docs.docker.com/)

## 📄 License

This configuration is part of the Rocket.Chat project and is licensed under the MIT License.
