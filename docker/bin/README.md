# docker/bin/

Place the **Linux x86_64** Foundry RLM binaries here.

These are **different** from the Windows/macOS binaries in `server/bin/`.

## How to get them

### Option A — Extract from the FLU .deb package (easiest)

1. Download `FoundryLicensingUtility_X.Y.Z.deb` from
   [foundry.com/licensing/tools](https://www.foundry.com/licensing/tools)
   → select "Linux Debian".

2. Extract the binaries without installing:

```bash
# On any Linux machine (or WSL on Windows):
dpkg-deb -x FoundryLicensingUtility_X.Y.Z.deb /tmp/flu

# The server binaries land at:
ls /tmp/flu/usr/local/foundry/LicensingTools/bin/RLM/
# → rlm   foundry   rlmutil   (and more)

# Copy the three you need into docker/bin/:
cp /tmp/flu/usr/local/foundry/LicensingTools/bin/RLM/rlm      docker/bin/
cp /tmp/flu/usr/local/foundry/LicensingTools/bin/RLM/foundry  docker/bin/
cp /tmp/flu/usr/local/foundry/LicensingTools/bin/RLM/rlmutil  docker/bin/
```

### Option B — Extract from the .rpm package

```bash
# Requires rpm2cpio (install via: sudo apt install rpm2cpio)
mkdir /tmp/flu-rpm && cd /tmp/flu-rpm
rpm2cpio ~/Downloads/FoundryLicensingUtility_X.Y.Z.rpm | cpio -idmv
# Binaries are under ./usr/local/foundry/LicensingTools/bin/RLM/
```

### Option C — Extract from the AppImage

```bash
chmod +x FoundryLicensingUtility_X.Y.Z.AppImage
./FoundryLicensingUtility_X.Y.Z.AppImage --appimage-extract
# Binaries are under squashfs-root/usr/local/foundry/LicensingTools/bin/RLM/
```

## Files expected here

| File | Description |
|------|-------------|
| `rlm` | Main RLM daemon |
| `foundry` | Foundry ISV daemon |
| `rlmutil` | CLI utility (for `rlmstat` and friends) |

## Important

- These are **Linux x86_64** ELF binaries — do not mix with Windows `.exe` files.
- This directory is gitignored; binaries must never be committed.
- Your QNAP NAS must be **Intel/AMD x86_64** (e.g. Celeron, Core, Ryzen).
  ARM-based QNAP models (TS-x30, TS-x33, etc.) are **not supported** because
  Foundry does not ship ARM Linux binaries for RLM.
