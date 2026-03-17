#description: Deploys taskbar layout to default user profile during CIT image build
#tags: Nerdio, Taskbar, CIT, Image Build

<#
.SYNOPSIS
    Deploys taskbar layout to default user profile during Azure Image Builder (CIT) customization.

.DESCRIPTION
    This script is designed to run during CIT image build. It downloads StandardLayout.json from
    GitHub (or uses embedded JSON) and deploys the taskbar layout XML to the default user profile.
    
    The script can work in two ways:
    1. Download JSON from GitHub/blob storage URL
    2. Use embedded JSON content (if URL not provided)

.EXAMPLE
    .\deploy-taskbar-layout-cit.ps1
    
.EXAMPLE
    .\deploy-taskbar-layout-cit.ps1 -JsonUrl "https://raw.githubusercontent.com/YourOrg/NMW/main/templates/StandardLayout.json"
    
.NOTES
    Requires: Administrator privileges
    Designed for: Azure Image Builder (CIT) customization phase
    The layout applies once to new user profiles and allows user customization.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$JsonUrl = ""
)

$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Deploy Taskbar Layout (CIT)" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Embedded JSON content (fallback if URL not provided or download fails)
$embeddedJson = '{"applyOnce":false,"pinnedList":[{"desktopAppLink":"%APPDATA%\\Microsoft\\Windows\\Start Menu\\Programs\\File Explorer.lnk"},{"desktopAppLink":"%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Microsoft Edge.lnk"},{"desktopAppLink":"%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Google Chrome.lnk"},{"packagedAppId":"Microsoft.OutlookForWindows_8wekyb3d8bbwe!Microsoft.OutlookforWindows"},{"desktopAppLink":"%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Word.lnk"},{"desktopAppLink":"%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Excel.lnk"},{"desktopAppLink":"%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\PowerPoint.lnk"},{"desktopAppLink":"%ALLUSERSPROFILE%\\Microsoft\\Windows\\Start Menu\\Programs\\Microsoft Teams.lnk"}]}'

$jsonContent = $null
$jsonFilePath = Join-Path $env:TEMP "StandardLayout.json"

# Try to download JSON from URL if provided
if (-not [string]::IsNullOrEmpty($JsonUrl)) {
    Write-Host "Downloading StandardLayout.json from URL..." -ForegroundColor Yellow
    Write-Host "  URL: $JsonUrl" -ForegroundColor Gray
    
    try {
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $JsonUrl -OutFile $jsonFilePath -UseBasicParsing -ErrorAction Stop
        
        if (Test-Path $jsonFilePath) {
            $fileInfo = Get-Item $jsonFilePath
            if ($fileInfo.Length -gt 0) {
                Write-Host "  JSON downloaded successfully" -ForegroundColor Green
                Write-Host "  File size: $([math]::Round($fileInfo.Length / 1KB, 2)) KB" -ForegroundColor Gray
            } else {
                Write-Warning "Downloaded file is empty, using embedded JSON"
                $jsonContent = $embeddedJson
            }
        }
    } catch {
        Write-Warning "Failed to download JSON from URL: $_"
        Write-Warning "Using embedded JSON content instead"
        $jsonContent = $embeddedJson
    }
} else {
    Write-Host "No JSON URL provided, using embedded JSON content" -ForegroundColor Yellow
    $jsonContent = $embeddedJson
}

# If we have a file, read it; otherwise use embedded content
if (Test-Path $jsonFilePath -and $null -eq $jsonContent) {
    try {
        $jsonContent = Get-Content -Path $jsonFilePath -Raw -Encoding UTF8
        Write-Host "  JSON file loaded successfully" -ForegroundColor Green
    } catch {
        Write-Warning "Failed to read JSON file, using embedded content"
        $jsonContent = $embeddedJson
    }
}

# Parse JSON
try {
    $jsonObject = $jsonContent | ConvertFrom-Json
    Write-Host "  JSON parsed successfully" -ForegroundColor Green
} catch {
    Write-Error "Failed to parse JSON content: $_"
    exit 1
}

# Validate JSON structure
if (-not $jsonObject.pinnedList) {
    Write-Error "JSON does not contain 'pinnedList' property"
    exit 1
}

Write-Host "  Found $($jsonObject.pinnedList.Count) items to pin" -ForegroundColor Gray
Write-Host ""

# Build XML content for taskbar layout
# Reference: https://learn.microsoft.com/en-us/windows/configuration/taskbar/pinned-apps
Write-Host "Converting JSON to XML format..." -ForegroundColor Yellow

$xmlContent = @"
<?xml version="1.0" encoding="utf-8"?>
<LayoutModificationTemplate
    xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification"
    xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout"
    xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout"
    xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout"
    Version="1">
  <CustomTaskbarLayoutCollection>
    <defaultlayout:TaskbarLayout>
      <taskbar:TaskbarPinList>
"@

$pinnedCount = 0
$skippedCount = 0

foreach ($item in $jsonObject.pinnedList) {
    if ($item.desktopAppLink) {
        # Desktop application shortcut
        $shortcutPath = $item.desktopAppLink
        
        # Escape XML special characters (but preserve environment variables)
        $escapedPath = $shortcutPath -replace '&', '&amp;' -replace '<', '&lt;' -replace '>', '&gt;' -replace '"', '&quot;' -replace "'", '&apos;'
        
        $xmlContent += @"
        <taskbar:DesktopApp DesktopApplicationLinkPath="$escapedPath" />
"@
        $pinnedCount++
        Write-Host "  [OK] Desktop app: $shortcutPath" -ForegroundColor Green
    }
    elseif ($item.packagedAppId) {
        # UWP/Packaged application
        $appId = $item.packagedAppId
        
        # Escape XML special characters
        $appId = $appId -replace '&', '&amp;' -replace '<', '&lt;' -replace '>', '&gt;' -replace '"', '&quot;' -replace "'", '&apos;'
        
        $xmlContent += @"
        <taskbar:UWA AppUserModelID="$appId" />
"@
        $pinnedCount++
        Write-Host "  [OK] UWP app: $appId" -ForegroundColor Green
    }
    else {
        $skippedCount++
        Write-Warning "  Skipped item (no desktopAppLink or packagedAppId)"
    }
}

$xmlContent += @"
      </taskbar:TaskbarPinList>
    </defaultlayout:TaskbarLayout>
  </CustomTaskbarLayoutCollection>
</LayoutModificationTemplate>
"@

Write-Host ""
Write-Host "Conversion complete:" -ForegroundColor Cyan
Write-Host "  Pinned: $pinnedCount items" -ForegroundColor Green
if ($skippedCount -gt 0) {
    Write-Host "  Skipped: $skippedCount items" -ForegroundColor Yellow
}
Write-Host ""

# Deploy to default user profile
Write-Host "Deploying to default user profile..." -ForegroundColor Yellow

$DefaultUserProfile = "$env:SystemDrive\Users\Default"
$TaskbarLayoutPath = Join-Path $DefaultUserProfile "AppData\Local\Microsoft\Windows\Shell"

if (-not (Test-Path $TaskbarLayoutPath)) {
    New-Item -Path $TaskbarLayoutPath -ItemType Directory -Force | Out-Null
    Write-Host "  Created directory: $TaskbarLayoutPath" -ForegroundColor Gray
}

$LayoutModificationPath = Join-Path $TaskbarLayoutPath "LayoutModification.xml"

try {
    $xmlContent | Out-File -FilePath $LayoutModificationPath -Encoding UTF8 -Force
    Write-Host "  [OK] LayoutModification.xml deployed to: $LayoutModificationPath" -ForegroundColor Green
    Write-Host "  This will apply to all new user profiles" -ForegroundColor Gray
}
catch {
    Write-Error "Failed to deploy LayoutModification.xml: $_"
    exit 1
}

# Cleanup temp file if we downloaded it
if (Test-Path $jsonFilePath) {
    Remove-Item -Path $jsonFilePath -Force -ErrorAction SilentlyContinue
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "CIT Deployment Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Taskbar layout has been deployed to default user profile." -ForegroundColor Green
Write-Host "All new user profiles will get this taskbar configuration." -ForegroundColor Gray
Write-Host ""

### End Script ###
