#!/bin/bash

# ============================================================
#  Janus - Docker Container Auto-Updater
#  https://github.com/YOUR_USERNAME/janus
# ============================================================

# -- Configuration (set via environment variables) -----------
INTERVAL=${JANUS_INTERVAL:-86400}       # Seconds between checks (default: 24h)
CLEANUP=${JANUS_CLEANUP:-true}          # Remove old images after update
LOG_LEVEL=${JANUS_LOG_LEVEL:-info}      # Logging level: info or debug
SKIP=${JANUS_SKIP:-""}                  # Comma-separated list of containers to skip

# -- Helpers -------------------------------------------------
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

debug() {
    if [ "$LOG_LEVEL" = "debug" ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [DEBUG] $1"
    fi
}

is_skipped() {
    local name=$1
    IFS=',' read -ra SKIP_LIST <<< "$SKIP"
    for skip in "${SKIP_LIST[@]}"; do
        if [ "$(echo "$skip" | tr -d ' ')" = "$name" ]; then
            return 0
        fi
    done
    return 1
}

# -- Banner --------------------------------------------------
echo ""
echo "  ╔════════════════════════════════════╗"
echo "  ║           J A N U S               ║"
echo "  ║   Docker Container Auto-Updater   ║"
echo "  ╚════════════════════════════════════╝"
echo ""
log "Janus started"
log "Update interval : ${INTERVAL} seconds"
log "Auto cleanup    : ${CLEANUP}"
log "Skip containers : ${SKIP:-none}"
echo ""

# -- Main loop -----------------------------------------------
while true; do

    log "-------------------------------------------"
    log "Starting update check..."
    log "-------------------------------------------"

    updated=0
    skipped=0
    failed=0
    uptodate=0

    # Get all running containers
    containers=$(docker ps --format '{{.Names}}')

    if [ -z "$containers" ]; then
        log "No running containers found."
    fi

    for container in $containers; do

        # Skip janus itself
        if [ "$container" = "janus" ]; then
            debug "Skipping self (janus)"
            continue
        fi

        # Check skip list
        if is_skipped "$container"; then
            log "[$container] Skipping (in JANUS_SKIP list)"
            skipped=$((skipped + 1))
            continue
        fi

        # Get the image name
        image=$(docker inspect --format='{{.Config.Image}}' "$container" 2>/dev/null)
        if [ -z "$image" ]; then
            log "[$container] Could not determine image - skipping"
            failed=$((failed + 1))
            continue
        fi

        debug "[$container] Image: $image"

        # Record current image digest
        current_digest=$(docker inspect --format='{{.Image}}' "$container" 2>/dev/null)

        # Pull latest image
        log "[$container] Pulling latest image ($image)..."
        if ! docker pull "$image" > /dev/null 2>&1; then
            log "[$container] Failed to pull image - skipping"
            failed=$((failed + 1))
            continue
        fi

        # Get new digest
        new_digest=$(docker inspect --format='{{.Id}}' "$image" 2>/dev/null)

        if [ "$current_digest" != "$new_digest" ]; then
            log "[$container] Update found! Restarting..."
            docker restart "$container" > /dev/null 2>&1
            log "[$container] Restarted successfully ✓"
            updated=$((updated + 1))
        else
            debug "[$container] Already up to date"
            uptodate=$((uptodate + 1))
        fi

    done

    # Cleanup old images
    if [ "$CLEANUP" = "true" ]; then
        log "Cleaning up unused images..."
        docker image prune -f > /dev/null 2>&1
        log "Cleanup done ✓"
    fi

    log "-------------------------------------------"
    log "Update check complete!"
    log "  Updated    : $updated"
    log "  Up to date : $uptodate"
    log "  Skipped    : $skipped"
    log "  Failed     : $failed"
    log "-------------------------------------------"
    log "Next check in ${INTERVAL} seconds..."
    echo ""

    sleep "$INTERVAL"

done
