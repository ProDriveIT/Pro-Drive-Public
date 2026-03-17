#description: Deploys taskbar layout from JSON file to all users (applies once, allows user customization)
#tags: Nerdio, Taskbar, GPO, Intune

<#
.SYNOPSIS
    Deploys taskbar layout from StandardLayout.json to all users using LayoutModification.xml.
    Configuration applies once and allows users to customize afterward.

.DESCRIPTION
    This script reads the StandardLayout.json file (Windows 11 Start pins format) and converts it 
    to Windows LayoutModification.xml format for taskbar pinning. The layout is deployed to the 
    default user profile so all new users get the configured taskbar layout.
    
    IMPORTANT: This configuration applies ONCE and does NOT lock the taskbar. Users can customize
    the taskbar after the initial layout is applied. The layout is not re-enforced on subsequent logins.
    
    The script supports both desktopAppLink (shortcuts) and packagedAppId (UWP apps) entries.
    
    Reference: https://learn.microsoft.com/en-us/windows/configuration/start/layout

.PARAMETER JsonFilePath
    Path to the StandardLayout.json file. Defaults to the StandardLayout.json in the templates folder.

.PARAMETER OutputPath
    Optional path to save the generated XML file. If not specified, only deploys to default user profile.

.EXAMPLE
    .\deploy-taskbar-layout-from-json.ps1
    
.EXAMPLE
    .\deploy-taskbar-layout-from-json.ps1 -JsonFilePath "C:\Path\To\StandardLayout.json"
    
.NOTES
    Requires: Administrator privileges
    This script creates LayoutModification.xml in the default user profile.
    The taskbar layout applies once and users can customize it afterward.
    For GPO deployment, use the XML file created by this script.
    For Intune deployment, use the Settings Catalog policy.
    
    Reference: https://learn.microsoft.com/en-us/windows/configuration/start/layout
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$JsonFilePath = (Join-Path $PSScriptRoot "..\templates\StandardLayout.json"),
    
    [Parameter(Mandatory = $false)]
    [string]$OutputPath = ""
)

$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Deploy Taskbar Layout from JSON" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Read JSON file
Write-Host "Reading JSON file..." -ForegroundColor Yellow
if (-not (Test-Path $JsonFilePath)) {
    Write-Error "JSON file not found: $JsonFilePath"
    exit 1
}

try {
    $jsonContent = Get-Content -Path $JsonFilePath -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-Host "  JSON file loaded successfully" -ForegroundColor Green
} catch {
    Write-Error "Failed to parse JSON file: $_"
    exit 1
}

# Validate JSON structure
if (-not $jsonContent.pinnedList) {
    Write-Error "JSON file does not contain 'pinnedList' property"
    exit 1
}

# Check for applyOnce setting
if ($null -eq $jsonContent.applyOnce) {
    Write-Warning "  JSON file does not contain 'applyOnce' property. Consider adding 'applyOnce':false to allow user customization."
} elseif ($jsonContent.applyOnce -eq $false) {
    Write-Host "  Configuration set to apply once (users can customize afterward)" -ForegroundColor Green
} else {
    Write-Warning "  Configuration will re-apply on each login (users cannot customize)"
}

Write-Host "  Found $($jsonContent.pinnedList.Count) items to pin" -ForegroundColor Gray
Write-Host ""

# Note: Environment variables (e.g., %ALLUSERSPROFILE%, %APPDATA%) are preserved in paths
# They will be resolved per-user at runtime by Windows

# Build XML content
Write-Host "Converting JSON to XML format..." -ForegroundColor Yellow

# Build XML content for taskbar layout
# Reference: https://learn.microsoft.com/en-us/windows/configuration/taskbar/pinned-apps
# Note: Environment variables in paths are preserved (not resolved) for per-user expansion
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

foreach ($item in $jsonContent.pinnedList) {
    if ($item.desktopAppLink) {
        # Desktop application shortcut
        # Keep environment variables as-is (e.g., %ALLUSERSPROFILE%, %APPDATA%) for per-user expansion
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
        Write-Warning "  Skipped item (no desktopAppLink or packagedAppId): $($item | ConvertTo-Json -Compress)"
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

# Optionally save XML to output path
if ($OutputPath) {
    try {
        $xmlContent | Out-File -FilePath $OutputPath -Encoding UTF8 -Force
        Write-Host ""
        Write-Host "XML file also saved to: $OutputPath" -ForegroundColor Green
    }
    catch {
        Write-Warning "Could not save XML to output path: $_"
    }
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Deployment Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Taskbar layout XML has been generated." -ForegroundColor Green
Write-Host ""
if ($OutputPath) {
    Write-Host "Next steps for GPO deployment:" -ForegroundColor Yellow
    Write-Host "  1. Copy the XML file to a network share (e.g., \\yourdomain.com\NETLOGON\Scripts\)" -ForegroundColor Gray
    Write-Host "  2. Create/Edit GPO: Computer Configuration → Administrative Templates → Start Menu and Taskbar" -ForegroundColor Gray
    Write-Host "  3. Enable 'Start Layout' policy and specify the UNC path to the XML file" -ForegroundColor Gray
    Write-Host "  4. Link the GPO to your AVD Session Hosts OU" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Reference: https://learn.microsoft.com/en-us/windows/configuration/taskbar/pinned-apps" -ForegroundColor Cyan
} else {
    Write-Host "Taskbar layout has been deployed to the default user profile." -ForegroundColor Green
    Write-Host "New users will automatically get this taskbar configuration." -ForegroundColor Gray
    Write-Host ""
    Write-Host "For GPO deployment, use -OutputPath to generate XML file for network share." -ForegroundColor Yellow
}
Write-Host ""

### End Script ###

