# Hermes Agent VPS Deployment

This repository contains Docker and deployment configurations for running [hermes-agent](https://github.com/nousresearch/hermes-agent) on a Hetzner VPS with automated GitHub Actions deployment and Cloudflare R2 backups.

## Overview

- **Runtime**: Docker + Docker Compose
- **Deployment**: GitHub Actions (SSH to VPS)
- **Secrets**: GitHub Secrets → VPS .env file
- **Backups**: Cloudflare R2 (S3-compatible) - 10GB free tier
- **Cost**: ~EUR 5.35/month (CX22 + backups)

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

### 3. Configure Cloudflare R2 for Backups

#### Create R2 Bucket

1. Sign up for a Cloudflare account (free) at https://dash.cloudflare.com
2. Navigate to **R2** in the left sidebar
3. Click **Create bucket**
4. Name it `hermes-backups` (or your preferred name)
5. Choose a location close to your VPS

#### Create R2 API Token

1. In the R2 dashboard, click **Manage R2 API Tokens**
2. Click **Create API token**
3. **Token name**: `hermes-backup-token`
4. **Permissions**: **Object Read & Write**
5. **Specify bucket(s)**: Select your `hermes-backups` bucket
6. Click **Create API token**
7. **Save the credentials** (you won't see them again):
   - Access Key ID
   - Secret Access Key

#### Get Account ID

Your Account ID is shown in the R2 dashboard sidebar or right pane. You'll need it for the endpoint URL.

#### Configure rclone

On your VPS, create the credentials file:

```bash
cat > /root/r2-credentials.env << 'EOF'
R2_ACCESS_KEY_ID=your_access_key_id_here
R2_SECRET_ACCESS_KEY=your_secret_access_key_here
R2_ENDPOINT=https://YOUR_ACCOUNT_ID.r2.cloudflarestorage.com
R2_BUCKET=hermes-backups
EOF
```

Then run the setup script to configure rclone automatically:

```bash
cd /opt/hermes-agent && ./scripts/setup-vps.sh
```

Or configure rclone manually:

```bash
rclone config
```

Interactive prompts:
- `n` → New remote
- Name: `r2`
- Storage: `s3`
- Provider: `Cloudflare`
- Access Key ID: (enter your R2 Access Key ID)
- Secret Access Key: (enter your R2 Secret Access Key)
- Endpoint: `https://YOUR_ACCOUNT_ID.r2.cloudflarestorage.com`
- ACL: (press Enter for default)
- Edit advanced config: `n`
- Save: `y`

Verify:
```bash
rclone lsd r2:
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

## Environment Variables

### Backup Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `RCLONE_REMOTE` | `r2` | rclone remote name |
| `REMOTE_BACKUP_PATH` | `hermes-backups` | Bucket path for backups |
| `BACKUP_RETENTION_DAYS` | `30` | Days to keep old backups |
| `LOCAL_BACKUP_DIR` | `/tmp/hermes-backups` | Temp backup staging area |
| `HERMES_VOLUME` | `hermes-agent_hermes_data` | Docker volume name |
| `HERMES_CONTAINER` | `hermes-agent` | Container name |
| `HERMES_COMPOSE_DIR` | `/opt/hermes-agent` | Compose file location |

### R2 Credentials (in `/root/r2-credentials.env`)

| Variable | Required | Description |
|----------|----------|-------------|
| `R2_ACCESS_KEY_ID` | Yes | R2 API token Access Key ID |
| `R2_SECRET_ACCESS_KEY` | Yes | R2 API token Secret Access Key |
| `R2_ENDPOINT` | Yes | `https://<account_id>.r2.cloudflarestorage.com` |
| `R2_BUCKET` | No | Default bucket name for documentation |

## Why Cloudflare R2?

| Feature | R2 Benefit |
|---------|------------|
| **Free tier** | 10 GB/month (permanent, not a trial) |
| **Egress fees** | **Zero** - downloads are free |
| **API operations** | 1M Class A (uploads), 10M Class B (downloads)/month |
| **S3-compatible** | Works with rclone's S3 backend |
| **Scoped access** | API token limited to specific bucket |
| **Simplicity** | No OAuth, no service accounts, no folder sharing |

**For hermes-agent backups:**
- 10GB is ample (agent data is typically <100MB)
- Daily backup = ~30 Class A operations/month (well under 1M limit)
- Restore downloads = free (no egress fees)
- API tokens can be scoped to specific bucket only

## Directory Structure

```
/opt/hermes-agent/
├── .github/workflows/deploy.yml  # GitHub Actions workflow
├── Dockerfile                     # Docker image definition
├── docker-compose.yml             # Service orchestration
├── .dockerignore                  # Docker build exclusions
├── scripts/
│   ├── setup-vps.sh               # Initial VPS setup
│   ├── backup.sh                  # Backup to Cloudflare R2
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
| Backup fails | Verify rclone with `rclone lsd r2:` and check credentials |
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
                        │  Cloudflare R2  │
                        │  (S3 backups)   │
└─────────────────┘
```

## License

Same as hermes-agent (Apache 2.0 or as specified by Nous Research)
