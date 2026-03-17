#description: Copies FSLogix Status script to public desktop from attached file
#tags: Nerdio, FSLogix, Monitoring, Datto RMM, Deployment

<#
.SYNOPSIS
    Copies FSLogix Status script to public desktop from attached file.

.DESCRIPTION
    This script is designed for Datto RMM deployment and:
    1. Finds the attached FSLogix-Status_v*.ps1 file (any version)
    2. Copies it to the public desktop as "Check FSLogix Status.ps1"
    3. Overwrites any existing version

.EXAMPLE
    .\deploy-fslogix-status-datto-rmm.ps1
    
.NOTES
    Requires: Administrator privileges
    Designed for: Datto RMM deployment
    Script Source: ProDriveIT/NMW repository
    Version: v2.0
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

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "FSLogix Status Script Deployment" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# ============================================================================
# Find and copy attached script to public desktop
# ============================================================================
Write-Host "Copying FSLogix Status script to public desktop..." -ForegroundColor Yellow

# Get public desktop path
$publicDesktop = [Environment]::GetFolderPath("CommonDesktopDirectory")
$destinationPath = Join-Path $publicDesktop "Check FSLogix Status.ps1"

# Search for attached file in common locations (any version)
$scriptExecutionDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$currentLocation = (Get-Location).Path
$searchPaths = @(
    $PSScriptRoot,           # Script's directory
    $scriptExecutionDir,     # Execution directory
    $PWD,                    # Current working directory
    $currentLocation         # PowerShell location
)

$sourceFile = $null
$attachedScriptPattern = "FSLogix-Status_v*.ps1"

Write-Host "  Looking for attached file matching pattern: $attachedScriptPattern" -ForegroundColor Gray

foreach ($searchPath in $searchPaths) {
    if (-not $searchPath) { continue }
    
    # Search for any version of FSLogix-Status_v*.ps1
    $foundFiles = Get-ChildItem -Path $searchPath -Filter $attachedScriptPattern -ErrorAction SilentlyContinue
    if ($foundFiles) {
        # Get the first valid file found
        foreach ($fileItem in $foundFiles) {
            if ($fileItem.Length -gt 0) {
                $sourceFile = $fileItem.FullName
                Write-Host "  Found attached file: $sourceFile" -ForegroundColor Green
                break
            }
        }
        if ($sourceFile) { break }
    }
}

if (-not $sourceFile) {
    Write-Error "Attached file matching '$attachedScriptPattern' not found."
    Write-Error "Please ensure the FSLogix-Status script file is attached to the Datto RMM component."
    exit 1
}

# Remove any old versioned files from desktop (cleanup)
Write-Host "  Cleaning up any old versions..." -ForegroundColor Gray
$oldVersions = Get-ChildItem -Path $publicDesktop -Filter "FSLogix-Status_v*.ps1" -ErrorAction SilentlyContinue
if ($oldVersions) {
    foreach ($oldFile in $oldVersions) {
        Remove-Item -Path $oldFile.FullName -Force -ErrorAction SilentlyContinue
        Write-Host "    Removed old version: $($oldFile.Name)" -ForegroundColor Gray
    }
}

# Remove existing "Check FSLogix Status.ps1" if it exists (will be overwritten)
if (Test-Path $destinationPath) {
    Remove-Item -Path $destinationPath -Force -ErrorAction SilentlyContinue
    Write-Host "    Removed existing file" -ForegroundColor Gray
}

# Copy file to public desktop
try {
    Copy-Item -Path $sourceFile -Destination $destinationPath -Force -ErrorAction Stop
    
    # Verify copy
    if (Test-Path $destinationPath) {
        $fileInfo = Get-Item $destinationPath
        Write-Host "  Script copied successfully" -ForegroundColor Green
        Write-Host "  Destination: $destinationPath" -ForegroundColor Gray
        Write-Host "  File size: $([math]::Round($fileInfo.Length / 1KB, 2)) KB" -ForegroundColor Gray
    } else {
        Write-Error "File copy failed - destination file not found"
        exit 1
    }
} catch {
    Write-Error "Failed to copy script to public desktop: $_"
    exit 1
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Deployment Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "FSLogix Status script deployed successfully:" -ForegroundColor Green
Write-Host "  Location: $destinationPath" -ForegroundColor Gray
Write-Host "  File name: Check FSLogix Status.ps1" -ForegroundColor Gray
Write-Host ""
Write-Host "Users can now run the script by double-clicking 'Check FSLogix Status.ps1' on the desktop." -ForegroundColor Cyan
Write-Host ""

### End Script ###
