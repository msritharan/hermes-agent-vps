# Hermes Agent VPS Deployment

This repository contains Docker and deployment configurations for running [hermes-agent](https://github.com/nousresearch/hermes-agent) on a Hetzner VPS with automated GitHub Actions deployment and Hetzner snapshots for backups.

## Overview

- **Runtime**: Docker + Docker Compose
- **Deployment**: GitHub Actions (SSH to VPS)
- **Secrets**: GitHub Secrets → VPS .env file
- **Backups**: Hetzner Snapshots (automated, ~10-20% extra cost)
- **Cost**: ~EUR 5.35/month (CX22 + snapshots)

## Quick Start

### 1. Order Hetzner Server

- Server: **CX22** (2 vCPU, 4GB RAM, 40GB NVMe) or **CX32** (4 vCPU, 8GB RAM)
- OS: **Ubuntu 24.04 LTS**
- Location: Closest to you
- **Enable automatic snapshots** (+10-20% cost) - configured in Hetzner console

### 2. Initial Server Setup

SSH into your server as root and run:

```bash
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/hermes-agent-vps/main/scripts/setup-vps.sh | bash
```

Or manually:

```bash
# Update system
apt update && apt upgrade -y

# Install Docker
curl -fsSL https://get.docker.com | sh

# Install rclone
curl https://rclone.org/install.sh | bash

# Create directories
mkdir -p /opt/hermes-agent /opt/hermes-backups

# Clone repository
git clone https://github.com/YOUR_USERNAME/hermes-agent-vps.git /opt/hermes-agent
cd /opt/hermes-agent
```

### 3. Add GitHub Secrets

Go to your GitHub repo → Settings → Secrets and variables → Actions

| Secret | Description |
|--------|-------------|
| `VPS_HOST` | Your Hetzner server IPv6 address |
| `VPS_USER` | `root` (or your user) |
| `SSH_PRIVATE_KEY` | SSH private key (generate with `ssh-keygen -t ed25519`) |
| `OPENROUTER_API_KEY` | Your OpenRouter API key |
| `ANTHROPIC_API_KEY` | (Optional) Anthropic API key |
| `DISCORD_TOKEN` | (Optional) Discord bot token |
| `DISCORD_CHANNEL_ID` | (Optional) Discord channel ID |

### 4. Deploy

Push to the `main` branch or trigger manually in GitHub Actions.

```bash
# Make a test commit
echo "# Test" >> README.md
git add README.md
git commit -m "Test deployment"
git push origin main
```

### 5. Setup Messaging Platform

```bash
# SSH to VPS
ssh root@YOUR_VPS_IP

# Setup gateway
docker exec -it hermes-agent hermes gateway setup
```

Follow prompts to configure Discord, Telegram, or WhatsApp.

## Environment Variables

### Backup Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `HERMES_VOLUME` | `hermes-agent_hermes_data` | Docker volume name |
| `HERMES_CONTAINER` | `hermes-agent` | Container name |
| `HERMES_COMPOSE_DIR` | `/opt/hermes-agent` | Compose file location |

## Hetzner Snapshots

Hetzner provides automated snapshots that are simpler than external backup solutions.

### Enable Automatic Snapshots

1. Log into [Hetzner Cloud Console](https://console.hetzner.cloud)
2. Select your project
3. Click on your server
4. Go to **Snapshots** → **Settings**
5. Enable **Automatic Snapshots**
6. Choose retention period (e.g., 7 days)
7. Select backup time (e.g., 03:00 AM)

### Manual Snapshots

```bash
# Create manual snapshot via Hetzner CLI
hcloud server create-image --type snapshot --label-prefix hermes-backup $SERVER_ID
```

### Restore from Snapshot

1. Hetzner Cloud Console → Your Server → Snapshots
2. Select snapshot → Click **Create Server from Snapshot**
3. Choose same or better specification
4. Update DNS if needed

### Snapshot Pricing

- Storage: ~€0.005/GB/month (very cheap for agent data)
- Snapshot of 20GB CX22 ≈ €0.10/month
- 7-day retention typical = 7 snapshots ≈ €0.70/month

## Directory Structure

```
/opt/hermes-agent/
├── .github/workflows/deploy.yml  # GitHub Actions workflow
├── Dockerfile                     # Docker image definition
├── docker-compose.yml             # Service orchestration
├── .dockerignore                  # Docker build exclusions
├── scripts/
│   └── setup-vps.sh               # Initial VPS setup
└── data/                          # Mount point for persistence
```

## Operations

### View Logs

```bash
docker logs -f hermes-agent
```

### Health Check

```bash
docker exec hermes-agent hermes doctor
```

### Update API Keys

Edit in GitHub Secrets, then re-run the Actions workflow.

### Restart Service

```bash
cd /opt/hermes-agent
docker compose restart
```

### Shell Access

```bash
docker exec -it hermes-agent bash
```

### Snapshots (Hetzner Console)

- View snapshots: Hetzner Cloud Console → Server → Snapshots
- Create manual: Server → Snapshots → **Create snapshot**
- Restore: Snapshot → **Create server from snapshot**

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Container won't start | `docker logs hermes-agent` |
| API keys not loaded | Check `.env` exists and GitHub Secrets are set |
| Gateway not connecting | Run `docker exec -it hermes-agent hermes gateway setup` |
| Out of memory | Upgrade to CX32 or reduce `memory` limit in compose |

## Security

- Secrets stored in GitHub Secrets (encrypted at rest)
- `.env` file has 600 permissions on VPS
- Firewall: SSH allowed, HTTP/HTTPS blocked (no web interface needed)
- Docker container runs as non-root `hermes` user
- Read-only env file mount in container

## Architecture

```
┌─────────────────┐
│  GitHub Repo    │
│  (Dockerfile,   │
│   compose.yml)  │
└────────┬────────┘
         │ Push to main
         ▼
┌─────────────────┐     ┌─────────────────┐
│  GitHub Actions │────▶│  Hetzner VPS    │
│  (deploy.yml)   │ SSH │  (Docker)       │
└─────────────────┘     │                 │
         │              │  ┌───────────┐  │
         │ Secrets      │  │ hermes-   │  │
         │ (API keys)   │  │ agent     │  │
         └─────────────▶│  │ container │  │
                        │  └───────────┘  │
                        │        │        │
                        │        ▼        │
                        │  ┌───────────┐  │
                        │  │ Named     │  │
                        │  │ Volume    │  │
                        │  │ (~/.hermes)│  │
                        │  └───────────┘  │
                        └─────────────────┘
                                 │
                    ┌────────────┴────────────┐
                    │   Hetzner Snapshots     │
                    │   (automated backups)   │
                    └─────────────────────────┘
```

## License

Same as hermes-agent (Apache 2.0 or as specified by Nous Research)
