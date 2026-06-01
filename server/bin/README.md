# server/bin/

Place the Foundry RLM binaries here. Download from:
https://www.foundry.com/licensing/fleet  →  "License Utilities"

## Required files

### Windows server
| File | Description |
|------|-------------|
| `rlm.exe` | Main RLM daemon |
| `foundry.exe` | Foundry ISV daemon |
| `rlmutil.exe` | CLI status/admin tool |

### macOS server
| File | Description |
|------|-------------|
| `rlm` | Main RLM daemon |
| `foundry` | Foundry ISV daemon |
| `rlmutil` | CLI status/admin tool |

Make the macOS binaries executable after download:
```bash
chmod +x server/bin/rlm server/bin/foundry server/bin/rlmutil
```

These files are gitignored and must never be committed to the repository.
