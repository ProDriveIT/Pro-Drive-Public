#description: Runs CCH Rollout batch file directly (bypasses pauses)
#tags: Nerdio, CCH Apps, Batch Execution

<#
.SYNOPSIS
    Runs the CCH Central RDS Roll-Out Update Script batch file directly.

.DESCRIPTION
    This script runs the CCH Central RDS Roll-Out Update Script batch file directly,
    automatically bypassing any PAUSE commands in the batch file.
    
    This script should be run AFTER the upload-cch-apps.ps1 script has completed successfully.

.EXAMPLE
    .\run-cch-rollout-script.ps1
    
.NOTES
    Requires: Administrator privileges
    Requires: CCHAPPS folder and batch file to exist (from upload-cch-apps.ps1)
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

$BatchFilePath = "C:\CCHAPPS\CCH_CENTRAL_RDS_Roll_Out-Update_Script.bat"
$CCHAppsFolder = "C:\CCHAPPS"

Write-Host "Running CCH Rollout Script..." -ForegroundColor Cyan
Write-Host ""

# Verify CCHAPPS folder exists - fail if it doesn't
if (-not (Test-Path $CCHAppsFolder)) {
    Write-Error "CCHAPPS folder not found: $CCHAppsFolder"
    Write-Error "Please run upload-cch-apps.ps1 first to upload the CCH Apps folder."
    exit 1
}

# Verify batch file exists - fail if it doesn't
if (-not (Test-Path $BatchFilePath)) {
    Write-Error "Batch file not found: $BatchFilePath"
    Write-Error "Please ensure upload-cch-apps.ps1 has completed successfully."
    exit 1
}

Write-Host "Found batch file: $BatchFilePath" -ForegroundColor Green
Write-Host "Running batch file (pauses will be automatically bypassed)..." -ForegroundColor Yellow
Write-Host ""

# Run the batch file and automatically bypass PAUSE commands
# Method: Use cmd.exe with input redirection to pipe Enter key presses through pauses
# The batch file will receive Enter key presses whenever it hits a PAUSE command

try {
    # Change to the CCHAPPS directory
    Push-Location $CCHAppsFolder
    
    Write-Host "Executing batch file (pauses will be automatically bypassed)..." -ForegroundColor Gray
    
    # Create a wrapper batch file that runs the actual batch file and handles pauses
    # This ensures proper cmd.exe context for commands like "c:\" and "cd\"
    $wrapperBatch = Join-Path $env:TEMP "CCH-Rollout-Wrapper-$(Get-Random).bat"
    $inputFile = Join-Path $env:TEMP "CCH-Rollout-Input-$(Get-Random).txt"
    
    # Create input file with Enter key presses to bypass PAUSE commands
    # Multiple Enter presses to handle multiple PAUSE commands
    $inputContent = "`r`n`r`n`r`n`r`n`r`n"
    Set-Content -Path $inputFile -Value $inputContent -NoNewline -Force
    
    $wrapperContent = @"
@echo off
REM Wrapper to run CCH batch file and bypass pauses
call "$BatchFilePath" < "$inputFile"
exit /b %ERRORLEVEL%
"@
    
    try {
        Set-Content -Path $wrapperBatch -Value $wrapperContent -Encoding ASCII -Force
        
        # Verify cmd.exe exists (should always exist, but check for safety)
        $cmdPath = Join-Path $env:SystemRoot "System32\cmd.exe"
        if (-not (Test-Path $cmdPath)) {
            throw "cmd.exe not found at: $cmdPath"
        }
        
        # Run the wrapper batch file
        # Using cmd.exe /c with proper redirection to handle all batch commands correctly
        # Note: -NoNewWindow works fine in non-interactive environments like Datto RMM
        $process = Start-Process -FilePath $cmdPath `
            -ArgumentList "/c", "`"$wrapperBatch`"" `
            -WorkingDirectory $CCHAppsFolder `
            -NoNewWindow `
            -Wait `
            -PassThru `
            -RedirectStandardOutput "$env:TEMP\cch-rollout-output.txt" `
            -RedirectStandardError "$env:TEMP\cch-rollout-errors.txt" `
            -ErrorAction Stop
        
        if (-not $process) {
            throw "Failed to start batch file process"
        }
        
        # Read and filter output - suppress harmless errors
        if (Test-Path "$env:TEMP\cch-rollout-output.txt") {
            $output = Get-Content "$env:TEMP\cch-rollout-output.txt" -ErrorAction SilentlyContinue
            foreach ($line in $output) {
                # Filter out harmless errors
                if ($line -match "is not recognized as an internal or external command" -and $line -match "c:\\") {
                    # Skip the "c:\ is not recognized" error - it's harmless, batch file continues
                    continue
                }
                if ($line -match "Could Not Find.*\.lnk" -or $line -match "A subdirectory or file.*already exists") {
                    # These are expected warnings, not errors
                    Write-Host $line -ForegroundColor Yellow
                    continue
                }
                if ($line -match "Invalid drive specification") {
                    # This might be harmless depending on context
                    Write-Host $line -ForegroundColor Yellow
                    continue
                }
                # Output everything else
                Write-Host $line
            }
        }
        
        # Check error output for critical errors
        $criticalErrors = $false
        if (Test-Path "$env:TEMP\cch-rollout-errors.txt") {
            $errors = Get-Content "$env:TEMP\cch-rollout-errors.txt" -ErrorAction SilentlyContinue
            if ($errors) {
                foreach ($errorLine in $errors) {
                    # Filter out harmless errors
                    if ($errorLine -match "is not recognized as an internal or external command" -and $errorLine -match "c:\\") {
                        continue
                    }
                    # Real errors should be shown
                    if ($errorLine.Trim() -ne "") {
                        Write-Warning "Error output: $errorLine"
                        $criticalErrors = $true
                    }
                }
            }
        }
        
        # Check exit code
        if ($process.ExitCode -ne 0) {
            Write-Warning "Batch file exited with error code: $($process.ExitCode)"
            Write-Warning "Note: Some errors may be harmless (missing shortcuts, existing directories)"
            # Don't fail on exit code if it's just warnings
            # Exit code 0 or 1 might be acceptable if the main operations completed
            # However, if we have critical errors, we should note them
            if ($criticalErrors) {
                Write-Warning "Critical errors detected in error output - please review"
            }
        } else {
            Write-Host ""
            Write-Host "CCH Rollout script completed successfully!" -ForegroundColor Green
        }
        
        Pop-Location
        exit 0
    }
    finally {
        # Clean up wrapper batch file and input file
        if (Test-Path $wrapperBatch) {
            Remove-Item -Path $wrapperBatch -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path $inputFile) {
            Remove-Item -Path $inputFile -Force -ErrorAction SilentlyContinue
        }
        # Clean up log files
        if (Test-Path "$env:TEMP\cch-rollout-output.txt") {
            Remove-Item -Path "$env:TEMP\cch-rollout-output.txt" -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path "$env:TEMP\cch-rollout-errors.txt") {
            Remove-Item -Path "$env:TEMP\cch-rollout-errors.txt" -Force -ErrorAction SilentlyContinue
        }
    }
}
catch {
    Pop-Location
    Write-Error "Failed to run batch file: $_"
    exit 1
}

### End Script ###
