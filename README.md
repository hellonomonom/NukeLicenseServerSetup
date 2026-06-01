# Nuke Floating License Server Setup

Cross-platform setup for running a **Foundry RLM floating license server** that serves Nuke (and other Foundry products) to Windows and macOS clients on the same network.

---

## Overview

Foundry uses **RLM (Reprise License Manager)** for floating licenses. A single license server machine runs two daemons:

| Daemon | Role | Default Port |
|--------|------|-------------|
| `rlm` / `rlm.exe` | Main RLM daemon (manages check-in/out) | **5053** |
| `foundry` / `foundry.exe` | Foundry ISV daemon | **4101** |

Clients on Windows and macOS point to this server via `4101@<server-hostname>`.

---

## Repository Layout

```
NukeLicenseServerSetup/
├── server/
│   ├── bin/                   # Place RLM + Foundry binaries here (gitignored)
│   ├── licenses/              # Place your .lic file here (gitignored)
│   ├── foundry.opt            # RLM options file (logging, access control)
│   ├── windows/
│   │   ├── install-service.ps1    # Install RLM as a Windows Service
│   │   └── uninstall-service.ps1  # Remove the service
│   └── macos/
│       ├── install.sh             # Install RLM as a launchd daemon
│       ├── uninstall.sh           # Remove the daemon
│       └── com.foundry.rlm.plist  # launchd service definition
└── client/
    ├── windows/
    │   └── configure-client.ps1   # Set FOUNDRY_LICENSE_FILE system-wide
    └── macos/
        └── configure-client.sh    # Set FOUNDRY_LICENSE_FILE system-wide
```

---

## Prerequisites

### 1 — Get your floating license file from Foundry

1. Log in to [https://licensing.foundry.com](https://licensing.foundry.com).
2. Activate a **Floating** license for Nuke.
3. Download the generated `.lic` file. It will look like:

```
HOST <server-hostname> <server-MAC> 5053
ISV foundry port=4101
LICENSE nuke_r nuke 7.0 permanent 5 share=h min_checkout=1 \
    _ck=xxxxxxxxxxxx sig="xxxx..."
```

4. Place the file at `server/licenses/foundry.lic` (this path is gitignored).

> **Important:** The `HOST` line must contain the **exact hostname** of the machine that will run the server, plus its Ethernet MAC address. If you need to change the server machine, re-host the license on the Foundry portal first.

### 2 — Download RLM binaries from Foundry

Foundry distributes the RLM server binaries from:
[https://www.foundry.com/licensing/fleet](https://www.foundry.com/licensing/fleet)

Download the **License Utilities** package for your server OS. Extract and place these files into `server/bin/`:

| File | Platform |
|------|----------|
| `rlm.exe`, `foundry.exe`, `rlmutil.exe` | Windows |
| `rlm`, `foundry`, `rlmutil` | macOS |

The `bin/` directory is gitignored so binaries are never committed.

---

## Server Setup

### Windows Server

Open **PowerShell as Administrator** in the `server/windows/` directory:

```powershell
# Install RLM as a Windows Service (starts automatically on boot)
.\install-service.ps1
```

To remove the service:
```powershell
.\uninstall-service.ps1
```

Manual start/stop without installing as a service:
```powershell
Start-Process -FilePath "..\bin\rlm.exe" `
  -ArgumentList "-c ..\licenses\foundry.lic -dlog ..\rlm.log -o ..\foundry.opt" `
  -NoNewWindow
```

**Firewall:** Allow inbound TCP on ports **5053** and **4101** on the server machine:
```powershell
New-NetFirewallRule -DisplayName "Foundry RLM" -Direction Inbound -Protocol TCP -LocalPort 5053,4101 -Action Allow
```

---

### macOS Server

```bash
# Make scripts executable
chmod +x server/macos/install.sh server/macos/uninstall.sh

# Install as a launchd daemon (requires sudo, runs at boot)
sudo server/macos/install.sh
```

To remove the daemon:
```bash
sudo server/macos/uninstall.sh
```

**Firewall:** macOS Application Firewall usually allows outbound connections. If you have the firewall enabled, add `rlm` and `foundry` as allowed applications in **System Settings → Network → Firewall → Options**.

---

## Client Setup

### Windows Client

Run as **Administrator**:
```powershell
# Replace SERVER_HOSTNAME with the license server's hostname or IP
.\client\windows\configure-client.ps1 -ServerHost "license-server"
```

This sets the `FOUNDRY_LICENSE_FILE` system environment variable to `4101@license-server`.

Alternatively, set manually:
```powershell
[System.Environment]::SetEnvironmentVariable(
    "FOUNDRY_LICENSE_FILE", "4101@license-server", "Machine"
)
```

You **must log out and back in** (or reboot) for the new environment variable to take effect for all applications.

---

### macOS Client

```bash
chmod +x client/macos/configure-client.sh

# Replace license-server with the server hostname or IP
sudo ./client/macos/configure-client.sh license-server
```

This creates `/etc/launchd.conf` entries and a `foundry.lic` pointer file in the standard Foundry location.

Alternatively, you can manually create a pointer file at `~/.foundry/foundry.lic`:
```
SERVER license-server ANY 5053
USE_SERVER
```

---

## Verifying the Server

From the server machine, use `rlmutil` to check status:

```bash
# macOS / Linux
./server/bin/rlmutil rlmstat -a -c 5053@localhost

# Windows (PowerShell)
& ".\server\bin\rlmutil.exe" rlmstat -a -c 5053@localhost
```

You should see the `nuke` license listed with available seats.

From a **client** machine, verify connectivity:
```bash
# Replace license-server with actual hostname
rlmutil rlmstat -a -c 5053@license-server
```

---

## Options File (`server/foundry.opt`)

The `foundry.opt` file controls logging, access, and timeouts. See `server/foundry.opt` for the full template with comments.

Common settings:

| Directive | Example | Effect |
|-----------|---------|--------|
| `TIMEOUT` | `TIMEOUT nuke 600` | Return idle license after 600 s |
| `DEBUGLOG` | `DEBUGLOG +/var/log/rlm-debug.log` | Verbose debug log |
| `INCLUDE` | `INCLUDE nuke USER alice` | Restrict product to specific users |
| `EXCLUDE` | `EXCLUDE nuke HOST workstation-99` | Deny access from a host |
| `MAX_ROAM_COUNT` | `MAX_ROAM_COUNT nuke 2` | Limit roaming seats |

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| Nuke says "License not found" | Wrong hostname in `FOUNDRY_LICENSE_FILE` | Check hostname / IP; try IP instead of name |
| "License server not responding" | Firewall blocking port 4101 or 5053 | Open TCP 4101 + 5053 on server |
| "Wrong server" / hostid mismatch | License bound to different MAC | Re-host on Foundry portal |
| rlm refuses to start | Port already in use | `netstat -an | grep 5053`; kill the occupying process |
| Clients on Mac can't connect | mDNS hostname not resolving across subnets | Use the server's static IP instead of hostname |

---

---

## Running on a QNAP NAS (Docker / Container Station)

A QNAP NAS is an excellent choice for a license server — always on, low power, and available before workstations boot.

### Requirements

- **x86_64 QNAP only** (Intel Celeron, Core, Ryzen, Xeon). Foundry does not ship ARM Linux binaries, so ARM-based QNAP models (TS-x30/x33 etc.) are not supported.
- QTS 5.0+ with **Container Station** installed (free, from the App Center).
- At least 256 MB free RAM (RLM itself uses ~20 MB).

### ⚠️ MAC address — read this first

Foundry licenses are locked to a MAC address. Docker containers get a random MAC by default, which changes on every rebuild — breaking your license. You **must** set a fixed MAC address in `docker-compose.yml` and register the same MAC when activating the license on [licensing.foundry.com](https://licensing.foundry.com).

Choose any locally-administered MAC (second nibble = 2, 6, A, or E). Example: `02:ab:cd:12:34:56`

### Step-by-step setup

**1. Get the Linux binaries**

Download the Foundry Licensing Utility `.deb` from [foundry.com/licensing/tools](https://www.foundry.com/licensing/tools) and extract the three binaries (`rlm`, `foundry`, `rlmutil`) into `docker/bin/`. See `docker/bin/README.md` for full extraction instructions.

**2. Edit `docker/docker-compose.yml`**

Replace both instances of `02:xx:xx:xx:xx:xx` with your chosen fixed MAC address.

**3. Get your license file**

On [licensing.foundry.com](https://licensing.foundry.com), activate a **floating** license and enter:
- Server hostname: the QNAP's hostname (or any name you like — clients will use this)
- Host ID / MAC: the fixed MAC you chose above (e.g. `02ab.cd12.3456` — Foundry strips colons)

Place the downloaded `.lic` file at `server/licenses/foundry.lic`.

**4. Deploy on the QNAP**

Option A — via QNAP Container Station UI:
1. Open Container Station → **Create**
2. Upload `docker/docker-compose.yml` and the `docker/` folder, or clone the repo to the NAS.

Option B — via SSH (recommended for first-time setup):

```bash
# SSH into the QNAP
ssh admin@<qnap-ip>

# Clone or copy the repo to the NAS (e.g. to a shared folder)
cd /share/homes/admin/NukeLicenseServerSetup

# Build and start the container
docker compose -f docker/docker-compose.yml up -d --build
```

**5. Open firewall ports on the QNAP**

In QTS: Control Panel → Security → Firewall → Add Rule
- Protocol: TCP
- Ports: `5053`, `4101`
- Source: your subnet (e.g. `192.168.1.0/24`)

**6. Verify**

```bash
# From the QNAP itself
docker exec foundry-rlm /opt/foundry-rlm/rlmutil rlmstat -a -c 5053@localhost

# From a client machine
rlmutil rlmstat -a -c 5053@<qnap-ip>
```

### Updating the container

```bash
docker compose -f docker/docker-compose.yml pull   # (if using a registry)
docker compose -f docker/docker-compose.yml up -d --build --force-recreate
```

The fixed `mac_address` in `docker-compose.yml` guarantees your license keeps working after updates.

---

## Port Reference

| Port | Daemon | Direction |
|------|--------|-----------|
| 5053/TCP | `rlm` | Clients → Server |
| 4101/TCP | `foundry` ISV | Clients → Server |

Both ports must be open **inbound** on the server machine.

---

## License

This repository contains only setup scripts and templates — no Foundry software or license keys.
Foundry software is subject to [Foundry's EULA](https://www.foundry.com/legal/end-user-license-agreement).
