#!/usr/bin/env bash
# install.sh — Install Foundry RLM as a macOS launchd daemon
#
# Usage (from the repo root):
#   sudo server/macos/install.sh
#
# Requirements:
#   - server/bin/rlm and server/bin/foundry must exist (downloaded from Foundry)
#   - server/licenses/*.lic must exist (your Foundry license file)
#
# The daemon runs as root so it can bind to low ports if needed and survives
# user logout. Logs go to /var/log/foundry-rlm/.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

BIN_DIR="${SERVER_DIR}/bin"
LIC_DIR="${SERVER_DIR}/licenses"
OPT_FILE="${SERVER_DIR}/foundry.opt"
LOG_DIR="/var/log/foundry-rlm"
PLIST_SRC="${SCRIPT_DIR}/com.foundry.rlm.plist"
PLIST_DST="/Library/LaunchDaemons/com.foundry.rlm.plist"
LABEL="com.foundry.rlm"

# ---------------------------------------------------------------------------
# Pre-flight checks
# ---------------------------------------------------------------------------
if [[ "$(id -u)" -ne 0 ]]; then
    echo "ERROR: This script must be run as root (sudo)." >&2
    exit 1
fi

if [[ ! -x "${BIN_DIR}/rlm" ]]; then
    echo "ERROR: ${BIN_DIR}/rlm not found or not executable." >&2
    echo "       Download the Foundry License Utilities for macOS from:" >&2
    echo "       https://www.foundry.com/licensing/fleet" >&2
    exit 1
fi

# Find .lic file
LIC_FILE=""
for f in "${LIC_DIR}"/*.lic; do
    [[ -e "$f" ]] && LIC_FILE="$f" && break
done

if [[ -z "${LIC_FILE}" ]]; then
    echo "ERROR: No .lic file found in ${LIC_DIR}." >&2
    echo "       Place your Foundry floating license file there first." >&2
    exit 1
fi

echo "Using license file: ${LIC_FILE}"

# ---------------------------------------------------------------------------
# Create log directory
# ---------------------------------------------------------------------------
mkdir -p "${LOG_DIR}"
chmod 755 "${LOG_DIR}"

# ---------------------------------------------------------------------------
# Stop and unload existing daemon if present
# ---------------------------------------------------------------------------
if launchctl list 2>/dev/null | grep -q "${LABEL}"; then
    echo "Unloading existing daemon ${LABEL}..."
    launchctl unload "${PLIST_DST}" 2>/dev/null || true
    sleep 2
fi

# ---------------------------------------------------------------------------
# Write the plist with resolved absolute paths
# ---------------------------------------------------------------------------
OPT_ARGS=""
if [[ -f "${OPT_FILE}" ]]; then
    OPT_ARGS="        <string>-o</string>
        <string>${OPT_FILE}</string>"
fi

cat > "${PLIST_DST}" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
    "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${LABEL}</string>

    <key>ProgramArguments</key>
    <array>
        <string>${BIN_DIR}/rlm</string>
        <string>-c</string>
        <string>${LIC_FILE}</string>
        <string>-dlog</string>
        <string>${LOG_DIR}/rlm-debug.log</string>
        <string>-nows</string>
$([ -n "${OPT_ARGS}" ] && echo "${OPT_ARGS}")
    </array>

    <!-- Restart automatically if it crashes -->
    <key>KeepAlive</key>
    <true/>

    <!-- Start at boot, before user login -->
    <key>RunAtLoad</key>
    <true/>

    <key>StandardOutPath</key>
    <string>${LOG_DIR}/rlm-stdout.log</string>

    <key>StandardErrorPath</key>
    <string>${LOG_DIR}/rlm-stderr.log</string>

    <!-- Give the network stack time to come up -->
    <key>ThrottleInterval</key>
    <integer>10</integer>
</dict>
</plist>
PLIST

chmod 644 "${PLIST_DST}"
chown root:wheel "${PLIST_DST}"

# ---------------------------------------------------------------------------
# Load and start the daemon
# ---------------------------------------------------------------------------
echo "Loading daemon ${LABEL}..."
launchctl load -w "${PLIST_DST}"
sleep 3

if launchctl list 2>/dev/null | grep -q "${LABEL}"; then
    echo ""
    echo "SUCCESS: Foundry RLM daemon is running." 
    echo ""
    echo "Log files: ${LOG_DIR}/"
    echo ""
    echo "Verify with:"
    echo "  ${BIN_DIR}/rlmutil rlmstat -a -c 5053@localhost"
else
    echo "WARNING: Daemon does not appear to be running. Check logs:"
    echo "  cat ${LOG_DIR}/rlm-stderr.log"
    exit 1
fi
