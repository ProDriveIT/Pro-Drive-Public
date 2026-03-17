#description: Wrapper script to run FSLogix Status script with PowerShell 7 (for manual execution or advanced use)
#tags: Nerdio, FSLogix, Monitoring, PowerShell 7

<#
.SYNOPSIS
    Wrapper script to run FSLogix Status script using PowerShell 7.
    Handles non-interactive environments and console errors.

.DESCRIPTION
    This script ensures PowerShell 7 is available and runs the FSLogix Status script.
    It handles console errors in non-interactive environments (like Datto RMM).
    
    NOTE: For Datto RMM deployment, use deploy-fslogix-status-datto-rmm.ps1 instead.
    This script is for manual execution or advanced scenarios.

.PARAMETER AllUsers
    Show all FSLogix sessions (requires elevation)

.PARAMETER Watch
    Watch mode - refresh every N seconds

.PARAMETER Other parameters
    All other parameters from FSLogix-Status_v1.4.ps1 are supported and passed through

.EXAMPLE
    .\run-fslogix-status.ps1
    
.EXAMPLE
    .\run-fslogix-status.ps1 -AllUsers -Watch 30

.NOTES
    Requires: PowerShell 7.2+ (will check and provide instructions if not found)
    Script Location: C:\PD-Scripts\FSLogix-Status.ps1
#>

param(
    [switch]$AllUsers,
    [int]$Watch = 0,
    [switch]$IncludeEvents,
    [int]$EventCount = 3,
    [switch]$NoColor,
    [switch]$Ascii,
    [switch]$BeepOnError,
    [switch]$ShowConfig,
    [switch]$CheckShares,
    [int]$TailLogs = 0,
    [string]$ExportCsv,
    [string]$ExportJson,
    [switch]$Copy,
    [int]$WarnPct = 70,
    [int]$ErrorPct = 90,
    [switch]$FastSize,
    [int]$SizeCacheMinutes = 0,
    [switch]$InvalidateSizeCache,
    [int]$TopFolders = 0,
    [switch]$Diag,
    [string[]]$ComputerName = @(),
    [switch]$SizeShowPercentAlways,
    [switch]$SkipSizeRemote,
    [string]$PrometheusOutFile,
    [ValidateSet('Normal','Deuteranopia','Protanopia','Tritanopia','Monochrome')]
    [string]$ColorVision = 'Normal',
    [switch]$HighContrast,
    [switch]$PalettePreview
)

$ErrorActionPreference = 'Stop'

# Script location
$scriptPath = "C:\PD-Scripts\FSLogix-Status.ps1"

# Detect if running as SYSTEM or in non-interactive context (like Datto RMM)
# If so, automatically use -AllUsers to show all sessions
$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent()
$isSystem = $currentUser.Name -eq 'NT AUTHORITY\SYSTEM' -or $currentUser.User.Value -eq 'S-1-5-18'
$isServiceAccount = $currentUser.Name -like '*$' -or $env:USERNAME -eq 'SYSTEM'

# If running as SYSTEM/service account and -AllUsers not explicitly set, use -AllUsers
if ((-not $AllUsers) -and ($isSystem -or $isServiceAccount)) {
    Write-Host "Detected non-interactive context (running as: $($currentUser.Name))" -ForegroundColor Yellow
    Write-Host "Automatically using -AllUsers to show all FSLogix sessions..." -ForegroundColor Yellow
    Write-Host ""
    $AllUsers = $true
}

# Check if script exists
if (-not (Test-Path $scriptPath)) {
    Write-Error "FSLogix Status script not found at: $scriptPath"
    Write-Error "Please run install-fslogix-status-to-pd-scripts.ps1 first to download the script."
    exit 1
}

# Find PowerShell 7 executable
$pwshPath = $null

# Try common installation paths
$pwshPaths = @(
    "$env:ProgramFiles\PowerShell\7\pwsh.exe",
    "${env:ProgramFiles(x86)}\PowerShell\7\pwsh.exe",
    "$env:ProgramFiles\PowerShell\8\pwsh.exe",
    "${env:ProgramFiles(x86)}\PowerShell\8\pwsh.exe"
)

# Check if pwsh is in PATH
try {
    $pwshCheck = Get-Command pwsh -ErrorAction Stop
    $pwshPath = $pwshCheck.Source
    Write-Host "Found PowerShell 7 at: $pwshPath" -ForegroundColor Gray
} catch {
    # Try common paths
    foreach ($path in $pwshPaths) {
        if (Test-Path $path) {
            $pwshPath = $path
            Write-Host "Found PowerShell 7 at: $pwshPath" -ForegroundColor Gray
            break
        }
    }
}

if (-not $pwshPath) {
    Write-Error "PowerShell 7.2+ is required but not found."
    Write-Error ""
    Write-Error "Please install PowerShell 7 first:"
    Write-Error "  1. Run install-powershell7.ps1 script"
    Write-Error "  2. Or download from: https://aka.ms/powershell-release"
    Write-Error ""
    Write-Error "After installation, restart this script."
    exit 1
}

# Verify PowerShell 7 version
try {
    $versionOutput = & $pwshPath -Command '$PSVersionTable.PSVersion.ToString()' 2>&1
    $versionParts = $versionOutput -split '\.'
    $major = [int]$versionParts[0]
    $minor = [int]$versionParts[1]
    
    if ($major -lt 7 -or ($major -eq 7 -and $minor -lt 2)) {
        Write-Error "PowerShell 7.2+ is required. Found version: $versionOutput"
        exit 1
    }
    
    Write-Host "Using PowerShell 7 version: $versionOutput" -ForegroundColor Gray
} catch {
    Write-Warning "Could not verify PowerShell 7 version, but continuing..."
}

# Build parameter string
$params = @()
if ($AllUsers) { $params += '-AllUsers' }
if ($Watch -gt 0) { $params += "-Watch"; $params += $Watch }
if ($IncludeEvents) { $params += '-IncludeEvents' }
if ($EventCount -ne 3) { $params += "-EventCount"; $params += $EventCount }
if ($NoColor) { $params += '-NoColor' }
if ($Ascii) { $params += '-Ascii' }
if ($BeepOnError) { $params += '-BeepOnError' }
if ($ShowConfig) { $params += '-ShowConfig' }
if ($CheckShares) { $params += '-CheckShares' }
if ($TailLogs -gt 0) { $params += "-TailLogs"; $params += $TailLogs }
if ($ExportCsv) { $params += "-ExportCsv"; $params += "`"$ExportCsv`"" }
if ($ExportJson) { $params += "-ExportJson"; $params += "`"$ExportJson`"" }
if ($Copy) { $params += '-Copy' }
if ($WarnPct -ne 70) { $params += "-WarnPct"; $params += $WarnPct }
if ($ErrorPct -ne 90) { $params += "-ErrorPct"; $params += $ErrorPct }
if ($FastSize) { $params += '-FastSize' }
if ($SizeCacheMinutes -gt 0) { $params += "-SizeCacheMinutes"; $params += $SizeCacheMinutes }
if ($InvalidateSizeCache) { $params += '-InvalidateSizeCache' }
if ($TopFolders -gt 0) { $params += "-TopFolders"; $params += $TopFolders }
if ($Diag) { $params += '-Diag' }
if ($ComputerName.Count -gt 0) { $params += "-ComputerName"; $params += ($ComputerName -join ',') }
if ($SizeShowPercentAlways) { $params += '-SizeShowPercentAlways' }
if ($SkipSizeRemote) { $params += '-SkipSizeRemote' }
if ($PrometheusOutFile) { $params += "-PrometheusOutFile"; $params += "`"$PrometheusOutFile`"" }
if ($ColorVision -ne 'Normal') { $params += "-ColorVision"; $params += $ColorVision }
if ($HighContrast) { $params += '-HighContrast' }
if ($PalettePreview) { $params += '-PalettePreview' }

# Run the script with PowerShell 7
Write-Host "Running FSLogix Status script with PowerShell 7..." -ForegroundColor Cyan
Write-Host ""

# Create a wrapper script that overrides Clear-Host before running the main script
# This handles non-interactive console errors in Datto RMM and other environments
$wrapperScript = Join-Path $env:TEMP "FSLogix-Status-Wrapper-$(Get-Random).ps1"

try {
    # Create wrapper script content
    $wrapperContent = @"
# Wrapper script to handle non-interactive console environments
`$ErrorActionPreference = 'Continue'

# Override Clear-Host globally to prevent console cursor errors
function global:Clear-Host {
    try {
        # Try to clear using Console class (works in more environments)
        if ([Console]::IsOutputRedirected -eq `$false) {
            [Console]::Clear()
        }
    } catch {
        # Silently ignore - non-interactive environments don't need screen clearing
        # This is harmless and the script will continue normally
    }
}

# Also override Host.UI.RawUI operations that might fail
try {
    `$originalRawUI = `$Host.UI.RawUI
    `$Host.UI.RawUI | Add-Member -MemberType ScriptMethod -Name SetBufferSize -Value { param(`$size) } -Force -ErrorAction SilentlyContinue
    `$Host.UI.RawUI | Add-Member -MemberType ScriptMethod -Name SetWindowPosition -Value { param(`$position) } -Force -ErrorAction SilentlyContinue
    `$Host.UI.RawUI | Add-Member -MemberType ScriptProperty -Name CursorPosition -Value { 
        [System.Management.Automation.PSProperty]::new('CursorPosition', [System.Management.Automation.PSVariable]::new('CursorPosition', `$null))
    } -Force -ErrorAction SilentlyContinue
} catch {
    # Ignore - not critical
}

# Run the actual script
try {
    & `"$scriptPath`" $($params -join ' ')
    exit `$LASTEXITCODE
} catch {
    # Filter console-related errors but keep real errors
    if (`$_.Exception.Message -match 'CursorPosition|handle is invalid|RawUI|Exception setting') {
        # Console errors are harmless - script should continue
        # Try running again with error suppression
        `$ErrorActionPreference = 'SilentlyContinue'
        & `"$scriptPath`" $($params -join ' ') 2>&1 | Where-Object {
            `$line = `$_.ToString()
            if (`$line -match 'CursorPosition|handle is invalid|RawUI|Exception setting|\[31;1m.*CursorPosition') {
                return `$false
            }
            return `$true
        }
        exit `$LASTEXITCODE
    } else {
        Write-Error `$_
        exit 1
    }
}
"@

    # Write wrapper script
    Set-Content -Path $wrapperScript -Value $wrapperContent -Encoding UTF8 -Force

    # Execute the wrapper script
    & $pwshPath -File $wrapperScript 2>&1 | ForEach-Object {
        $line = $_.ToString()
        # Filter out ANSI-wrapped console cursor errors
        if ($line -match '\[31;1m.*CursorPosition.*\[0m' -or 
            $line -match 'Exception setting.*CursorPosition.*handle is invalid' -or
            $line -match 'FSLogix-Status\.ps1:.*CursorPosition' -or
            $line -match 'CursorPosition.*handle is invalid') {
            # Skip console cursor errors
            return
        }
        # Output everything else
        if ($_ -is [System.Management.Automation.ErrorRecord]) {
            # Only write non-console errors
            if ($_.Exception.Message -notmatch 'CursorPosition|handle is invalid|RawUI|Exception setting') {
                Write-Error $_
            }
        } else {
            Write-Output $_
        }
    }
    
    # Exit with the script's exit code if available
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne $null) {
        exit $LASTEXITCODE
    }
} catch {
    Write-Error "Failed to run script: $_"
    exit 1
} finally {
    # Clean up wrapper script
    if (Test-Path $wrapperScript) {
        Remove-Item -Path $wrapperScript -Force -ErrorAction SilentlyContinue
    }
}

### End Script ###

