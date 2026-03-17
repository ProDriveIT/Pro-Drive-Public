#description: Converts StandardLayout.json to single-line format for Intune/GPO deployment
#tags: Nerdio, Taskbar, Intune, GPO

<#
.SYNOPSIS
    Converts StandardLayout.json to single-line format required for Intune/GPO deployment.

.DESCRIPTION
    Intune and GPO require the JSON configuration to be on a single line with no line breaks.
    This script reads the StandardLayout.json file and outputs it as a single line, ready
    to paste into Intune Settings Catalog or GPO policy.

.PARAMETER JsonFilePath
    Path to the StandardLayout.json file. Defaults to the StandardLayout.json in the templates folder.

.PARAMETER OutputPath
    Optional path to save the single-line JSON file. If not specified, outputs to console.

.EXAMPLE
    .\prepare-json-for-intune.ps1
    
    Outputs single-line JSON to console for copying.

.EXAMPLE
    .\prepare-json-for-intune.ps1 -OutputPath "C:\Temp\StandardLayout-SingleLine.json"
    
    Saves single-line JSON to file.

.NOTES
    This script is used to prepare JSON for Intune Settings Catalog or GPO "Configure Start Pins" policy.
    The JSON must be on a single line for these deployment methods.
    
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

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Prepare JSON for Intune/GPO Deployment" -ForegroundColor Cyan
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
    
    # Validate structure
    if (-not $jsonContent.pinnedList) {
        Write-Error "JSON file does not contain 'pinnedList' property"
        exit 1
    }
    
    # Check applyOnce setting
    if ($jsonContent.applyOnce -eq $false) {
        Write-Host "  Configuration: Apply once (users can customize)" -ForegroundColor Green
    } elseif ($jsonContent.applyOnce -eq $true) {
        Write-Warning "  Configuration: Will re-apply on each login (users cannot customize)"
    } else {
        Write-Warning "  Configuration: 'applyOnce' not set (default behavior may vary)"
    }
    
    Write-Host "  Found $($jsonContent.pinnedList.Count) items to pin" -ForegroundColor Gray
    Write-Host ""
} catch {
    Write-Error "Failed to parse JSON file: $_"
    exit 1
}

# Convert to single-line JSON (minified)
try {
    $singleLineJson = ($jsonContent | ConvertTo-Json -Compress -Depth 10)
    Write-Host "Converted to single-line format" -ForegroundColor Green
    Write-Host ""
} catch {
    Write-Error "Failed to convert JSON to single line: $_"
    exit 1
}

# Output or save
if ($OutputPath) {
    try {
        Set-Content -Path $OutputPath -Value $singleLineJson -Encoding UTF8 -NoNewline -Force
        Write-Host "Single-line JSON saved to: $OutputPath" -ForegroundColor Green
        Write-Host ""
        Write-Host "You can now:" -ForegroundColor Cyan
        Write-Host "  1. Copy the file contents to Intune Settings Catalog" -ForegroundColor Gray
        Write-Host "  2. Copy the file contents to GPO 'Configure Start Pins' policy" -ForegroundColor Gray
        Write-Host ""
    }
    catch {
        Write-Error "Failed to save output file: $_"
        exit 1
    }
} else {
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "Single-Line JSON (Copy this):" -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host $singleLineJson -ForegroundColor White
    Write-Host ""
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Instructions:" -ForegroundColor Yellow
    Write-Host "  1. Copy the JSON above (entire line)" -ForegroundColor Gray
    Write-Host "  2. Paste into Intune Settings Catalog → Configure Start Pins" -ForegroundColor Gray
    Write-Host "  3. Or paste into GPO → Configure Start Pins policy" -ForegroundColor Gray
    Write-Host ""
}

### End Script ###

