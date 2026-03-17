<#
.SYNOPSIS
    All-in-one FSLogix profile management tool for Azure Files shares.

.DESCRIPTION
    Interactive script that connects to an Azure Files share and lets you choose
    from the following operations:

      1) Report on profile sizes  — top-N largest profiles, totals, optional CSV export
      2) Delete old profiles      — remove VHD(X) files older than N days, clean up empty dirs

    Authenticates once (storage key or Azure AD) and prompts for all inputs at
    runtime — no need to edit the script.

.EXAMPLE
    .\QuickFSLogixCleanUp.ps1

.NOTES
    Tags: FSLogix, Azure Files, Cleanup, Reporting
    Requires: Az.Storage module (Install-Module Az.Storage)
#>

[CmdletBinding()]
param()

#region ── Prerequisites ──────────────────────────────────────────────────────
$ErrorActionPreference = 'Stop'
$VerbosePreference     = 'Continue'

if (-not (Get-Module -ListAvailable -Name Az.Storage)) {
    Write-Error "The Az.Storage module is required but not installed. Run:  Install-Module Az.Storage -Scope CurrentUser"
    return
}
Import-Module Az.Storage -ErrorAction Stop
#endregion

#region ── Collect common input ───────────────────────────────────────────────
Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "   FSLogix Profile Management Tool" -ForegroundColor Cyan
Write-Host "============================================`n" -ForegroundColor Cyan

$StorageAccountName = Read-Host -Prompt "Storage Account Name"
if ([string]::IsNullOrWhiteSpace($StorageAccountName)) { Write-Error "Storage Account Name cannot be empty."; return }

$ShareName = Read-Host -Prompt "File Share Name"
if ([string]::IsNullOrWhiteSpace($ShareName)) { Write-Error "File Share Name cannot be empty."; return }
#endregion

#region ── Authenticate & build storage context ───────────────────────────────
Write-Host "`n--- Authentication ---" -ForegroundColor Cyan

$AuthChoice = Read-Host -Prompt "Authenticate with (1) Storage Account Key  or  (2) Azure AD / interactive login?  [1/2]"

switch ($AuthChoice) {
    '2' {
        Write-Host "Launching Azure interactive login..." -ForegroundColor Yellow
        Connect-AzAccount -ErrorAction Stop | Out-Null
        Write-Host "Logged in. Building storage context from Azure AD identity..." -ForegroundColor Green

        # -EnableFileBackupRequestIntent adds the required x-ms-file-request-intent header
        # to all Azure Files calls made with this context (mandatory for token-based auth).
        $StorageContext = New-AzStorageContext -StorageAccountName $StorageAccountName -UseConnectedAccount -EnableFileBackupRequestIntent
    }
    default {
        $StorageKey = Read-Host -Prompt "Storage Account Key" -AsSecureString
        $BSTR       = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($StorageKey)
        $PlainKey   = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)

        $StorageContext = New-AzStorageContext -StorageAccountName $StorageAccountName -StorageAccountKey $PlainKey
    }
}

Write-Host "Storage context created for '$StorageAccountName'." -ForegroundColor Green
#endregion

#region ── Choose operation ───────────────────────────────────────────────────
Write-Host "`n--- Choose an operation ---" -ForegroundColor Cyan
Write-Host "  1) Report on profile sizes  (read-only)"
Write-Host "  2) Delete old profiles      (destructive)"
Write-Host ""

$Operation = Read-Host -Prompt "Select operation [1/2]"
if ($Operation -notin '1', '2') {
    Write-Error "Invalid selection. Please run the script again and choose 1 or 2."
    return
}
#endregion

#region ── Shared: scan directories ───────────────────────────────────────────
Write-Host "`nScanning share '$ShareName'..." -ForegroundColor Cyan

$Dirs = Get-AzStorageFile -ShareName $ShareName -Context $StorageContext |
        Where-Object { $_.GetType().Name -eq 'AzureStorageFileDirectory' }

Write-Host "Found $($Dirs.Count) profile directories.`n" -ForegroundColor Green
#endregion

# ═══════════════════════════════════════════════════════════════════════════════
# OPERATION 1 — Report on profile sizes
# ═══════════════════════════════════════════════════════════════════════════════
if ($Operation -eq '1') {

    $TopNInput = Read-Host -Prompt "How many of the largest profiles to display? [default: 20]"
    if ([string]::IsNullOrWhiteSpace($TopNInput)) { $TopNInput = '20' }
    if (-not ($TopNInput -as [int]) -or [int]$TopNInput -le 0) {
        Write-Error "Please provide a positive whole number."; return
    }
    [int]$TopN = $TopNInput

    #region ── Collect file data ──────────────────────────────────────────────
    $ProfileData = [System.Collections.Generic.List[PSCustomObject]]::new()

    $dirIndex = 0
    foreach ($dir in $Dirs) {
        $dirIndex++
        Write-Progress -Activity "Scanning profiles" -Status "$dirIndex / $($Dirs.Count) — $($dir.Name)" `
                       -PercentComplete (($dirIndex / $Dirs.Count) * 100)

        $Files = Get-AzStorageFile -ShareName $ShareName -Path $dir.Name -Context $StorageContext |
                 Get-AzStorageFile

        foreach ($file in $Files) {
            if ($file.Name -notmatch '\.vhdx?$') { continue }

            $FileInfo  = Get-AzStorageFile -ShareName $ShareName -Path "$($dir.Name)/$($file.Name)" -Context $StorageContext
            $SizeBytes = $FileInfo.FileProperties.ContentLength
            $SizeGB    = [math]::Round($SizeBytes / 1GB, 2)

            $ProfileData.Add([PSCustomObject]@{
                Directory    = $dir.Name
                FileName     = $file.Name
                SizeGB       = $SizeGB
                SizeBytes    = $SizeBytes
                LastModified = $FileInfo.LastModified.DateTime
                DaysIdle     = ((Get-Date) - $FileInfo.LastModified.DateTime).Days
            })
        }
    }
    Write-Progress -Activity "Scanning profiles" -Completed
    #endregion

    #region ── Display results ────────────────────────────────────────────────
    if ($ProfileData.Count -eq 0) {
        Write-Host "`nNo VHD(X) profile files found in share '$ShareName'." -ForegroundColor Yellow
        return
    }

    $Sorted = $ProfileData | Sort-Object -Property SizeBytes -Descending

    Write-Host "`n--- Top $TopN Largest Profiles ---" -ForegroundColor Cyan
    $script:rank = 0
    $Sorted |
        Select-Object -First $TopN |
        Format-Table -AutoSize @(
            @{ Label = '#';             Expression = { $script:rank++; $script:rank }; Width = 4 }
            @{ Label = 'Directory';     Expression = { $_.Directory } }
            @{ Label = 'File';          Expression = { $_.FileName } }
            @{ Label = 'Size (GB)';     Expression = { $_.SizeGB }; Align = 'Right' }
            @{ Label = 'Last Modified'; Expression = { $_.LastModified.ToString('yyyy-MM-dd') } }
            @{ Label = 'Days Idle';     Expression = { $_.DaysIdle }; Align = 'Right' }
        )
    $script:rank = 0

    $TotalSizeGB = [math]::Round(($ProfileData | Measure-Object -Property SizeBytes -Sum).Sum / 1GB, 2)
    $AvgSizeGB   = [math]::Round(($ProfileData | Measure-Object -Property SizeBytes -Average).Average / 1GB, 2)
    $LargestGB   = $Sorted[0].SizeGB
    $SmallestGB  = $Sorted[-1].SizeGB
    $UniqueDirs  = ($ProfileData | Select-Object -Property Directory -Unique).Count

    Write-Host "--- Share Summary ---" -ForegroundColor Cyan
    Write-Host "  Profile directories : $UniqueDirs"
    Write-Host "  Total VHD(X) files  : $($ProfileData.Count)"
    Write-Host "  Total size          : $TotalSizeGB GB"
    Write-Host "  Average size        : $AvgSizeGB GB"
    Write-Host "  Largest profile     : $LargestGB GB  ($($Sorted[0].Directory)/$($Sorted[0].FileName))"
    Write-Host "  Smallest profile    : $SmallestGB GB  ($($Sorted[-1].Directory)/$($Sorted[-1].FileName))"

    # Optional CSV export
    Write-Host ""
    $ExportChoice = Read-Host -Prompt "Export full results to CSV? (Y/N) [default: N]"
    if ($ExportChoice -match '^[Yy]') {
        $DefaultPath = ".\FSLogixProfileSizes_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
        $CsvPath = Read-Host -Prompt "Export path [default: $DefaultPath]"
        if ([string]::IsNullOrWhiteSpace($CsvPath)) { $CsvPath = $DefaultPath }

        $Sorted | Select-Object Directory, FileName, SizeGB, LastModified, DaysIdle |
            Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8

        Write-Host "Exported $($ProfileData.Count) records to '$CsvPath'." -ForegroundColor Green
    }
    #endregion
}

# ═══════════════════════════════════════════════════════════════════════════════
# OPERATION 2 — Delete old profiles
# ═══════════════════════════════════════════════════════════════════════════════
if ($Operation -eq '2') {

    $DaysOldInput = Read-Host -Prompt "Delete profiles older than how many days? (e.g. 90)"
    if (-not ($DaysOldInput -as [int]) -or [int]$DaysOldInput -le 0) {
        Write-Error "Please provide a positive whole number of days."; return
    }
    [int]$DaysOld = $DaysOldInput

    $RunWhatIf = Read-Host -Prompt "Run in WhatIf / report-only mode? (Y/N) [default: Y]"
    if ([string]::IsNullOrWhiteSpace($RunWhatIf)) { $RunWhatIf = 'Y' }
    [bool]$IsWhatIf = $RunWhatIf -match '^[Yy]'

    #region ── Confirm ────────────────────────────────────────────────────────
    Write-Host "`n--- Run Summary ---" -ForegroundColor Cyan
    Write-Host "  Storage Account : $StorageAccountName"
    Write-Host "  File Share      : $ShareName"
    Write-Host "  Age threshold   : $DaysOld days"
    Write-Host "  Mode            : $(if ($IsWhatIf) { 'WhatIf (report only)' } else { 'LIVE — files WILL be deleted' })"
    Write-Host ""

    $Confirm = Read-Host -Prompt "Proceed? (Y/N)"
    if ($Confirm -notmatch '^[Yy]') {
        Write-Host "Aborted by user." -ForegroundColor Yellow
        return
    }
    #endregion

    #region ── Process files ──────────────────────────────────────────────────
    $DeletedFiles = 0
    $DeletedDirs  = 0

    foreach ($dir in $Dirs) {
        $Files = Get-AzStorageFile -ShareName $ShareName -Path $dir.Name -Context $StorageContext |
                 Get-AzStorageFile

        foreach ($file in $Files) {
            if ($file.Name -notmatch '\.vhdx?$') {
                Write-Verbose "$($file.Name) is not a VHD(X) file, skipping."
                continue
            }

            $FileInfo      = Get-AzStorageFile -ShareName $ShareName -Path "$($dir.Name)/$($file.Name)" -Context $StorageContext
            $LastModified  = $FileInfo.LastModified.DateTime
            $DaysSinceModified = ((Get-Date) - $LastModified).Days

            if ($DaysSinceModified -gt $DaysOld) {
                if ($IsWhatIf) {
                    Write-Output "[WhatIf] $($dir.Name)/$($file.Name) — $DaysSinceModified days old — WOULD delete"
                }
                else {
                    Write-Output "Deleting $($dir.Name)/$($file.Name) — $DaysSinceModified days old"
                    $FileInfo | Remove-AzStorageFile
                }
                $DeletedFiles++
            }
            else {
                Write-Verbose "$($dir.Name)/$($file.Name) — $DaysSinceModified days old — within threshold, skipping."
            }
        }

        # Clean up empty directories
        $Remaining = Get-AzStorageFile -ShareName $ShareName -Path $dir.Name -Context $StorageContext |
                     Get-AzStorageFile

        if ($Remaining.Count -eq 0) {
            if ($IsWhatIf) {
                Write-Output "[WhatIf] Directory '$($dir.Name)' is empty — WOULD delete"
            }
            else {
                Write-Output "Removing empty directory '$($dir.Name)'"
                Remove-AzStorageDirectory -Context $StorageContext -ShareName $ShareName -Path $dir.Name
            }
            $DeletedDirs++
        }
    }
    #endregion

    #region ── Deletion summary ───────────────────────────────────────────────
    Write-Host "`n--- Complete ---" -ForegroundColor Cyan
    $Verb = if ($IsWhatIf) { 'Would delete' } else { 'Deleted' }
    Write-Host "  $Verb $DeletedFiles file(s) and $DeletedDirs empty directory(ies)." -ForegroundColor Green
    #endregion
}

Write-Host "`nDone." -ForegroundColor Green
