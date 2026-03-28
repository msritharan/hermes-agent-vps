#!/bin/bash
set -e

# =============================================================================
# Hermes Agent Backup Script
# Backs up the hermes-agent data volume to Google Drive using rclone
# =============================================================================

# Configuration
BACKUP_NAME="hermes-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
REMOTE="${RCLONE_REMOTE:-gdrive}"
REMOTE_PATH="${REMOTE_BACKUP_PATH:-hermes-backups}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"
LOCAL_BACKUP_DIR="${LOCAL_BACKUP_DIR:-/tmp/hermes-backups}"
VOLUME_NAME="${HERMES_VOLUME:-hermes-agent_hermes_data}"
CONTAINER_NAME="${HERMES_CONTAINER:-hermes-agent}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if Docker is running
if ! docker info >/dev/null 2>&1; then
    log_error "Docker is not running"
    exit 1
fi

# Check if container exists
if ! docker ps -a | grep -q "$CONTAINER_NAME"; then
    log_error "Container $CONTAINER_NAME not found"
    exit 1
fi

# Check if rclone is installed
if ! command -v rclone &> /dev/null; then
    log_error "rclone is not installed. Install with: curl https://rclone.org/install.sh | sudo bash"
    exit 1
fi

# Check rclone remote configuration
if ! rclone listremotes | grep -q "^${REMOTE}:"; then
    log_error "Rclone remote '${REMOTE}' not configured"
    log_error "Configure with: rclone config"
    exit 1
fi

# Create temp backup directory
mkdir -p "$LOCAL_BACKUP_DIR"

# Backup Docker volume to tar.gz
log_info "Creating backup: $BACKUP_NAME"

# Check if container is running
if docker ps | grep -q "$CONTAINER_NAME"; then
    # Container is running - backup from volume
    docker run --rm \
        --volumes-from "$CONTAINER_NAME" \
        -v "$LOCAL_BACKUP_DIR:/backup" \
        ubuntu:22.04 \
        tar czf "/backup/$BACKUP_NAME" -C /home/hermes .hermes 2>/dev/null || {
        log_error "Failed to create backup from container"
        exit 1
    }
else
    # Container not running - backup directly from volume
    log_warn "Container not running, backing up volume directly"
    docker run --rm \
        -v "$VOLUME_NAME:/data" \
        -v "$LOCAL_BACKUP_DIR:/backup" \
        ubuntu:22.04 \
        tar czf "/backup/$BACKUP_NAME" -C /data . 2>/dev/null || {
        log_error "Failed to create backup from volume"
        exit 1
    }
fi

# Verify backup was created
if [ ! -f "$LOCAL_BACKUP_DIR/$BACKUP_NAME" ]; then
    log_error "Backup file was not created"
    exit 1
fi

BACKUP_SIZE=$(du -h "$LOCAL_BACKUP_DIR/$BACKUP_NAME" | cut -f1)
log_info "Backup created: $BACKUP_SIZE"

# Upload to Google Drive
log_info "Uploading to Google Drive ($REMOTE:$REMOTE_PATH)..."
if rclone copy "$LOCAL_BACKUP_DIR/$BACKUP_NAME" "$REMOTE:$REMOTE_PATH/"; then
    log_info "Upload complete"
else
    log_error "Upload failed"
    rm -f "$LOCAL_BACKUP_DIR/$BACKUP_NAME"
    exit 1
fi

# Clean up local backup
rm -f "$LOCAL_BACKUP_DIR/$BACKUP_NAME"

# Delete old backups (keep last $RETENTION_DAYS)
log_info "Cleaning up old backups (retention: $RETENTION_DAYS days)..."
rclone delete "$REMOTE:$REMOTE_PATH/" --min-age "${RETENTION_DAYS}d" --include "*.tar.gz" || {
    log_warn "Failed to cleanup old backups (this is not critical)"
}

# List current backups
log_info "Current backups on Google Drive:"
rclone ls "$REMOTE:$REMOTE_PATH/" | sort || log_warn "Could not list backups"

log_info "✅ Backup complete: $BACKUP_NAME ($BACKUP_SIZE)"
