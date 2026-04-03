#!/bin/bash
set -e

# =============================================================================
# VPS Setup Script for Hermes Agent
# Run this on a fresh Hetzner VPS to set up Docker and the environment
# =============================================================================

REPO_URL="${REPO_URL:-https://github.com/nousresearch/hermes-agent.git}"
INSTALL_DIR="${INSTALL_DIR:-/opt/hermes-agent}"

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
echo "[1/7] Updating system packages..."
apt-get update && apt-get upgrade -y

# Install required packages
echo "[2/7] Installing required packages..."
apt-get install -y \
    git \
    curl \
    ca-certificates \
    gnupg \
    lsb-release

# Install Docker
echo "[3/7] Installing Docker..."
if ! command -v docker &> /dev/null; then
    curl -fsSL https://get.docker.com | sh
    systemctl enable docker
    systemctl start docker
else
    echo "Docker already installed, skipping..."
fi

# Create directories
echo "[4/7] Creating directory structure..."
mkdir -p "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR/data"

# Clone repository
echo "[5/7] Cloning hermes-agent repository..."
if [ -d "$INSTALL_DIR/.git" ]; then
    echo "Repository already exists, updating..."
    cd "$INSTALL_DIR"
    git pull origin main || true
else
    rm -rf "$INSTALL_DIR"/*
    git clone "$REPO_URL" "$INSTALL_DIR"
fi

# Setup firewall (ufw)
echo "[6/7] Configuring firewall..."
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
echo "1. Enable Hetzner Snapshots:"
echo "   - Hetzner Cloud Console → Your Server → Snapshots"
echo "   - Enable automatic snapshots with desired retention"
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
echo "Useful commands:"
echo "  docker logs -f hermes-agent  - View logs"
echo "  docker exec -it hermes-agent hermes doctor  - Health check"
echo ""
