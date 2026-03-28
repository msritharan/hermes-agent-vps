#!/bin/bash
set -e

# =============================================================================
# VPS Setup Script for Hermes Agent
# Run this on a fresh Hetzner VPS to set up Docker and the environment
# =============================================================================

REPO_URL="${REPO_URL:-https://github.com/nousresearch/hermes-agent.git}"
INSTALL_DIR="${INSTALL_DIR:-/opt/hermes-agent}"
BACKUP_DIR="${BACKUP_DIR:-/opt/hermes-backups}"

echo "=========================================="
echo "Hermes Agent VPS Setup"
echo "=========================================="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "Please run as root (use sudo)"
    exit 1
fi

# Update system
echo "[1/8] Updating system packages..."
apt-get update && apt-get upgrade -y

# Install required packages
echo "[2/8] Installing required packages..."
apt-get install -y \
    git \
    curl \
    ca-certificates \
    gnupg \
    lsb-release \
    cron \
    logrotate

# Install Docker
echo "[3/8] Installing Docker..."
if ! command -v docker &> /dev/null; then
    curl -fsSL https://get.docker.com | sh
    systemctl enable docker
    systemctl start docker
else
    echo "Docker already installed, skipping..."
fi

# Install rclone
echo "[4/8] Installing rclone..."
if ! command -v rclone &> /dev/null; then
    curl https://rclone.org/install.sh | bash
else
    echo "rclone already installed, skipping..."
fi

# Create directories
echo "[5/8] Creating directory structure..."
mkdir -p "$INSTALL_DIR"
mkdir -p "$BACKUP_DIR"
mkdir -p "$INSTALL_DIR/data"

# Clone repository
echo "[6/8] Cloning hermes-agent repository..."
if [ -d "$INSTALL_DIR/.git" ]; then
    echo "Repository already exists, updating..."
    cd "$INSTALL_DIR"
    git pull origin main || true
else
    rm -rf "$INSTALL_DIR"/*
    git clone "$REPO_URL" "$INSTALL_DIR"
fi

# Copy scripts to system path
echo "[7/8] Installing backup/restore scripts..."
if [ -f "$INSTALL_DIR/scripts/backup.sh" ]; then
    cp "$INSTALL_DIR/scripts/backup.sh" /usr/local/bin/hermes-backup
    chmod +x /usr/local/bin/hermes-backup
    echo "  - Installed: hermes-backup"
fi

if [ -f "$INSTALL_DIR/scripts/restore.sh" ]; then
    cp "$INSTALL_DIR/scripts/restore.sh" /usr/local/bin/hermes-restore
    chmod +x /usr/local/bin/hermes-restore
    echo "  - Installed: hermes-restore"
fi

# Setup rclone for R2 if credentials file exists
if [ -f "/root/r2-credentials.env" ]; then
    echo ""
    echo "[Optional] Configuring rclone for Cloudflare R2..."
    source /root/r2-credentials.env

    # Create rclone config for R2
    mkdir -p /root/.config/rclone
    cat > /root/.config/rclone/rclone.conf << EOF
[r2]
type = s3
provider = Cloudflare
access_key_id = ${R2_ACCESS_KEY_ID}
secret_access_key = ${R2_SECRET_ACCESS_KEY}
endpoint = ${R2_ENDPOINT}
acl = private
EOF
    echo "  - rclone configured for R2 remote 'r2'"
    echo "  - Bucket: ${R2_BUCKET:-hermes-backups}"
fi

# Setup firewall (ufw)
echo "[8/8] Configuring firewall..."
if command -v ufw &> /dev/null; then
    ufw default deny incoming
    ufw default allow outgoing
    ufw allow ssh
    # Deny HTTP/HTTPS (not needed for gateway mode)
    ufw --force enable
    echo "UFW firewall enabled - SSH allowed, HTTP/HTTPS denied"
else
    echo "UFW not installed, skipping firewall setup"
fi

echo ""
echo "=========================================="
echo "Setup Complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo ""
echo "1. Configure rclone for Cloudflare R2 backups:"
echo "   Create /root/r2-credentials.env with:"
echo "     R2_ACCESS_KEY_ID=your_access_key"
echo "     R2_SECRET_ACCESS_KEY=your_secret_key"
echo "     R2_ENDPOINT=https://YOUR_ACCOUNT_ID.r2.cloudflarestorage.com"
echo "     R2_BUCKET=hermes-backups"
echo "   Then run: rclone config (or re-run this script)"
echo ""
echo "2. Add GitHub Secrets (in your repo settings):"
echo "   - VPS_HOST: $(curl -s ifconfig.me 2>/dev/null || echo 'your-server-ip')"
echo "   - VPS_USER: root"
echo "   - SSH_PRIVATE_KEY: (your SSH private key)"
echo "   - OPENROUTER_API_KEY: (your API key)"
echo "   - DISCORD_TOKEN: (optional, for Discord integration)"
echo ""
echo "3. First deployment:"
echo "   Push to GitHub and watch the Actions tab, or:"
echo "   cd $INSTALL_DIR && docker compose up -d --build"
echo ""
echo "4. Setup messaging platform:"
echo "   docker exec -it hermes-agent hermes gateway setup"
echo ""
echo "5. Add automated backups to crontab:"
echo "   crontab -e"
echo "   Add: 0 3 * * * /usr/local/bin/hermes-backup >> /var/log/hermes-backup.log 2>&1"
echo ""
echo "Useful commands:"
echo "  hermes-backup        - Run backup manually"
echo "  hermes-restore       - List and restore from backups"
echo "  docker logs -f hermes-agent  - View logs"
echo "  docker exec -it hermes-agent hermes doctor  - Health check"
echo ""
