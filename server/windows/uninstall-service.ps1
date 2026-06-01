#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Stops and removes the Foundry RLM Windows Service.

.EXAMPLE
    .\uninstall-service.ps1
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptDir   = Split-Path -Parent $MyInvocation.MyCommand.Path
$ServerDir   = Resolve-Path (Join-Path $ScriptDir "..")
$BinDir      = Join-Path $ServerDir "bin"
$RlmExe      = Join-Path $BinDir "rlm.exe"
$ServiceName = "FoundryRLM"
$FwRuleName  = "Foundry RLM License Server"

# Stop the service
$svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
if ($svc) {
    if ($svc.Status -eq "Running") {
        Write-Host "Stopping service '$ServiceName'..."
        Stop-Service -Name $ServiceName -Force
        Start-Sleep -Seconds 3
    }

    # Use rlm's own uninstall flag if binary is available
    if (Test-Path $RlmExe) {
        Write-Host "Unregistering service via rlm.exe -delete_service..."
        & $RlmExe -delete_service -service_name $ServiceName 2>$null
        Start-Sleep -Seconds 2
    }

    # Fall back to sc.exe delete in case rlm already removed itself
    $still = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($still) {
        Write-Host "Removing service via sc.exe..."
        & sc.exe delete $ServiceName | Out-Null
        Start-Sleep -Seconds 2
    }

    Write-Host "Service '$ServiceName' removed." -ForegroundColor Green
} else {
    Write-Host "Service '$ServiceName' was not found – nothing to remove."
}

# Remove firewall rule
$fw = Get-NetFirewallRule -DisplayName $FwRuleName -ErrorAction SilentlyContinue
if ($fw) {
    Write-Host "Removing firewall rule '$FwRuleName'..."
    Remove-NetFirewallRule -DisplayName $FwRuleName
    Write-Host "Firewall rule removed." -ForegroundColor Green
} else {
    Write-Host "Firewall rule '$FwRuleName' not found – skipping."
}

Write-Host ""
Write-Host "Uninstall complete."
