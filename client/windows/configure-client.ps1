#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configure this Windows machine to use a Foundry RLM floating license server.

.DESCRIPTION
    Sets the FOUNDRY_LICENSE_FILE system environment variable so Nuke (and
    other Foundry applications) can find the license server on the network.

    Also writes a foundry.lic pointer file to the standard Foundry user-data
    location as a fallback.

.PARAMETER ServerHost
    Hostname or IP address of the license server machine.
    Default: "license-server"

.PARAMETER Port
    ISV port for the Foundry daemon. Default: 4101 (standard Foundry port).

.EXAMPLE
    .\configure-client.ps1 -ServerHost "192.168.1.50"

.EXAMPLE
    .\configure-client.ps1 -ServerHost "license-server.local"
#>

param(
    [string]$ServerHost = "license-server",
    [int]$Port = 4101
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run this script as Administrator (right-click → Run as administrator)."
    exit 1
}

$LicenseValue = "${Port}@${ServerHost}"

# ---------------------------------------------------------------------------
# 1. Set system-wide environment variable
# ---------------------------------------------------------------------------
Write-Host "Setting FOUNDRY_LICENSE_FILE = $LicenseValue (Machine scope)..."
[System.Environment]::SetEnvironmentVariable("FOUNDRY_LICENSE_FILE", $LicenseValue, "Machine")
Write-Host "  Done." -ForegroundColor Green

# ---------------------------------------------------------------------------
# 2. Write a foundry.lic pointer file (fallback; Foundry checks this location)
# ---------------------------------------------------------------------------
# Possible Foundry data directories (checked in order by Nuke)
$FoundryDirs = @(
    "$env:APPDATA\The Foundry",                      # user-level
    "C:\ProgramData\The Foundry\RLM"                 # machine-level
)

foreach ($dir in $FoundryDirs) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $licPath = Join-Path $dir "foundry.lic"
    $content = "SERVER $ServerHost ANY 5053`r`nUSE_SERVER`r`n"
    Set-Content -Path $licPath -Value $content -Encoding ASCII
    Write-Host "Wrote pointer file: $licPath" -ForegroundColor Green
}

# ---------------------------------------------------------------------------
# 3. Summary
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "Configuration complete." -ForegroundColor Cyan
Write-Host ""
Write-Host "  FOUNDRY_LICENSE_FILE  = $LicenseValue  (system environment variable)"
Write-Host "  foundry.lic           = SERVER $ServerHost ANY 5053 / USE_SERVER"
Write-Host ""
Write-Host "IMPORTANT: Log out and log back in (or reboot) for the environment"
Write-Host "           variable to take effect for all running applications."
Write-Host ""
Write-Host "To verify the server is reachable (run from a machine with rlmutil):"
Write-Host "  rlmutil rlmstat -a -c 5053@$ServerHost"
