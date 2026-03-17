#description: User logon script to trigger immediate SharePoint sync for first-time users
#tags: OneDrive, FSLogix, User Logon, GPO, SharePoint, AutoMount

<#
.SYNOPSIS
    User logon script to ensure SharePoint sites mount immediately for first-time users.

.DESCRIPTION
    This script runs at user logon (after FSLogix profile is loaded) and:
    1. Sets Timerautomount registry value (enables SharePoint sync)
    2. Forces OneDrive to check for SharePoint sites immediately (bypasses random timer delay)
    3. Ensures first-time users get mapped drives within 1-2 minutes instead of 5-10 minutes
    
    This should be deployed as a GPO User Logon Script (not Startup Script).

.PARAMETER ForceImmediateSync
    Force immediate sync check by restarting OneDrive. Default: $true

.EXAMPLE
    .\configure-onedrive-user-logon-with-immediate-sync.ps1
    
.NOTES
    - Runs in user context (not admin)
    - Deploy via GPO: User Configuration > Policies > Windows Settings > Scripts > Logon
    - This runs AFTER FSLogix profile is loaded, so it won't cause login hangs
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [bool]$ForceImmediateSync = $true
)

$ErrorActionPreference = 'SilentlyContinue'

# Wait a few seconds to ensure FSLogix profile is fully loaded
Start-Sleep -Seconds 5

Write-Host "Configuring OneDrive for immediate SharePoint sync..." -ForegroundColor Cyan

# Set Timerautomount registry value (enables SharePoint sync)
# This is set per-user in the OneDrive Business account registry
$oneDriveBusinessPath = "HKCU:\SOFTWARE\Microsoft\OneDrive\Accounts\Business1"

if (Test-Path $oneDriveBusinessPath) {
    try {
        # Set Timerautomount to 1 (QWORD) - enables auto-mounting
        $existingValue = Get-ItemProperty -Path $oneDriveBusinessPath -Name "Timerautomount" -ErrorAction SilentlyContinue
        
        if (-not $existingValue -or $existingValue.Timerautomount -ne 1) {
            Set-ItemProperty -Path $oneDriveBusinessPath -Name "Timerautomount" -Value 1 -Type QWORD -Force
            Write-Host "  Set Timerautomount = 1 (enables SharePoint sync)" -ForegroundColor Green
        } else {
            Write-Host "  Timerautomount already set" -ForegroundColor Gray
        }
    }
    catch {
        Write-Warning "Failed to set Timerautomount: $_"
    }
} else {
    Write-Host "  OneDrive Business account not found yet (will be created on first sign-in)" -ForegroundColor Yellow
    Write-Host "  Timerautomount will be set automatically when OneDrive initializes" -ForegroundColor Gray
}

# Force immediate sync check (bypasses random 5-10 minute timer delay)
if ($ForceImmediateSync) {
    Write-Host ""
    Write-Host "Forcing immediate SharePoint sync check..." -ForegroundColor Yellow
    
    $onedriveProcess = Get-Process -Name "OneDrive" -ErrorAction SilentlyContinue
    
    if ($onedriveProcess) {
        Write-Host "  OneDrive is running, restarting to trigger immediate sync..." -ForegroundColor Gray
        
        try {
            # Close OneDrive gracefully
            $onedriveProcess.CloseMainWindow() | Out-Null
            Start-Sleep -Seconds 2
            
            # Force close if still running
            if (-not $onedriveProcess.HasExited) {
                Stop-Process -Name "OneDrive" -Force -ErrorAction SilentlyContinue
            }
            
            # Wait a moment
            Start-Sleep -Seconds 2
            
            # Restart OneDrive (this triggers immediate sync check)
            $onedrivePath = "${env:ProgramFiles}\Microsoft OneDrive\OneDrive.exe"
            if (Test-Path $onedrivePath) {
                Start-Process -FilePath $onedrivePath -WindowStyle Hidden
                Write-Host "  OneDrive restarted - SharePoint sites will sync within 1-2 minutes" -ForegroundColor Green
            } else {
                Write-Warning "OneDrive executable not found at: $onedrivePath"
            }
        }
        catch {
            Write-Warning "Failed to restart OneDrive: $_"
        }
    } else {
        Write-Host "  OneDrive not running, starting OneDrive..." -ForegroundColor Gray
        try {
            $onedrivePath = "${env:ProgramFiles}\Microsoft OneDrive\OneDrive.exe"
            if (Test-Path $onedrivePath) {
                Start-Process -FilePath $onedrivePath -WindowStyle Hidden
                Write-Host "  OneDrive started - SharePoint sites will sync within 1-2 minutes" -ForegroundColor Green
            } else {
                Write-Warning "OneDrive executable not found at: $onedrivePath"
            }
        }
        catch {
            Write-Warning "Failed to start OneDrive: $_"
        }
    }
} else {
    # Just ensure OneDrive is running (will use normal timer)
    $onedriveProcess = Get-Process -Name "OneDrive" -ErrorAction SilentlyContinue
    
    if (-not $onedriveProcess) {
        Write-Host "  OneDrive not running, starting OneDrive..." -ForegroundColor Yellow
        try {
            $onedrivePath = "${env:ProgramFiles}\Microsoft OneDrive\OneDrive.exe"
            if (Test-Path $onedrivePath) {
                Start-Process -FilePath $onedrivePath -WindowStyle Hidden
                Write-Host "  OneDrive started" -ForegroundColor Green
            }
        }
        catch {
            Write-Warning "Failed to start OneDrive: $_"
        }
    } else {
        Write-Host "  OneDrive is running" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "OneDrive configuration complete." -ForegroundColor Green
Write-Host "SharePoint sites will appear in File Explorer within 1-2 minutes." -ForegroundColor Gray

### End Script ###

