#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs the Foundry RLM license server as a Windows Service.

.DESCRIPTION
    Registers rlm.exe as a Windows Service named "FoundryRLM" so it starts
    automatically at boot. Both rlm.exe and foundry.exe must exist in
    ..\bin\ relative to this script.

.NOTES
    Run this script as Administrator.
    Binaries: place rlm.exe, foundry.exe, rlmutil.exe in server\bin\
    License:  place your .lic file in server\licenses\

.EXAMPLE
    # From an elevated PowerShell prompt inside server\windows\:
    .\install-service.ps1
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# Paths (all resolved relative to this script's location)
# ---------------------------------------------------------------------------
$ScriptDir   = Split-Path -Parent $MyInvocation.MyCommand.Path
$ServerDir   = Resolve-Path (Join-Path $ScriptDir "..")
$BinDir      = Join-Path $ServerDir "bin"
$LicDir      = Join-Path $ServerDir "licenses"
$LogFile     = Join-Path $ServerDir "rlm.log"
$OptFile     = Join-Path $ServerDir "foundry.opt"

$RlmExe      = Join-Path $BinDir "rlm.exe"
$ServiceName = "FoundryRLM"
$ServiceDesc = "Foundry RLM Floating License Server for Nuke and other Foundry products"

# ---------------------------------------------------------------------------
# Pre-flight checks
# ---------------------------------------------------------------------------
if (-not (Test-Path $RlmExe)) {
    Write-Error "rlm.exe not found at '$RlmExe'. Download it from https://www.foundry.com/licensing/fleet and place it in server\bin\"
    exit 1
}

$LicFiles = Get-ChildItem -Path $LicDir -Filter "*.lic" -ErrorAction SilentlyContinue
if (-not $LicFiles) {
    Write-Error "No .lic file found in '$LicDir'. Place your Foundry license file there first."
    exit 1
}

# Use the first .lic file found (or change this to a specific filename)
$LicFile = $LicFiles[0].FullName
Write-Host "Using license file: $LicFile"

# ---------------------------------------------------------------------------
# Remove existing service if it already exists
# ---------------------------------------------------------------------------
$existing = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "Service '$ServiceName' already exists – stopping and removing it first..."
    if ($existing.Status -eq "Running") {
        Stop-Service -Name $ServiceName -Force
        Start-Sleep -Seconds 2
    }
    & sc.exe delete $ServiceName | Out-Null
    Start-Sleep -Seconds 2
}

# ---------------------------------------------------------------------------
# Build the service command line
# rlm -install_service registers rlm.exe as a service natively.
# ---------------------------------------------------------------------------
$Args = @(
    "-c",    "`"$LicFile`"",
    "-dlog", "`"$LogFile`"",
    "-nows"  # disable the web status page; remove if you want it on port 5054
)

if (Test-Path $OptFile) {
    $Args += @("-o", "`"$OptFile`"")
}

$ArgString = $Args -join " "

Write-Host "Installing service '$ServiceName'..."
Write-Host "  RLM executable : $RlmExe"
Write-Host "  Arguments      : $ArgString"

# Use rlm's own -install_service flag (native RLM feature)
$installArgs = "-install_service -service_name `"$ServiceName`" -c `"$LicFile`" -dlog `"$LogFile`" -nows"
if (Test-Path $OptFile) {
    $installArgs += " -o `"$OptFile`""
}

$proc = Start-Process -FilePath $RlmExe `
    -ArgumentList $installArgs `
    -Wait -PassThru -NoNewWindow

if ($proc.ExitCode -ne 0) {
    Write-Error "rlm.exe -install_service returned exit code $($proc.ExitCode). Check that rlm.exe supports -install_service."
    exit 1
}

# ---------------------------------------------------------------------------
# Configure the service (description, recovery, delayed auto-start)
# ---------------------------------------------------------------------------
& sc.exe description $ServiceName "$ServiceDesc" | Out-Null

# Auto-restart on failure (3 attempts, 60-second reset interval)
& sc.exe failure $ServiceName reset= 60 actions= restart/5000/restart/5000/restart/10000 | Out-Null

# Set to delayed auto-start so network is fully up before RLM starts
& sc.exe config $ServiceName start= delayed-auto | Out-Null

# ---------------------------------------------------------------------------
# Open firewall ports 5053 (RLM) and 4101 (Foundry ISV)
# ---------------------------------------------------------------------------
$fwRuleName = "Foundry RLM License Server"
$existingFw = Get-NetFirewallRule -DisplayName $fwRuleName -ErrorAction SilentlyContinue
if (-not $existingFw) {
    Write-Host "Adding Windows Firewall rule for ports 5053 and 4101..."
    New-NetFirewallRule `
        -DisplayName  $fwRuleName `
        -Direction    Inbound `
        -Protocol     TCP `
        -LocalPort    5053, 4101 `
        -Action       Allow `
        -Profile      Any | Out-Null
} else {
    Write-Host "Firewall rule '$fwRuleName' already exists – skipping."
}

# ---------------------------------------------------------------------------
# Start the service
# ---------------------------------------------------------------------------
Write-Host "Starting service '$ServiceName'..."
Start-Service -Name $ServiceName
Start-Sleep -Seconds 3

$svc = Get-Service -Name $ServiceName
if ($svc.Status -eq "Running") {
    Write-Host ""
    Write-Host "SUCCESS: '$ServiceName' is running." -ForegroundColor Green
    Write-Host ""
    Write-Host "Verify with:"
    Write-Host "  & `"$BinDir\rlmutil.exe`" rlmstat -a -c 5053@localhost"
} else {
    Write-Warning "Service did not start (status: $($svc.Status)). Check the log at: $LogFile"
}
