#!/usr/bin/env bash
# configure-client.sh — Point this macOS machine at the Foundry RLM server
#
# Usage:
#   sudo ./configure-client.sh <server-hostname-or-ip>
#
# Examples:
#   sudo ./configure-client.sh 192.168.1.50
#   sudo ./configure-client.sh license-server.local
#
# What this script does:
#   1. Writes a foundry.lic pointer file to ~/.foundry/ (current user)
#      and /Library/Application Support/The Foundry/RLM/ (all users).
#   2. Creates a launchd env plist so GUI apps launched by the window manager
#      inherit FOUNDRY_LICENSE_FILE at login.
#   3. Appends the export to /etc/profile and /etc/zshrc for shell sessions.

set -euo pipefail

SERVER_HOST="${1:-}"
RLM_PORT=5053
ISV_PORT=4101

if [[ -z "${SERVER_HOST}" ]]; then
    echo "Usage: sudo $0 <server-hostname-or-ip>" >&2
    exit 1
fi

if [[ "$(id -u)" -ne 0 ]]; then
    echo "ERROR: Run this script with sudo." >&2
    exit 1
fi

LICENSE_VALUE="${ISV_PORT}@${SERVER_HOST}"
POINTER_CONTENT="SERVER ${SERVER_HOST} ANY ${RLM_PORT}
USE_SERVER"

echo "Configuring Foundry license client → ${LICENSE_VALUE}"

# ---------------------------------------------------------------------------
# 1. foundry.lic pointer files
# ---------------------------------------------------------------------------

# Per-user location (uses the SUDO_USER's home, not root's)
REAL_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "")}"
if [[ -n "${REAL_USER}" ]]; then
    USER_HOME="$(eval echo "~${REAL_USER}")"
    USER_FOUNDRY_DIR="${USER_HOME}/.foundry"
    mkdir -p "${USER_FOUNDRY_DIR}"
    echo "${POINTER_CONTENT}" > "${USER_FOUNDRY_DIR}/foundry.lic"
    chown -R "${REAL_USER}" "${USER_FOUNDRY_DIR}"
    echo "  Wrote: ${USER_FOUNDRY_DIR}/foundry.lic"
fi

# Machine-wide location (all users)
MACHINE_FOUNDRY_DIR="/Library/Application Support/The Foundry/RLM"
mkdir -p "${MACHINE_FOUNDRY_DIR}"
echo "${POINTER_CONTENT}" > "${MACHINE_FOUNDRY_DIR}/foundry.lic"
chmod 644 "${MACHINE_FOUNDRY_DIR}/foundry.lic"
echo "  Wrote: ${MACHINE_FOUNDRY_DIR}/foundry.lic"

# ---------------------------------------------------------------------------
# 2. launchd environment variable (picked up by GUI apps at login)
#    /Library/LaunchAgents/ plist sets env for all users' GUI sessions.
# ---------------------------------------------------------------------------
LAUNCH_AGENT_DIR="/Library/LaunchAgents"
PLIST_PATH="${LAUNCH_AGENT_DIR}/com.foundry.licenseenv.plist"

mkdir -p "${LAUNCH_AGENT_DIR}"

cat > "${PLIST_PATH}" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
    "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.foundry.licenseenv</string>

    <key>ProgramArguments</key>
    <array>
        <string>/bin/launchctl</string>
        <string>setenv</string>
        <string>FOUNDRY_LICENSE_FILE</string>
        <string>${LICENSE_VALUE}</string>
    </array>

    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
PLIST

chmod 644 "${PLIST_PATH}"
chown root:wheel "${PLIST_PATH}"
echo "  Wrote: ${PLIST_PATH}"

# Load the agent immediately if possible (in a user session context)
launchctl load "${PLIST_PATH}" 2>/dev/null || true

# ---------------------------------------------------------------------------
# 3. Shell profiles (/etc/profile, /etc/zshrc) — for Terminal / SSH sessions
# ---------------------------------------------------------------------------
EXPORT_LINE="export FOUNDRY_LICENSE_FILE=\"${LICENSE_VALUE}\"  # Foundry RLM"

for profile_file in /etc/profile /etc/zshrc; do
    if [[ -f "${profile_file}" ]]; then
        # Remove any old Foundry license line first
        sed -i '' '/FOUNDRY_LICENSE_FILE.*Foundry RLM/d' "${profile_file}" 2>/dev/null || true
    fi
    echo "${EXPORT_LINE}" >> "${profile_file}"
    echo "  Updated: ${profile_file}"
done

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
echo "Configuration complete."
echo ""
echo "  FOUNDRY_LICENSE_FILE = ${LICENSE_VALUE}"
echo ""
echo "Log out and log back in for GUI applications to pick up the new"
echo "environment variable, or run in your current shell:"
echo "  export FOUNDRY_LICENSE_FILE=\"${LICENSE_VALUE}\""
echo ""
echo "To verify the server is reachable (requires rlmutil on PATH):"
echo "  rlmutil rlmstat -a -c ${RLM_PORT}@${SERVER_HOST}"
