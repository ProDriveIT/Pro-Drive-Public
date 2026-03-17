#description: Downloads a ZIP file from Azure Blob Storage and extracts it to a destination path
#tags: Nerdio, Azure Blob Storage, File Deployment

<#
.SYNOPSIS
    Downloads a ZIP file from Azure Blob Storage and extracts it to a specified destination.

.DESCRIPTION
    This script downloads a ZIP file from Azure Blob Storage using a SAS token,
    saves it to a temporary location, and extracts it to the specified destination path.
    
    The script handles:
    - Downloading from Azure Blob Storage with SAS token authentication
    - Extracting ZIP files
    - Cleaning up temporary files
    - Error handling and validation

.PARAMETER BlobStorageUrl
    Full URL to the blob file in Azure Storage (including container and blob name)

.PARAMETER SASToken
    SAS token for authentication (query string format)

.PARAMETER DestinationPath
    Path where the ZIP file should be extracted (e.g., "C:\")

.PARAMETER ZipFileName
    Name of the ZIP file (used for temporary storage)

.EXAMPLE
    .\upload-folder-to-c-drive.ps1 -BlobStorageUrl "https://storageaccount.blob.core.windows.net/container/file.zip" -SASToken "sp=r&st=..." -DestinationPath "C:\" -ZipFileName "file.zip"
    
.NOTES
    Requires: Administrator privileges
    Requires: Internet connection to access Azure Blob Storage
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BlobStorageUrl,
    
    [Parameter(Mandatory = $true)]
    [string]$SASToken,
    
    [Parameter(Mandatory = $true)]
    [string]$DestinationPath,
    
    [Parameter(Mandatory = $true)]
    [string]$ZipFileName
)

$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Download and Extract from Azure Blob Storage" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Build full download URL with SAS token
# Construct the full URL by appending SAS token as query string
# Note: Do NOT use [System.Uri] as it may re-encode the SAS token and break the signature
if ($BlobStorageUrl -match '\?') {
    $downloadUrl = "$BlobStorageUrl&$SASToken"
} else {
    $downloadUrl = "$BlobStorageUrl?$SASToken"
}

# Trim any whitespace that might have been introduced
$downloadUrl = $downloadUrl.Trim()

Write-Host "Configuration:" -ForegroundColor Yellow
Write-Host "  Source: $BlobStorageUrl" -ForegroundColor Gray
Write-Host "  Destination: $DestinationPath" -ForegroundColor Gray
Write-Host "  ZIP File: $ZipFileName" -ForegroundColor Gray
Write-Host "  Full URL length: $($downloadUrl.Length)" -ForegroundColor Gray
Write-Host "  Full URL (first 150 chars): $($downloadUrl.Substring(0, [Math]::Min(150, $downloadUrl.Length)))" -ForegroundColor Gray
Write-Host ""
Write-Host "DEBUG - Full URL being used:" -ForegroundColor Cyan
Write-Host $downloadUrl -ForegroundColor White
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
    if ([string]::IsNullOrWhiteSpace($downloadUrl)) {
        throw "Download URL is empty or null"
    }
    
    # Check for common URL issues
    if ($downloadUrl -notmatch '^https?://') {
        throw "Download URL does not start with http:// or https://"
    }
    
    $ProgressPreference = 'SilentlyContinue' # Suppress progress bar
    
    # Use the string URL directly - do NOT use UriBuilder as it may re-encode the SAS token
    # SAS tokens are sensitive to encoding changes and must be used exactly as provided
    Write-Host "  Attempting download with constructed URL..." -ForegroundColor Gray
    
    # Try Invoke-WebRequest first, but fall back to WebClient if URI parsing fails
    try {
        Invoke-WebRequest -Uri $downloadUrl -OutFile $zipPath -UseBasicParsing -ErrorAction Stop
    } catch {
        if ($_.Exception.Message -match 'Invalid URI|hostname could not be parsed') {
            Write-Host "  Invoke-WebRequest URI parsing failed, trying WebClient..." -ForegroundColor Yellow
            # Fallback to WebClient which handles URLs more leniently
            $webClient = New-Object System.Net.WebClient
            try {
                $webClient.DownloadFile($downloadUrl, $zipPath)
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
    Write-Host "Debug information:" -ForegroundColor Yellow
    Write-Host "  BlobStorageUrl: $BlobStorageUrl" -ForegroundColor Gray
    Write-Host "  SASToken (first 50 chars): $($SASToken.Substring(0, [Math]::Min(50, $SASToken.Length)))" -ForegroundColor Gray
    Write-Host "  Constructed URL (first 100 chars): $($downloadUrl.Substring(0, [Math]::Min(100, $downloadUrl.Length)))..." -ForegroundColor Gray
    Write-Host ""
    Write-Host "Troubleshooting:" -ForegroundColor Yellow
    Write-Host "  - Check SAS token is valid and not expired" -ForegroundColor Gray
    Write-Host "  - Verify network connectivity" -ForegroundColor Gray
    Write-Host "  - Verify blob storage URL is accessible" -ForegroundColor Gray
    Write-Host "  - Check that the URL does not contain invalid characters" -ForegroundColor Gray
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

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Extraction Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

exit 0

### End Script ###

