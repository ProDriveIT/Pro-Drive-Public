#description: Copies TaskbarLayout.xml to NETLOGON share for GPO deployment
#tags: Nerdio, Taskbar, GPO, NETLOGON

<#
.SYNOPSIS
    Copies TaskbarLayout.xml to NETLOGON share for GPO deployment.

.DESCRIPTION
    This script copies the TaskbarLayout.xml file from a local path to the NETLOGON share
    so it can be used by Group Policy. The script can be run as SYSTEM account.

.PARAMETER SourcePath
    Path to the source TaskbarLayout.xml file. Defaults to user's desktop.

.PARAMETER NetlogonPath
    UNC path to NETLOGON Scripts folder. Defaults to \\$env:USERDNSDOMAIN\NETLOGON\Scripts\

.PARAMETER Domain
    Optional domain name. If not provided, uses $env:USERDNSDOMAIN.

.EXAMPLE
    .\copy-taskbar-layout-to-netlogon.ps1 -SourcePath "C:\Users\JStock_jit\Desktop\TaskbarLayout.xml"
    
.EXAMPLE
    .\copy-taskbar-layout-to-netlogon.ps1 -SourcePath "C:\Users\JStock_jit\Desktop\TaskbarLayout.xml" -NetlogonPath "\\contoso.com\NETLOGON\Scripts\"
    
.NOTES
    Requires: Access to NETLOGON share (Domain Computers group has read access)
    Can be run as SYSTEM account via scheduled task or psexec
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SourcePath,
    
    [Parameter(Mandatory = $false)]
    [string]$NetlogonPath = "",
    
    [Parameter(Mandatory = $false)]
    [string]$Domain = ""
)

$ErrorActionPreference = 'Stop'

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Copy Taskbar Layout to NETLOGON" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Verify source file exists
if (-not (Test-Path $SourcePath)) {
    Write-Error "Source file not found: $SourcePath"
    exit 1
}

Write-Host "Source file: $SourcePath" -ForegroundColor Green

# Determine NETLOGON path
if ([string]::IsNullOrEmpty($NetlogonPath)) {
    if ([string]::IsNullOrEmpty($Domain)) {
        # Try to get domain from environment
        $domainName = $env:USERDNSDOMAIN
        if ([string]::IsNullOrEmpty($domainName)) {
            # Try to get from computer's domain
            try {
                $domainName = (Get-WmiObject Win32_ComputerSystem).Domain
            } catch {
                Write-Error "Could not determine domain name. Please specify -Domain parameter or ensure computer is domain-joined."
                exit 1
            }
        }
    } else {
        $domainName = $Domain
    }
    
    $NetlogonPath = "\\$domainName\NETLOGON\Scripts\"
}

Write-Host "NETLOGON path: $NetlogonPath" -ForegroundColor Green
Write-Host ""

# Verify NETLOGON path is accessible
Write-Host "Verifying NETLOGON share is accessible..." -ForegroundColor Yellow
try {
    if (-not (Test-Path $NetlogonPath)) {
        Write-Warning "NETLOGON Scripts folder does not exist. Attempting to create..."
        try {
            New-Item -Path $NetlogonPath -ItemType Directory -Force | Out-Null
            Write-Host "  Created NETLOGON Scripts folder" -ForegroundColor Green
        } catch {
            Write-Error "Could not access or create NETLOGON Scripts folder: $_"
            Write-Error "Ensure you have permissions to write to NETLOGON share."
            exit 1
        }
    } else {
        Write-Host "  NETLOGON Scripts folder is accessible" -ForegroundColor Green
    }
} catch {
    Write-Error "Could not access NETLOGON share: $_"
    Write-Error "Ensure the computer account has access to NETLOGON share."
    exit 1
}

# Copy file
$destinationPath = Join-Path $NetlogonPath "TaskbarLayout.xml"

Write-Host ""
Write-Host "Copying file to NETLOGON..." -ForegroundColor Yellow
try {
    Copy-Item -Path $SourcePath -Destination $destinationPath -Force
    Write-Host "  [OK] File copied successfully" -ForegroundColor Green
    Write-Host "  Destination: $destinationPath" -ForegroundColor Gray
    
    # Verify file was copied
    if (Test-Path $destinationPath) {
        $fileInfo = Get-Item $destinationPath
        Write-Host "  File size: $([math]::Round($fileInfo.Length / 1KB, 2)) KB" -ForegroundColor Gray
        Write-Host "  Last modified: $($fileInfo.LastWriteTime)" -ForegroundColor Gray
    }
} catch {
    Write-Error "Failed to copy file: $_"
    exit 1
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Copy Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Configure GPO: Computer Configuration → Administrative Templates → Start Menu and Taskbar" -ForegroundColor Gray
Write-Host "  2. Enable 'Start Layout' policy" -ForegroundColor Gray
Write-Host "  3. Set path to: $destinationPath" -ForegroundColor Gray
Write-Host "  4. Link GPO to AVD Session Hosts OU" -ForegroundColor Gray
Write-Host ""

### End Script ###

