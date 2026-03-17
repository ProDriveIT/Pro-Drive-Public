#description: Test script to verify CCH Apps download URL works
#tags: Testing, CCH Apps

<#
.SYNOPSIS
    Tests the CCH Apps download URL to verify it's accessible before running the full upload script.

.DESCRIPTION
    This script constructs the same URL that upload-folder-to-c-drive.ps1 uses and tests if it's accessible.
    Use this to verify the blob storage URL and SAS token are correct before running the full build.

.EXAMPLE
    .\test-cch-download-url.ps1
#>

$ErrorActionPreference = 'Stop'

# Same configuration as upload-cch-apps.ps1
$BlobStorageUrl = "https://stavdcitscripts6009.blob.core.windows.net/cch-apps/CCHAPPS.zip"
$SASToken = "sp=r&st=2025-11-06T08:54:30Z&se=2028-11-06T17:09:30Z&spr=https&sv=2024-11-04&sr=b&sig=wsfyObMgWJtOkh61PDH0BERi%2Fx27%2FICMsJ%2FM%2BSYDA2c%3D"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Testing CCH Apps Download URL" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Build the full URL
if ($BlobStorageUrl -match '\?') {
    $downloadUrl = "$BlobStorageUrl&$SASToken"
} else {
    $downloadUrl = "$BlobStorageUrl?$SASToken"
}
$downloadUrl = $downloadUrl.Trim()

Write-Host "Configuration:" -ForegroundColor Yellow
Write-Host "  BlobStorageUrl: $BlobStorageUrl" -ForegroundColor Gray
Write-Host "  SASToken length: $($SASToken.Length)" -ForegroundColor Gray
Write-Host "  SASToken (first 50 chars): $($SASToken.Substring(0, [Math]::Min(50, $SASToken.Length)))..." -ForegroundColor Gray
Write-Host ""
Write-Host "Full URL:" -ForegroundColor Yellow
Write-Host $downloadUrl -ForegroundColor White
Write-Host ""
Write-Host "URL Details:" -ForegroundColor Yellow
Write-Host "  Total length: $($downloadUrl.Length) characters" -ForegroundColor Gray
Write-Host ""

# Test 1: Try to parse as URI
Write-Host "Test 1: URI Parsing..." -ForegroundColor Cyan
try {
    $uri = [System.Uri]$downloadUrl
    Write-Host "  ✓ URI parsed successfully" -ForegroundColor Green
    Write-Host "    Scheme: $($uri.Scheme)" -ForegroundColor Gray
    Write-Host "    Host: $($uri.Host)" -ForegroundColor Gray
    Write-Host "    Path: $($uri.AbsolutePath)" -ForegroundColor Gray
    Write-Host "    Query length: $($uri.Query.Length)" -ForegroundColor Gray
} catch {
    Write-Host "  ✗ URI parsing failed: $_" -ForegroundColor Red
    Write-Host ""
    Write-Host "This is the error you're seeing. Let's try WebClient instead..." -ForegroundColor Yellow
}

Write-Host ""

# Test 2: Try HEAD request with Invoke-WebRequest
Write-Host "Test 2: HEAD Request with Invoke-WebRequest..." -ForegroundColor Cyan
try {
    $ProgressPreference = 'SilentlyContinue'
    $response = Invoke-WebRequest -Uri $downloadUrl -Method Head -UseBasicParsing -ErrorAction Stop
    Write-Host "  ✓ HEAD request successful" -ForegroundColor Green
    Write-Host "    Status Code: $($response.StatusCode)" -ForegroundColor Gray
    Write-Host "    Content Length: $($response.Headers.'Content-Length') bytes" -ForegroundColor Gray
    Write-Host "    Content Type: $($response.Headers.'Content-Type')" -ForegroundColor Gray
} catch {
    Write-Host "  ✗ Invoke-WebRequest failed: $_" -ForegroundColor Red
    Write-Host "    Error Type: $($_.Exception.GetType().FullName)" -ForegroundColor Gray
    Write-Host "    Error Message: $($_.Exception.Message)" -ForegroundColor Gray
}

Write-Host ""

# Test 3: Try WebClient (fallback method)
Write-Host "Test 3: WebClient Download (fallback method)..." -ForegroundColor Cyan
try {
    $testFile = Join-Path $env:TEMP "CCHAPPS-test-$(Get-Random).zip"
    $webClient = New-Object System.Net.WebClient
    try {
        Write-Host "  Attempting download to: $testFile" -ForegroundColor Gray
        $webClient.DownloadFile($downloadUrl, $testFile)
        
        if (Test-Path $testFile) {
            $fileSize = (Get-Item $testFile).Length
            Write-Host "  ✓ Download successful!" -ForegroundColor Green
            Write-Host "    File size: $fileSize bytes ($([math]::Round($fileSize / 1MB, 2)) MB)" -ForegroundColor Gray
            Write-Host "    File path: $testFile" -ForegroundColor Gray
            
            # Clean up test file
            Remove-Item -Path $testFile -Force -ErrorAction SilentlyContinue
            Write-Host "    Test file cleaned up" -ForegroundColor Gray
        } else {
            Write-Host "  ✗ Download appeared to succeed but file not found" -ForegroundColor Red
        }
    } finally {
        $webClient.Dispose()
    }
} catch {
    Write-Host "  ✗ WebClient download failed: $_" -ForegroundColor Red
    Write-Host "    Error Type: $($_.Exception.GetType().FullName)" -ForegroundColor Gray
    Write-Host "    Error Message: $($_.Exception.Message)" -ForegroundColor Gray
    if (Test-Path $testFile) {
        Remove-Item -Path $testFile -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Test Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "If Test 3 (WebClient) succeeded, the upload script should work." -ForegroundColor Yellow
Write-Host "The upload script will automatically fall back to WebClient if Invoke-WebRequest fails." -ForegroundColor Gray
Write-Host ""

### End Script ###

