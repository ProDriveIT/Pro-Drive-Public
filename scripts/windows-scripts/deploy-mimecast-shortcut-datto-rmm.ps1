#description: Deploys Mimecast login shortcut to public desktop via Datto RMM
#tags: Nerdio, Mimecast, Shortcut, Deployment, Datto RMM

<#
.SYNOPSIS
    Deploys a Mimecast login shortcut to the public desktop for all users.

.DESCRIPTION
    This script creates a desktop shortcut on the public desktop that opens
    the Mimecast login page in the default web browser. Designed for Datto RMM deployment.

.EXAMPLE
    .\deploy-mimecast-shortcut-datto-rmm.ps1
    
.NOTES
    Requires: Administrator privileges
    Designed for: Datto RMM deployment
    Target URL: https://login.mimecast.com/u/login/?gta=apps#/login
    
    Icon File:
    - Attach mimecast.ico file to the RMM component
    - Script will automatically find and use the icon
    - If icon not found, uses default browser icon as fallback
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
Write-Host "Deploy Mimecast Login Shortcut" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Configuration
$mimecastUrl = "https://login.mimecast.com/u/login/?gta=apps#/login"
$shortcutName = "Mimecast.lnk"  # Use .lnk extension to support custom icons
$iconFileName = "mimecast.ico"  # Expected icon filename (attach to RMM component)
$publicDesktop = [Environment]::GetFolderPath("CommonDesktopDirectory")
$shortcutPath = Join-Path $publicDesktop $shortcutName

# Permanent icon storage location (survives Datto RMM temp file cleanup)
$iconStorageDir = "C:\ProgramData\Mimecast"
$permanentIconPath = Join-Path $iconStorageDir $iconFileName

Write-Host "Creating Mimecast login shortcut..." -ForegroundColor Yellow
Write-Host "  Target URL: $mimecastUrl" -ForegroundColor Gray
Write-Host "  Location: $shortcutPath" -ForegroundColor Gray
Write-Host ""

# Find icon file in script directory (where Datto RMM extracts attachments)
$sourceIconPath = $null
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { Get-Location }

# Check script directory first (where RMM extracts files)
$scriptIconPath = Join-Path $scriptDir $iconFileName
if (Test-Path $scriptIconPath) {
    $sourceIconPath = $scriptIconPath
    Write-Host "Found icon file in script directory: $sourceIconPath" -ForegroundColor Gray
} else {
    # Also check current directory as fallback
    $currentDirIconPath = Join-Path (Get-Location) $iconFileName
    if (Test-Path $currentDirIconPath) {
        $sourceIconPath = $currentDirIconPath
        Write-Host "Found icon file in current directory: $sourceIconPath" -ForegroundColor Gray
    }
}

# Copy icon to permanent location if found in script directory
$iconPath = $null
if ($sourceIconPath) {
    Write-Host "Copying icon to permanent location..." -ForegroundColor Yellow
    
    try {
        # Wait a moment for file to be fully extracted (Datto RMM may still be extracting)
        Start-Sleep -Seconds 2
        
        # Retry reading file if it appears empty (Datto RMM extraction timing)
        $iconFile = $null
        $fileSize = 0
        $maxRetries = 5
        $retryCount = 0
        
        while ($retryCount -lt $maxRetries -and $fileSize -eq 0) {
            if (Test-Path $sourceIconPath) {
                try {
                    # Try multiple methods to read file size
                    $iconFile = Get-Item $sourceIconPath -Force -ErrorAction Stop
                    $fileSize = $iconFile.Length
                    
                    # Also try FileInfo method as alternative
                    if ($fileSize -eq 0) {
                        $fileInfo = [System.IO.FileInfo]::new($sourceIconPath)
                        $fileSize = $fileInfo.Length
                    }
                    
                    # Try reading actual file content to verify
                    if ($fileSize -eq 0) {
                        $testBytes = [System.IO.File]::ReadAllBytes($sourceIconPath)
                        $fileSize = $testBytes.Length
                    }
                } catch {
                    # File might be locked or not fully extracted
                    $fileSize = 0
                }
            }
            
            if ($fileSize -eq 0) {
                $retryCount++
                if ($retryCount -lt $maxRetries) {
                    Write-Host "  File appears empty, waiting for extraction... (attempt $retryCount/$maxRetries)" -ForegroundColor Gray
                    Start-Sleep -Seconds 2
                }
            } else {
                Write-Host "  Icon file read successfully: $fileSize bytes" -ForegroundColor Green
            }
        }
        
        # Check file size
        if ($fileSize -eq 0) {
            Write-Warning "  Icon file appears empty after $maxRetries attempts (0 bytes)"
            Write-Warning "  File path: $sourceIconPath"
            
            # Additional diagnostics
            if (Test-Path $sourceIconPath) {
                $fileDetails = Get-Item $sourceIconPath -Force -ErrorAction SilentlyContinue
                if ($fileDetails) {
                    Write-Warning "  File exists but size is: $($fileDetails.Length) bytes"
                    Write-Warning "  Last write time: $($fileDetails.LastWriteTime)"
                    Write-Warning "  Attributes: $($fileDetails.Attributes)"
                }
            }
            
            Write-Warning "  Troubleshooting steps:"
            Write-Warning "    1. Verify file size in RMM component attachments (should be > 0 bytes)"
            Write-Warning "    2. Try removing and re-attaching the icon file to the component"
            Write-Warning "    3. Ensure the file is a valid .ico format (not corrupted)"
            Write-Warning "    4. Check if file extraction completed: Test-Path '$sourceIconPath'"
        } else {
            Write-Host "  Icon file size: $fileSize bytes" -ForegroundColor Gray
            # Check for PNG magic bytes (common mistake: PNG renamed to .ico)
            $fileStream = [System.IO.File]::OpenRead($sourceIconPath)
            $header = New-Object byte[] 4
            $bytesRead = $fileStream.Read($header, 0, 4)
            $fileStream.Close()
            
            if ($bytesRead -ge 4) {
                if ($header[0] -eq 0x89 -and $header[1] -eq 0x50 -and $header[2] -eq 0x4E -and $header[3] -eq 0x47) {
                    Write-Warning "  File appears to be a PNG renamed to .ico, not a valid ICO file"
                    Write-Warning "  Please convert the image to proper .ico format"
                } else {
                    # Validate icon format if System.Drawing is available
                    $iconValid = $false
                    try {
                        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
                        $icon = New-Object System.Drawing.Icon($sourceIconPath)
                        $icon.Dispose()
                        $iconValid = $true
                    } catch {
                        if ($_.Exception.Message -match "contains no icons|invalid|corrupted") {
                            Write-Warning "  Icon file appears invalid: $($_.Exception.Message)"
                            Write-Warning "  File may be corrupted or not a valid ICO format"
                        } else {
                            # Can't validate but file exists - proceed
                            $iconValid = $true
                        }
                    }
                    
                    if ($iconValid) {
                        # Create permanent storage directory if it doesn't exist
                        if (-not (Test-Path $iconStorageDir)) {
                            New-Item -Path $iconStorageDir -ItemType Directory -Force | Out-Null
                            Write-Host "  Created directory: $iconStorageDir" -ForegroundColor Gray
                        }
                        
                        # Copy icon to permanent location (overwrite if exists to update)
                        Copy-Item -Path $sourceIconPath -Destination $permanentIconPath -Force -ErrorAction Stop
                        Write-Host "  Icon copied to permanent location: $permanentIconPath" -ForegroundColor Green
                        $iconPath = $permanentIconPath
                    }
                }
            }
        }
    } catch {
        Write-Warning "  Failed to copy icon to permanent location: $_"
    }
}

# Check if icon already exists in permanent location (from previous deployment)
if (-not $iconPath -and (Test-Path $permanentIconPath)) {
    Write-Host "  Using existing icon from permanent location: $permanentIconPath" -ForegroundColor Gray
    $iconPath = $permanentIconPath
}

# Fallback to default browser icon if custom icon not found or invalid
if (-not $iconPath) {
    Write-Warning "  Custom icon not found or invalid, using default browser icon"
    Write-Warning "  To use a custom icon:"
    Write-Warning "    1. Ensure the file is a valid .ico format (not PNG renamed)"
    Write-Warning "    2. Convert image using an online converter or icon editor"
    Write-Warning "    3. Attach the properly formatted .ico file to the RMM component"
    # Use default browser icon from shell32.dll
    $iconPath = "shell32.dll,13"
}

try {
    # Remove existing shortcut if it exists
    if (Test-Path $shortcutPath) {
        Remove-Item -Path $shortcutPath -Force -ErrorAction SilentlyContinue
        Write-Host "  Removed existing shortcut" -ForegroundColor Gray
    }
    
    # Create .lnk shortcut using WScript.Shell COM object
    # This supports custom icons and works reliably for web shortcuts
    $WScriptShell = New-Object -ComObject WScript.Shell
    $Shortcut = $WScriptShell.CreateShortcut($shortcutPath)
    
    # Find default browser to launch URL
    # Use start command which opens URL in default browser
    $defaultBrowser = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe" -ErrorAction SilentlyContinue).'(default)'
    if (-not $defaultBrowser) {
        $defaultBrowser = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe" -ErrorAction SilentlyContinue).'(default)'
    }
    if (-not $defaultBrowser) {
        # Fallback to using start command via cmd.exe
        $Shortcut.TargetPath = "cmd.exe"
        $Shortcut.Arguments = "/c start `"`" `"$mimecastUrl`""
    } else {
        $Shortcut.TargetPath = $defaultBrowser
        $Shortcut.Arguments = "`"$mimecastUrl`""
    }
    
    $Shortcut.WorkingDirectory = $env:USERPROFILE
    $Shortcut.WindowStyle = 1  # Normal window
    $Shortcut.Description = "Open Mimecast Login Page"
    $Shortcut.IconLocation = $iconPath
    
    # Save shortcut
    $Shortcut.Save()
    
    Write-Host "  Desktop shortcut created successfully" -ForegroundColor Green
    Write-Host "  Location: $shortcutPath" -ForegroundColor Gray
    Write-Host "  Icon: $iconPath" -ForegroundColor Gray
    
    # Verify shortcut
    if (Test-Path $shortcutPath) {
        $shortcutInfo = Get-Item $shortcutPath
        Write-Host "  Shortcut verified (Size: $($shortcutInfo.Length) bytes)" -ForegroundColor Gray
        
        # Verify shortcut properties
        try {
            $verifyShortcut = $WScriptShell.CreateShortcut($shortcutPath)
            Write-Host "  Target: $($verifyShortcut.TargetPath)" -ForegroundColor Gray
            if ($verifyShortcut.Arguments) {
                Write-Host "  Arguments: $($verifyShortcut.Arguments)" -ForegroundColor Gray
            }
            Write-Host "  Icon: $($verifyShortcut.IconLocation)" -ForegroundColor Gray
        } catch {
            Write-Warning "  Could not read all shortcut properties, but file exists"
        }
    }
} catch {
    Write-Error "Failed to create desktop shortcut: $_"
    exit 1
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Deployment Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Mimecast login shortcut deployed successfully:" -ForegroundColor Green
Write-Host "  Shortcut Name: $shortcutName" -ForegroundColor Gray
Write-Host "  Location: $shortcutPath" -ForegroundColor Gray
Write-Host "  Target URL: $mimecastUrl" -ForegroundColor Gray
Write-Host ""
Write-Host "Users can now access Mimecast by:" -ForegroundColor Cyan
Write-Host "  Double-clicking the 'Mimecast' shortcut on the desktop" -ForegroundColor Gray
Write-Host ""

### End Script ###

