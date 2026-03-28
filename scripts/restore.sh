#!/bin/bash
set -e

# =============================================================================
# Hermes Agent Restore Script
# Restores hermes-agent data from a Google Drive backup
# =============================================================================

# Configuration
REMOTE="${RCLONE_REMOTE:-gdrive}"
REMOTE_PATH="${REMOTE_BACKUP_PATH:-hermes-backups}"
LOCAL_BACKUP_DIR="${LOCAL_BACKUP_DIR:-/tmp/hermes-backups}"
VOLUME_NAME="${HERMES_VOLUME:-hermes-agent_hermes_data}"
CONTAINER_NAME="${HERMES_CONTAINER:-hermes-agent}"
COMPOSE_DIR="${HERMES_COMPOSE_DIR:-/opt/hermes-agent}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check arguments
if [ $# -eq 0 ]; then
    echo "Usage: $0 <backup-name>"
    echo ""
    echo "Available backups:"
    rclone ls "$REMOTE:$REMOTE_PATH/" | sort || exit 1
    exit 0
fi

BACKUP_NAME="$1"

# Check if backup exists on Google Drive
if ! rclone ls "$REMOTE:$REMOTE_PATH/" | grep -q "$BACKUP_NAME"; then
    log_error "Backup '$BACKUP_NAME' not found on Google Drive"
    echo ""
    echo "Available backups:"
    rclone ls "$REMOTE:$REMOTE_PATH/" | sort
    exit 1
fi

# Download backup
log_info "Downloading backup from Google Drive..."
mkdir -p "$LOCAL_BACKUP_DIR"

rclone copy "$REMOTE:$REMOTE_PATH/$BACKUP_NAME" "$LOCAL_BACKUP_DIR/" || {
    log_error "Failed to download backup"
    exit 1
}

# Verify downloaded file
if [ ! -f "$LOCAL_BACKUP_DIR/$BACKUP_NAME" ]; then
    log_error "Download failed - file not found"
    exit 1
fi

BACKUP_SIZE=$(du -h "$LOCAL_BACKUP_DIR/$BACKUP_NAME" | cut -f1)
log_info "Downloaded: $BACKUP_SIZE"

# Stop container
log_info "Stopping hermes-agent container..."
cd "$COMPOSE_DIR"
docker compose down || {
    log_warn "Failed to stop container cleanly"
}

# Restore volume
log_info "Restoring data from backup..."

# Clear existing data from volume
log_info "Clearing existing volume data..."
docker run --rm \
    -v "$VOLUME_NAME:/data" \
    ubuntu:22.04 \
    bash -c "rm -rf /data/*" 2>/dev/null || true

# Extract backup into volume
log_info "Extracting backup..."
docker run --rm \
    -v "$VOLUME_NAME:/data" \
    -v "$LOCAL_BACKUP_DIR:/backup" \
    ubuntu:22.04 \
    bash -c "cd /data && tar xzf /backup/$BACKUP_NAME" || {
    log_error "Failed to extract backup"
    rm -f "$LOCAL_BACKUP_DIR/$BACKUP_NAME"
    exit 1
}

# Clean up downloaded backup
rm -f "$LOCAL_BACKUP_DIR/$BACKUP_NAME"

# Start container
log_info "Starting hermes-agent container..."
cd "$COMPOSE_DIR"
docker compose up -d

# Wait for container to start
log_info "Waiting for container to start..."
sleep 10

# Verify container is running
if docker ps | grep -q "$CONTAINER_NAME"; then
    log_info "✅ Restore complete! Container is running."
    log_info "Check logs with: docker logs -f $CONTAINER_NAME"
else
    log_error "❌ Container failed to start after restore"
    log_error "Check logs with: docker logs $CONTAINER_NAME"
    exit 1
fi
