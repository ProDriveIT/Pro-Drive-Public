#description: Downloads and extracts CCH Apps folder to C:\ drive during image build
#tags: Nerdio, File deployment, CCH Apps

<#
.SYNOPSIS
    Downloads the CCHAPPS.zip file from Azure Blob Storage and extracts it to C:\ drive.

.DESCRIPTION
    This script downloads the CCHAPPS.zip file from Azure Blob Storage using a SAS token
    and extracts it to C:\ drive. If the ZIP file contains a root CCHAPPS folder,
    extracting to C:\ will create C:\CCHAPPS with all files inside it.

.NOTES
    Requires: Administrator privileges
    Requires: Internet connection to access Azure Blob Storage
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

# CCH Apps configuration - Full URL with SAS token
$BlobStorageUrl = "https://stavdcitscripts6009.blob.core.windows.net/cch-apps/CCHAPPS.zip?sp=r&st=2025-11-16T16:16:11Z&se=2027-11-17T00:31:11Z&spr=https&sv=2024-11-04&sr=b&sig=Objsbnrzk1aR6xq3Iwlspfpw9sf5BkCHmz%2BMPa8yOWU%3D"
$DestinationPath = "C:\"
$ZipFileName = "CCHAPPS.zip"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Download and Extract CCH Apps" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Configuration:" -ForegroundColor Yellow
Write-Host "  Source: Azure Blob Storage" -ForegroundColor Gray
Write-Host "  Destination: $DestinationPath" -ForegroundColor Gray
Write-Host "  ZIP File: $ZipFileName" -ForegroundColor Gray
Write-Host ""

# Create temp directory if it doesn't exist
$tempDir = $env:TEMP
if (-not (Test-Path $tempDir)) {
    New-Item -Path $tempDir -ItemType Directory -Force | Out-Null
}

$zipPath = Join-Path $tempDir $ZipFileName

# Download ZIP file
Write-Host "Downloading ZIP file from Azure Blob Storage..." -ForegroundColor Yellow
try {
    # Validate the URL string before attempting download
    if ([string]::IsNullOrWhiteSpace($BlobStorageUrl)) {
        throw "Blob storage URL is empty or null"
    }
    
    # Check for common URL issues
    if ($BlobStorageUrl -notmatch '^https?://') {
        throw "Blob storage URL does not start with http:// or https://"
    }
    
    $ProgressPreference = 'SilentlyContinue' # Suppress progress bar
    
    # Try Invoke-WebRequest first, but fall back to WebClient if URI parsing fails
    try {
        Write-Host "  Attempting download with Invoke-WebRequest..." -ForegroundColor Gray
        Invoke-WebRequest -Uri $BlobStorageUrl -OutFile $zipPath -UseBasicParsing -ErrorAction Stop
    } catch {
        if ($_.Exception.Message -match 'Invalid URI|hostname could not be parsed') {
            Write-Host "  Invoke-WebRequest URI parsing failed, trying WebClient..." -ForegroundColor Yellow
            # Fallback to WebClient which handles URLs more leniently
            $webClient = New-Object System.Net.WebClient
            try {
                $webClient.DownloadFile($BlobStorageUrl, $zipPath)
            } finally {
                $webClient.Dispose()
            }
        } else {
            throw
        }
    }
    
    if (-not (Test-Path $zipPath)) {
        throw "Downloaded file not found at: $zipPath"
    }
    
    $fileSize = (Get-Item $zipPath).Length / 1MB
    Write-Host "  Download completed: $([math]::Round($fileSize, 2)) MB" -ForegroundColor Green
    Write-Host "  Saved to: $zipPath" -ForegroundColor Gray
}
catch {
    Write-Error "Failed to download ZIP file: $_"
    Write-Host ""
    Write-Host "Troubleshooting:" -ForegroundColor Yellow
    Write-Host "  - Check SAS token is valid and not expired" -ForegroundColor Gray
    Write-Host "  - Verify network connectivity" -ForegroundColor Gray
    Write-Host "  - Verify blob storage URL is accessible" -ForegroundColor Gray
    exit 1
}

# Verify destination path exists
if (-not (Test-Path $DestinationPath)) {
    Write-Host "Creating destination path: $DestinationPath" -ForegroundColor Yellow
    try {
        New-Item -Path $DestinationPath -ItemType Directory -Force -ErrorAction Stop | Out-Null
        Write-Host "  Destination path created" -ForegroundColor Green
    }
    catch {
        Write-Error "Failed to create destination path: $_"
        Remove-Item -Path $zipPath -Force -ErrorAction SilentlyContinue
        exit 1
    }
}

# Extract ZIP file
Write-Host ""
Write-Host "Extracting ZIP file..." -ForegroundColor Yellow
try {
    Expand-Archive -Path $zipPath -DestinationPath $DestinationPath -Force -ErrorAction Stop
    Write-Host "  Extraction completed successfully" -ForegroundColor Green
    Write-Host "  Extracted to: $DestinationPath" -ForegroundColor Gray
}
catch {
    Write-Error "Failed to extract ZIP file: $_"
    Remove-Item -Path $zipPath -Force -ErrorAction SilentlyContinue
    exit 1
}

# Clean up ZIP file
Write-Host ""
Write-Host "Cleaning up temporary files..." -ForegroundColor Gray
try {
    Remove-Item -Path $zipPath -Force -ErrorAction Stop
    Write-Host "  Temporary ZIP file removed" -ForegroundColor Gray
}
catch {
    Write-Warning "Could not remove temporary ZIP file: $_"
    # Don't fail the script if cleanup fails
}

# Verify CCHAPPS folder exists
Write-Host ""
Write-Host "Verifying extraction..." -ForegroundColor Yellow
if (Test-Path "C:\CCHAPPS") {
    Write-Host "  [OK] CCHAPPS folder verified at: C:\CCHAPPS" -ForegroundColor Green
    $folderSize = (Get-ChildItem -Path "C:\CCHAPPS" -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1MB
    Write-Host "  Folder size: $([math]::Round($folderSize, 2)) MB" -ForegroundColor Gray
} else {
    Write-Warning "CCHAPPS folder not found at C:\CCHAPPS. Checking C:\ for extracted content..."
    $extractedItems = Get-ChildItem -Path "C:\" -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*CCH*" }
    if ($extractedItems) {
        Write-Host "  Found CCH-related folders: $($extractedItems.Name -join ', ')" -ForegroundColor Yellow
        Write-Host "  CCH Apps extraction completed (folder may be in different location)." -ForegroundColor Yellow
    } else {
        Write-Error "CCH Apps extraction may have failed - CCHAPPS folder not found."
        exit 1
    }
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "CCH Apps Upload Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

exit 0

### End Script ###

