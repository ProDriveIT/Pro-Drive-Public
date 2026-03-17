#description: Applies taskbar layout to existing FSLogix profiles (one-time application)
#tags: Nerdio, Taskbar, FSLogix, Profile Management

<#
.SYNOPSIS
    Applies taskbar layout XML to existing FSLogix user profiles.

.DESCRIPTION
    This script copies the taskbar layout XML file to existing FSLogix profile containers,
    allowing the layout to be applied to users who already have profiles. This is useful when
    you want to apply the layout once without using GPO (which re-enforces on refresh).
    
    The script:
    - Mounts FSLogix profile containers (VHD/VHDX files)
    - Copies LayoutModification.xml to each user's profile
    - Unmounts the containers
    - Applies layout on next user login (one-time, not re-enforced)

.PARAMETER XmlFilePath
    Path to the LayoutModification.xml file. Defaults to generating from StandardLayout.json.

.PARAMETER ProfileSharePath
    UNC path to the FSLogix profile share (e.g., \\fileserver\profiles).

.PARAMETER UserSamAccountName
    Optional: Specific user SAM account name to apply to. If not specified, applies to all profiles.

.EXAMPLE
    .\apply-taskbar-layout-to-existing-fslogix-profiles.ps1 -ProfileSharePath "\\fileserver\profiles"
    
    Applies layout to all existing FSLogix profiles.

.EXAMPLE
    .\apply-taskbar-layout-to-existing-fslogix-profiles.ps1 -ProfileSharePath "\\fileserver\profiles" -UserSamAccountName "jdoe"
    
    Applies layout to a specific user's profile.

.NOTES
    Requires: Administrator privileges
    Requires: FSLogix profile containers to be accessible
    This script applies the layout ONCE - it does not re-enforce like GPO does.
    
    WARNING: This script modifies user profiles. Test in a non-production environment first.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProfileSharePath,
    
    [Parameter(Mandatory = $false)]
    [string]$XmlFilePath = "",
    
    [Parameter(Mandatory = $false)]
    [string]$UserSamAccountName = ""
)

$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Apply Taskbar Layout to FSLogix Profiles" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Generate XML file if not provided
if ([string]::IsNullOrEmpty($XmlFilePath)) {
    Write-Host "Generating XML file from StandardLayout.json..." -ForegroundColor Yellow
    $scriptPath = Join-Path $PSScriptRoot "deploy-taskbar-layout-from-json.ps1"
    $tempXmlPath = Join-Path $env:TEMP "TaskbarLayout-$(Get-Date -Format 'yyyyMMddHHmmss').xml"
    
    if (Test-Path $scriptPath) {
        & $scriptPath -OutputPath $tempXmlPath
        $XmlFilePath = $tempXmlPath
    } else {
        Write-Error "Could not find deploy-taskbar-layout-from-json.ps1 script. Please provide -XmlFilePath parameter."
        exit 1
    }
}

# Verify XML file exists
if (-not (Test-Path $XmlFilePath)) {
    Write-Error "XML file not found: $XmlFilePath"
    exit 1
}

Write-Host "Using XML file: $XmlFilePath" -ForegroundColor Green
Write-Host "Profile share: $ProfileSharePath" -ForegroundColor Green
Write-Host ""

# Verify profile share is accessible
if (-not (Test-Path $ProfileSharePath)) {
    Write-Error "Profile share not accessible: $ProfileSharePath"
    exit 1
}

# Find FSLogix profile containers
Write-Host "Searching for FSLogix profile containers..." -ForegroundColor Yellow

$profilePattern = if ([string]::IsNullOrEmpty($UserSamAccountName)) {
    "*.vhd", "*.vhdx"
} else {
    "*$UserSamAccountName*.vhd", "*$UserSamAccountName*.vhdx"
}

$profileFiles = Get-ChildItem -Path $ProfileSharePath -Include $profilePattern -Recurse -ErrorAction SilentlyContinue

if ($profileFiles.Count -eq 0) {
    Write-Warning "No FSLogix profile containers found matching the criteria."
    exit 0
}

Write-Host "Found $($profileFiles.Count) profile container(s)" -ForegroundColor Green
Write-Host ""

# Function to mount VHD/VHDX
function Mount-ProfileContainer {
    param([string]$FilePath)
    
    try {
        $disk = Mount-VHD -Path $FilePath -PassThru -ErrorAction Stop
        $diskNumber = $disk.Number
        $partition = Get-Partition -DiskNumber $diskNumber | Where-Object {$_.Type -eq 'Basic'} | Select-Object -First 1
        
        if ($partition) {
            $driveLetter = $partition.DriveLetter
            if (-not $driveLetter) {
                # Assign a drive letter
                $availableLetter = (Get-Partition -DiskNumber $diskNumber | Get-Volume | Where-Object {$null -eq $_.DriveLetter}).DriveLetter
                if (-not $availableLetter) {
                    # Find next available drive letter
                    $usedLetters = (Get-Partition | Get-Volume | Where-Object {$_.DriveLetter}).DriveLetter
                    $allLetters = 90..65 | ForEach-Object {[char]$_} # Z to A
                    $availableLetter = $allLetters | Where-Object {$_ -notin $usedLetters} | Select-Object -First 1
                }
                if ($availableLetter) {
                    $partition | Set-Partition -NewDriveLetter $availableLetter
                    $driveLetter = $availableLetter
                }
            }
            
            if ($driveLetter) {
                return ":\"
            }
        }
        return $null
    } catch {
        Write-Warning "Failed to mount $FilePath : $_"
        return $null
    }
}

# Function to unmount VHD/VHDX
function Dismount-ProfileContainer {
    param([string]$FilePath)
    
    try {
        Dismount-VHD -Path $FilePath -ErrorAction Stop
    } catch {
        Write-Warning "Failed to unmount $FilePath : $_"
    }
}

# Process each profile
$successCount = 0
$failedCount = 0

foreach ($profileFile in $profileFiles) {
    $userName = $profileFile.BaseName
    Write-Host "Processing profile: $userName" -ForegroundColor Cyan
    
    # Mount the profile container
    $mountPath = Mount-ProfileContainer -FilePath $profileFile.FullName
    
    if ($mountPath) {
        try {
            # Find the mounted drive
            $mountedDisk = Get-Disk | Where-Object {$_.Path -eq $profileFile.FullName} | Select-Object -First 1
            if ($mountedDisk) {
                $volume = Get-Partition -DiskNumber $mountedDisk.Number | Get-Volume | Where-Object {$null -ne $_.DriveLetter} | Select-Object -First 1
                if ($volume) {
                    $driveLetter = $volume.DriveLetter
                    $profilePath = "$driveLetter`:\Users\$userName"
                    
                    if (Test-Path $profilePath) {
                        $shellPath = Join-Path $profilePath "AppData\Local\Microsoft\Windows\Shell"
                        
                        # Create Shell directory if it doesn't exist
                        if (-not (Test-Path $shellPath)) {
                            New-Item -Path $shellPath -ItemType Directory -Force | Out-Null
                        }
                        
                        # Copy XML file
                        $targetPath = Join-Path $shellPath "LayoutModification.xml"
                        Copy-Item -Path $XmlFilePath -Destination $targetPath -Force
                        
                        Write-Host "  [OK] Layout applied to $userName" -ForegroundColor Green
                        $successCount++
                    } else {
                        Write-Warning "  Profile path not found: $profilePath"
                        $failedCount++
                    }
                } else {
                    Write-Warning "  Could not determine drive letter for mounted container"
                    $failedCount++
                }
            } else {
                Write-Warning "  Could not find mounted disk"
                $failedCount++
            }
        }
        catch {
            Write-Warning "  Failed to copy layout: $_"
            $failedCount++
        }
        finally {
            # Unmount the container
            Dismount-ProfileContainer -FilePath $profileFile.FullName
        }
    } else {
        Write-Warning "  Failed to mount profile container"
        $failedCount++
    }
    
    Write-Host ""
}

# Summary
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Summary" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Successfully applied: $successCount profile(s)" -ForegroundColor Green
Write-Host "Failed: $failedCount profile(s)" -ForegroundColor $(if ($failedCount -gt 0) { "Red" } else { "Gray" })
Write-Host ""
Write-Host "Note: Users will see the new taskbar layout on their next login." -ForegroundColor Yellow
Write-Host "      The layout applies once and does not re-enforce like GPO." -ForegroundColor Yellow
Write-Host ""

# Cleanup temp XML if we generated it
if ($XmlFilePath -eq $tempXmlPath -and (Test-Path $tempXmlPath)) {
    Remove-Item -Path $tempXmlPath -Force -ErrorAction SilentlyContinue
}

### End Script ###

