# Datto RMM FSLogix Status Script Deployment Guide

This guide explains how to deploy the FSLogix Status script via Datto RMM, including PowerShell 7 installation and desktop shortcut creation.

---

## Overview

The deployment script (`deploy-fslogix-status-datto-rmm.ps1`) performs three main tasks:

1. **Installs PowerShell 7.2+** if not already present
2. **Downloads FSLogix Status script** from GitHub to `C:\PD-Scripts`
3. **Creates desktop shortcut** for all users to run the script

---

## Prerequisites

- Datto RMM access with administrative privileges
- Target machines must have internet connectivity
- Script will run as SYSTEM (administrator privileges)

---

## Deployment Steps

### Step 1: Create Component in Datto RMM

1. Log in to Datto RMM
2. Navigate to **Automation** → **Components**
3. Click **New Component**
4. Configure the component:
   - **Name:** `Deploy FSLogix Status Script`
   - **Script Type:** `PowerShell`
   - **Execution Context:** `System` (Run as SYSTEM)
   - **Timeout:** `600` seconds (10 minutes) - allows time for PowerShell 7 installation

### Step 2: Add Script Content

1. Open the component editor
2. Copy the contents of `deploy-fslogix-status-datto-rmm.ps1`
3. Paste into the script editor
4. Save the component

**Script URL (for reference):**
```
https://raw.githubusercontent.com/ProDriveIT/NMW/main/scripted-actions/windows-scripts/deploy-fslogix-status-datto-rmm.ps1
```

### Step 3: Create Job

1. Navigate to **Jobs** → **Create Job**
2. Configure the job:
   - **Name:** `Deploy FSLogix Status Script`
   - **Description:** `Deploys FSLogix Status script with PowerShell 7 and desktop shortcut`
   - **Components:** Add `Deploy FSLogix Status Script` component
   - **Target Devices:** Select AVD session hosts or device groups
   - **Execution Policy:** `Bypass` (recommended for PowerShell scripts)

### Step 4: Run Job

1. Click **Run Now** or schedule for later
2. Monitor job execution in the **Jobs** section
3. Check job output for success/failure

---

## What the Script Does

### Step 1: PowerShell 7 Installation

- Checks if PowerShell 7.2+ is installed
- If not found, downloads latest PowerShell 7 MSI from GitHub
- Installs silently using `msiexec.exe /quiet /norestart`
- Verifies installation after completion

**Installation paths checked:**
- `C:\Program Files\PowerShell\7\pwsh.exe`
- `C:\Program Files (x86)\PowerShell\7\pwsh.exe`

### Step 2: Download FSLogix Status Script

- Creates `C:\PD-Scripts` directory if it doesn't exist
- Downloads `FSLogix-Status_v1.4.ps1` from GitHub
- Saves as `C:\PD-Scripts\FSLogix-Status.ps1`
- Verifies file was downloaded successfully

**Script source:**
```
https://raw.githubusercontent.com/ProDriveIT/NMW/main/scripted-actions/windows-scripts/FSLogix-Status_v1.4.ps1
```

### Step 3: Create Desktop Shortcut

- Creates shortcut on Public Desktop (visible to all users)
- Shortcut name: `FSLogix Status.lnk`
- Target: PowerShell 7 executable
- Arguments: `-NoProfile -File "C:\PD-Scripts\FSLogix-Status.ps1"`
- Working Directory: `C:\PD-Scripts`
- Icon: PowerShell icon

**Shortcut location:**
```
C:\Users\Public\Desktop\FSLogix Status.lnk
```

---

## Verification

After deployment, verify the following:

### 1. PowerShell 7 Installation

```powershell
# Check if PowerShell 7 is installed
pwsh -Command '$PSVersionTable.PSVersion.ToString()'

# Should show version 7.2 or higher
```

### 2. Script Location

```powershell
# Verify script exists
Test-Path "C:\PD-Scripts\FSLogix-Status.ps1"

# Check file size (should be > 0 KB)
Get-Item "C:\PD-Scripts\FSLogix-Status.ps1" | Select-Object Length
```

### 3. Desktop Shortcut

```powershell
# Verify shortcut exists
Test-Path "C:\Users\Public\Desktop\FSLogix Status.lnk"

# Check shortcut properties
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut("C:\Users\Public\Desktop\FSLogix Status.lnk")
$shortcut.TargetPath
$shortcut.Arguments
```

### 4. Manual Test

1. Log in as a user on the target machine
2. Look for "FSLogix Status" shortcut on desktop
3. Double-click the shortcut
4. FSLogix Status dashboard should open

---

## Troubleshooting

### PowerShell 7 Installation Fails

**Symptoms:**
- Script exits with error code
- PowerShell 7 not found after deployment

**Solutions:**
1. Check internet connectivity (GitHub access required)
2. Verify MSI installer downloaded successfully
3. Check Windows Event Log for installation errors
4. Manually install PowerShell 7 and re-run deployment

**Manual PowerShell 7 Installation:**
```powershell
# Download and install PowerShell 7 manually
Invoke-WebRequest -Uri "https://aka.ms/powershell-release" -OutFile "$env:TEMP\pwsh-installer.msi"
Start-Process msiexec.exe -ArgumentList "/i $env:TEMP\pwsh-installer.msi /quiet /norestart" -Wait
```

### Script Download Fails

**Symptoms:**
- "Failed to download script" error
- Empty file at `C:\PD-Scripts\FSLogix-Status.ps1`

**Solutions:**
1. Verify internet connectivity
2. Check GitHub repository URL is accessible
3. Verify repository file exists at correct path
4. Check firewall/proxy settings

**Manual Script Download:**
```powershell
# Manually download script
$scriptUrl = "https://raw.githubusercontent.com/ProDriveIT/NMW/refs/heads/main/scripted-actions/windows-scripts/FSLogix-Status_v1.4.ps1"
New-Item -Path "C:\PD-Scripts" -ItemType Directory -Force
Invoke-WebRequest -Uri $scriptUrl -OutFile "C:\PD-Scripts\FSLogix-Status.ps1" -UseBasicParsing
```

### Desktop Shortcut Not Created

**Symptoms:**
- Script completes but shortcut missing
- Users can't find shortcut on desktop

**Solutions:**
1. Verify script ran with administrator privileges
2. Check Public Desktop folder permissions
3. Manually create shortcut if needed

**Manual Shortcut Creation:**
```powershell
$publicDesktop = [Environment]::GetFolderPath("CommonDesktopDirectory")
$shortcutPath = Join-Path $publicDesktop "FSLogix Status.lnk"
$pwshPath = "C:\Program Files\PowerShell\7\pwsh.exe"
$scriptPath = "C:\PD-Scripts\FSLogix-Status.ps1"

$WScriptShell = New-Object -ComObject WScript.Shell
$Shortcut = $WScriptShell.CreateShortcut($shortcutPath)
$Shortcut.TargetPath = $pwshPath
$Shortcut.Arguments = "-NoProfile -File `"$scriptPath`""
$Shortcut.WorkingDirectory = "C:\PD-Scripts"
$Shortcut.WindowStyle = 1
$Shortcut.Description = "Run FSLogix Profile Status Dashboard"
$Shortcut.Save()
```

### Script Runs But Shows Errors

**Symptoms:**
- Shortcut opens but script fails
- Console errors appear

**Solutions:**
1. Verify PowerShell 7 is installed and in PATH
2. Check script file is not corrupted
3. Run script manually to see detailed errors:
   ```powershell
   pwsh -File "C:\PD-Scripts\FSLogix-Status.ps1"
   ```

---

## Script Files

### Main Deployment Script

- **File:** `deploy-fslogix-status-datto-rmm.ps1`
- **Purpose:** Complete deployment for Datto RMM
- **Includes:** PowerShell 7 installation, script download, shortcut creation

### FSLogix Status Script

- **File:** `FSLogix-Status_v1.4.ps1`
- **Location:** `C:\PD-Scripts\FSLogix-Status.ps1` (after deployment)
- **Purpose:** Main FSLogix status dashboard script

### Wrapper Script (Optional)

- **File:** `run-fslogix-status.ps1`
- **Purpose:** Advanced wrapper for manual execution
- **Note:** Not needed for standard deployment

### CIT Installation Script (Azure Image Builder)

- **File:** `install-fslogix-status-to-pd-scripts.ps1`
- **Purpose:** For Azure Image Builder (CIT) builds
- **Note:** Different from Datto RMM deployment

---

## Best Practices

1. **Test First:** Deploy to a test machine before production
2. **Monitor Jobs:** Check Datto RMM job output for errors
3. **Verify Installation:** Confirm PowerShell 7 and script are installed
4. **User Communication:** Inform users about the new desktop shortcut
5. **Documentation:** Keep this guide updated with any changes

---

## Exit Codes

The deployment script uses standard exit codes:

- **0:** Success - All steps completed successfully
- **1:** Failure - Error occurred during deployment

Datto RMM will report job status based on exit code.

---

## Additional Resources

- [FSLogix Profile Status Script](https://github.com/DrazenNikolic/FSLogix-Profile-Status) (Original repository)
- [PowerShell 7 Installation](https://aka.ms/powershell-release)
- [Datto RMM Documentation](https://help.datto.com/)

---

## Support

If you encounter issues:

1. Check Datto RMM job output for detailed error messages
2. Review troubleshooting section above
3. Verify prerequisites are met
4. Test manual installation steps

---

**Last Updated:** 2024
**Script Version:** v1.4
**Deployment Script Version:** 1.0

