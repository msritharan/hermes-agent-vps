# Hermes Agent VPS Deployment

This repository contains Docker and deployment configurations for running [hermes-agent](https://github.com/nousresearch/hermes-agent) on a Hetzner VPS with automated GitHub Actions deployment and Google Drive backups.

## Overview

- **Runtime**: Docker + Docker Compose
- **Deployment**: GitHub Actions (SSH to VPS)
- **Secrets**: GitHub Secrets → VPS .env file
- **Backups**: Google Drive (rclone) - free 15GB
- **Cost**: ~EUR 5.41/month (CX22 + backups)

## Quick Start

### 1. Order Hetzner Server

- Server: **CX22** (2 vCPU, 4GB RAM, 40GB NVMe) or **CX32** (4 vCPU, 8GB RAM)
- OS: **Ubuntu 24.04 LTS**
- Location: Closest to you
- Enable automated backups (+10-20% cost)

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

### 3. Configure rclone for Backups

```bash
rclone config
```

Interactive prompts:
- `n` → New remote
- Name: `gdrive`
- Storage: `drive` (Google Drive)
- Client ID/Secret: Press Enter for defaults
- Scope: `1` (Full access)
- Service Account: Press Enter
- Edit advanced config: `n`
- Use auto config: `y` (opens browser for OAuth)
- Team drive: `n`
- Save: `y`

Verify:
```bash
rclone lsd gdrive:
```

### 4. Add GitHub Secrets

Go to your GitHub repo → Settings → Secrets and variables → Actions

| Secret | Description |
|--------|-------------|
| `VPS_HOST` | Your Hetzner server IP |
| `VPS_USER` | `root` (or your user) |
| `SSH_PRIVATE_KEY` | SSH private key (generate with `ssh-keygen -t ed25519`) |
| `OPENROUTER_API_KEY` | Your OpenRouter API key |
| `ANTHROPIC_API_KEY` | (Optional) Anthropic API key |
| `DISCORD_TOKEN` | (Optional) Discord bot token |
| `DISCORD_CHANNEL_ID` | (Optional) Discord channel ID |

### 5. Deploy

Push to the `main` branch or trigger manually in GitHub Actions.

```bash
# Make a test commit
echo "# Test" >> README.md
git add README.md
git commit -m "Test deployment"
git push origin main
```

### 6. Setup Messaging Platform

```bash
# SSH to VPS
ssh root@YOUR_VPS_IP

# Setup gateway
docker exec -it hermes-agent hermes gateway setup
```

Follow prompts to configure Discord, Telegram, or WhatsApp.

## Directory Structure

```
/opt/hermes-agent/
├── .github/workflows/deploy.yml  # GitHub Actions workflow
├── Dockerfile                     # Docker image definition
├── docker-compose.yml             # Service orchestration
├── .dockerignore                  # Docker build exclusions
├── scripts/
│   ├── setup-vps.sh               # Initial VPS setup
│   ├── backup.sh                  # Backup to Google Drive
│   └── restore.sh                 # Restore from backup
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

### Manual Backup

```bash
hermes-backup
```

### Restore from Backup

```bash
# List available backups
hermes-restore

# Restore specific backup
hermes-restore hermes-backup-20250328-030000.tar.gz
```

### Automated Backups (Cron)

```bash
# Edit crontab
crontab -e

# Add daily backup at 3 AM
0 3 * * * /usr/local/bin/hermes-backup >> /var/log/hermes-backup.log 2>&1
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

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Container won't start | `docker logs hermes-agent` |
| API keys not loaded | Check `.env` exists and GitHub Secrets are set |
| Gateway not connecting | Run `docker exec hermes-agent hermes gateway setup` |
| Backup fails | Verify rclone with `rclone lsd gdrive:` |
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
                        │        │        │
                        └────────┼────────┘
                                 │ Daily (cron)
                                 ▼
                        ┌─────────────────┐
                        │  Google Drive   │
                        │  (backups)      │
                        └─────────────────┘
```

## License

Same as hermes-agent (Apache 2.0 or as specified by Nous Research)
