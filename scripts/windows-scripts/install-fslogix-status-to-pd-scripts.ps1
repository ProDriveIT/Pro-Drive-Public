#description: Downloads FSLogix Status script to C:\PD-Scripts during CIT build (for Azure Image Builder)
#tags: Nerdio, FSLogix, Monitoring, CIT, Azure Image Builder

<#
.SYNOPSIS
    Downloads the FSLogix Profile Status script to C:\PD-Scripts during CIT build.
    This script replaces the traffic lights functionality.

.DESCRIPTION
    Downloads the FSLogix Profile Status script from this repository and places it in C:\PD-Scripts.
    This script provides a dashboard showing FSLogix profile status, replacing the 
    traditional traffic lights indicator.
    
    NOTE: For Datto RMM deployment, use deploy-fslogix-status-datto-rmm.ps1 instead.
    This script is specifically for Azure Image Builder (CIT) builds.

.EXAMPLE
    .\install-fslogix-status-to-pd-scripts.ps1
    
.NOTES
    Requires:
    - Administrator privileges
    - Internet connection to download script
    - PowerShell 7.2+ (will check and prompt if needed)
    
    Script Source: This repository (ProDriveIT/NMW)
    Version: v1.4
    Original Author: Drazen Nikolic
    Original Repository: https://github.com/DrazenNikolic/FSLogix-Profile-Status
#>

$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

Write-Host "Installing FSLogix Status Script to C:\PD-Scripts..." -ForegroundColor Cyan
Write-Host ""

# Create C:\PD-Scripts directory if it doesn't exist
$scriptDir = "C:\PD-Scripts"
Write-Host "Creating directory: $scriptDir" -ForegroundColor Yellow
if (-not (Test-Path $scriptDir)) {
    New-Item -Path $scriptDir -ItemType Directory -Force | Out-Null
    Write-Host "  Directory created" -ForegroundColor Green
} else {
    Write-Host "  Directory already exists" -ForegroundColor Gray
}

# Download script from this repository (v1.4)
# Script is hosted in: ProDriveIT/NMW repository
$scriptUrl = "https://raw.githubusercontent.com/ProDriveIT/NMW/refs/heads/main/scripted-actions/windows-scripts/FSLogix-Status_v1.4.ps1"
$scriptPath = Join-Path $scriptDir "FSLogix-Status.ps1"

Write-Host "Downloading FSLogix Profile Status script..." -ForegroundColor Yellow
Write-Host "  From: $scriptUrl" -ForegroundColor Gray
try {
    $ProgressPreference = 'SilentlyContinue' # Suppress progress bar
    Invoke-WebRequest -Uri $scriptUrl -OutFile $scriptPath -UseBasicParsing -ErrorAction Stop
    
    # Verify the file was downloaded and has content
    if (Test-Path $scriptPath) {
        $fileInfo = Get-Item $scriptPath
        if ($fileInfo.Length -gt 0) {
            Write-Host "  Script downloaded successfully" -ForegroundColor Green
            Write-Host "  Saved to: $scriptPath" -ForegroundColor Green
            Write-Host "  File size: $([math]::Round($fileInfo.Length / 1KB, 2)) KB" -ForegroundColor Gray
            Write-Host "  Last modified: $($fileInfo.LastWriteTime)" -ForegroundColor Gray
        } else {
            Write-Error "Downloaded file is empty"
            exit 1
        }
    } else {
        Write-Error "Script file not found after download"
        exit 1
    }
} catch {
    Write-Error "Failed to download script: $_"
    Write-Error ""
    Write-Error "Please verify:"
    Write-Error "  1. The file exists in the repository at: scripted-actions/windows-scripts/FSLogix-Status_v1.4.ps1"
    Write-Error "  2. You have internet connectivity"
    Write-Error "  3. The repository URL is accessible"
    exit 1
}

# Summary
Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Installation Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "FSLogix Profile Status script installed:" -ForegroundColor Green
Write-Host "  Location: $scriptPath" -ForegroundColor Gray
Write-Host ""
Write-Host "To run the script:" -ForegroundColor Cyan
Write-Host "  pwsh -File `"$scriptPath`"" -ForegroundColor Gray
Write-Host ""
Write-Host "Note: This script replaces the traffic lights functionality." -ForegroundColor Yellow
Write-Host "      It provides a comprehensive dashboard showing FSLogix profile status." -ForegroundColor Gray
Write-Host ""

### End Script ###

