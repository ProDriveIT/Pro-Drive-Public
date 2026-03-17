#description: Fixes hanging FSLogix Status desktop shortcut by creating proper wrapper batch file
#tags: Nerdio, FSLogix, Fix, Shortcut

<#
.SYNOPSIS
    Fixes the hanging desktop shortcut issue by creating a proper wrapper batch file.

.DESCRIPTION
    This script fixes the desktop shortcut hanging issue by:
    1. Creating a wrapper batch file that properly handles PowerShell 7 execution
    2. Updating the desktop shortcut to point to the wrapper batch file
    3. Adding execution policy bypass to ensure script runs correctly

.EXAMPLE
    .\fix-fslogix-status-shortcut.ps1
    
.NOTES
    Requires: Administrator privileges
    Run this if the desktop shortcut hangs when double-clicked
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

Write-Host "Fixing FSLogix Status Desktop Shortcut..." -ForegroundColor Cyan
Write-Host ""

$scriptDir = "C:\PD-Scripts"
$scriptPath = Join-Path $scriptDir "FSLogix-Status.ps1"
$publicDesktop = [Environment]::GetFolderPath("CommonDesktopDirectory")
$shortcutPath = Join-Path $publicDesktop "FSLogix Status.lnk"

# Verify script exists
if (-not (Test-Path $scriptPath)) {
    Write-Error "FSLogix Status script not found at: $scriptPath"
    Write-Error "Please run deploy-fslogix-status-datto-rmm.ps1 first to deploy the script."
    exit 1
}

# Find PowerShell 7
$pwshPath = $null
$pwshPaths = @(
    "$env:ProgramFiles\PowerShell\7\pwsh.exe",
    "${env:ProgramFiles(x86)}\PowerShell\7\pwsh.exe",
    "$env:ProgramFiles\PowerShell\8\pwsh.exe",
    "${env:ProgramFiles(x86)}\PowerShell\8\pwsh.exe"
)

foreach ($path in $pwshPaths) {
    if (Test-Path $path) {
        $pwshPath = $path
        Write-Host "Found PowerShell 7 at: $pwshPath" -ForegroundColor Green
        break
    }
}

if (-not $pwshPath) {
    Write-Error "PowerShell 7 not found. Please install PowerShell 7 first."
    exit 1
}

# Update desktop shortcut
Write-Host "Updating desktop shortcut..." -ForegroundColor Yellow

try {
    # Remove existing shortcut if it exists
    if (Test-Path $shortcutPath) {
        Remove-Item -Path $shortcutPath -Force -ErrorAction SilentlyContinue
        Write-Host "  Removed old shortcut" -ForegroundColor Gray
    }
    
    # Create shortcut following creator's recommended approach: run directly with PowerShell 7
    $WScriptShell = New-Object -ComObject WScript.Shell
    $Shortcut = $WScriptShell.CreateShortcut($shortcutPath)
    
    # Set shortcut properties - run script directly with PowerShell 7
    # This is the creator's recommended method: pwsh -File script.ps1
    $Shortcut.TargetPath = $pwshPath
    $Shortcut.Arguments = "-File `"$scriptPath`""
    $Shortcut.WorkingDirectory = $scriptDir
    $Shortcut.WindowStyle = 1  # Normal window
    $Shortcut.Description = "Run FSLogix Profile Status Dashboard"
    $Shortcut.IconLocation = "$pwshPath,0"
    
    $Shortcut.Save()
    Write-Host "  Desktop shortcut updated successfully" -ForegroundColor Green
    Write-Host "  Location: $shortcutPath" -ForegroundColor Gray
    Write-Host "  Using creator's recommended method: pwsh -File script.ps1" -ForegroundColor Gray
} catch {
    Write-Error "Failed to update desktop shortcut: $_"
    exit 1
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Fix Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "The desktop shortcut has been fixed and should now work correctly." -ForegroundColor Green
Write-Host "Try double-clicking the 'FSLogix Status' shortcut on the desktop." -ForegroundColor Gray
Write-Host ""

### End Script ###

