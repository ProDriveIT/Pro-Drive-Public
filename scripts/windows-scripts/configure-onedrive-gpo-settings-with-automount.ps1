#description: Configures OneDrive with AutoMountTeamSites enabled (for immediate SharePoint mounting)
#tags: Nerdio, OneDrive, SharePoint, GPO, Registry, AutoMount

<#
.SYNOPSIS
    Configures OneDrive and SharePoint settings with AutoMountTeamSites ENABLED for immediate mounting.

.DESCRIPTION
    This script configures OneDrive settings including AutoMountTeamSites ENABLED to ensure
    SharePoint sites mount immediately for first-time users.
    
    WARNING: Enabling AutoMountTeamSites can cause FSLogix login hangs if:
    - Users have many SharePoint sites (10+)
    - Network connectivity is slow or unreliable
    - SharePoint sites are large
    
    RECOMMENDED: Use this script WITH the user logon script that sets Timerautomount as backup.

.PARAMETER EnableAutoMount
    Enable AutoMountTeamSites. Default: $true (enabled)

.EXAMPLE
    .\configure-onedrive-gpo-settings-with-automount.ps1
    
.EXAMPLE
    .\configure-onedrive-gpo-settings-with-automount.ps1 -EnableAutoMount $false
    
.NOTES
    Requires: Administrator privileges
    Settings are applied to HKLM (Computer Configuration)
    Tenant ID must be configured in the script
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [bool]$EnableAutoMount = $true
)

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run with administrative privileges."
    exit 1
}

# ============================================================================
# CONFIGURATION: Tenant ID
# ============================================================================
# MODIFY THIS VALUE FOR EACH CLIENT
# Get tenant ID from: Azure Portal > Azure Active Directory > Overview > Tenant ID
# ============================================================================
$tenantId = "2106f27c-fb2e-4787-b960-3dc6aac54826"  # Cheesman Tenant - CHANGE THIS FOR OTHER CLIENTS
# ============================================================================

# Base registry path for OneDrive policies
$oneDrivePolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\OneDrive"
$kfmPath = "$oneDrivePolicyPath\KFMSilentOptIn"

# Function to set registry value
function Set-RegistryValue {
    param(
        [string]$Path,
        [string]$Name,
        [object]$Value,
        [string]$Type = "DWord"
    )
    
    try {
        # Create path if it doesn't exist
        if (-not (Test-Path $Path)) {
            New-Item -Path $Path -Force | Out-Null
            Write-Host "Created registry path: $Path"
        }
        
        # Set the value
        Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force
        Write-Host "Set $Path\$Name = $Value ($Type)" -ForegroundColor Green
    }
    catch {
        Write-Error "Failed to set $Path\$Name : $_"
    }
}

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Configure OneDrive with AutoMount" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# 1. Auto-mount Team Sites
if ($EnableAutoMount) {
    Write-Host "1. Configuring Auto-mount Team Sites..." -ForegroundColor Yellow
    Set-RegistryValue -Path $oneDrivePolicyPath -Name "AutoMountTeamSites" -Value 1 -Type "DWord"
    Write-Host "   AutoMountTeamSites: ENABLED (sites will mount immediately)" -ForegroundColor Green
    Write-Host "   WARNING: This may cause login delays if users have many SharePoint sites" -ForegroundColor Yellow
} else {
    Write-Host "1. Auto-mount Team Sites: DISABLED" -ForegroundColor Yellow
    Set-RegistryValue -Path $oneDrivePolicyPath -Name "AutoMountTeamSites" -Value 0 -Type "DWord"
}

# 2. Dehydrate synced Team Sites (enabled)
Write-Host ""
Write-Host "2. Configuring Dehydrate synced Team Sites..." -ForegroundColor Yellow
Set-RegistryValue -Path $oneDrivePolicyPath -Name "DehydrateSyncedTeamSites" -Value 1 -Type "DWord"

# 3. KFM opt-in without wizard (enabled) with tenant ID
Write-Host ""
Write-Host "3. Configuring KFM opt-in without wizard..." -ForegroundColor Yellow
Set-RegistryValue -Path $kfmPath -Name "TenantId" -Value $tenantId -Type "String"
Set-RegistryValue -Path $kfmPath -Name "KFMOptInWithWizard" -Value 0 -Type "DWord"

# 4. Silent account configuration (enabled)
Write-Host ""
Write-Host "4. Configuring Silent account configuration..." -ForegroundColor Yellow
Set-RegistryValue -Path $oneDrivePolicyPath -Name "SilentAccountConfig" -Value 1 -Type "DWord"

# 5. Files On Demand enabled (enabled)
Write-Host ""
Write-Host "5. Configuring Files On Demand..." -ForegroundColor Yellow
Set-RegistryValue -Path $oneDrivePolicyPath -Name "FilesOnDemandEnabled" -Value 1 -Type "DWord"

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Configuration Complete" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Settings Summary:" -ForegroundColor Cyan
Write-Host "  - Auto-mount Team Sites: $(if ($EnableAutoMount) { 'ENABLED' } else { 'DISABLED' })" -ForegroundColor $(if ($EnableAutoMount) { 'Green' } else { 'Yellow' })
Write-Host "  - Dehydrate synced Team Sites: Enabled"
Write-Host "  - KFM opt-in without wizard: Enabled (Tenant: $tenantId)"
Write-Host "  - Silent account configuration: Enabled"
Write-Host "  - Files On Demand: Enabled"
Write-Host ""

if ($EnableAutoMount) {
    Write-Host "IMPORTANT:" -ForegroundColor Yellow
    Write-Host "  - SharePoint sites will mount immediately during login" -ForegroundColor Gray
    Write-Host "  - First-time users will get drives right away" -ForegroundColor Gray
    Write-Host "  - Monitor for FSLogix login hangs - if issues occur, disable AutoMountTeamSites" -ForegroundColor Yellow
    Write-Host "  - Ensure user logon script sets Timerautomount as backup" -ForegroundColor Yellow
}

Write-Host ""

### End Script ###

