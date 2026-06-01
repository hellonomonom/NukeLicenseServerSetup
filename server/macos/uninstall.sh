#!/usr/bin/env bash
# uninstall.sh — Remove the Foundry RLM launchd daemon

set -euo pipefail

LABEL="com.foundry.rlm"
PLIST_DST="/Library/LaunchDaemons/com.foundry.rlm.plist"
LOG_DIR="/var/log/foundry-rlm"

if [[ "$(id -u)" -ne 0 ]]; then
    echo "ERROR: This script must be run as root (sudo)." >&2
    exit 1
fi

if launchctl list 2>/dev/null | grep -q "${LABEL}"; then
    echo "Unloading daemon ${LABEL}..."
    launchctl unload -w "${PLIST_DST}" 2>/dev/null || true
    sleep 2
    echo "Daemon unloaded."
else
    echo "Daemon ${LABEL} was not loaded – skipping unload."
fi

if [[ -f "${PLIST_DST}" ]]; then
    echo "Removing plist ${PLIST_DST}..."
    rm -f "${PLIST_DST}"
    echo "Plist removed."
else
    echo "Plist ${PLIST_DST} not found – skipping."
fi

echo ""
echo "Uninstall complete."
echo ""
echo "Log files are preserved at ${LOG_DIR}/ – remove manually if desired:"
echo "  sudo rm -rf ${LOG_DIR}"
