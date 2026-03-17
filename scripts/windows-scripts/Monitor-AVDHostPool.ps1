<#
.SYNOPSIS
    Monitors Azure Virtual Desktop Host Pool status - Based on kkuderko/Azure-AVD-Host-Pool-Status

.DESCRIPTION
    This script connects to Azure using a service principal and retrieves AVD host pool status.
    Based on the original script from: https://github.com/kkuderko/Azure-AVD-Host-Pool-Status

.PARAMETER AppID
    The Application (Client) ID of the Azure service principal.

.PARAMETER AppSecret
    The client secret (password) for the service principal.

.PARAMETER TenantID
    The Azure AD Tenant ID where the service principal is registered.

.PARAMETER Subscription
    The Azure Subscription ID containing the AVD resources.

.PARAMETER HostPool
    The name of the Azure Virtual Desktop host pool to monitor.

.PARAMETER ResourceGroup
    The resource group name containing the host pool.

.EXAMPLE
    .\Monitor-AVDHostPool.ps1 -AppID "12345678-1234-1234-1234-123456789012" -AppSecret "YourSecret123" -TenantID "87654321-4321-4321-4321-210987654321" -Subscription "11111111-2222-3333-4444-555555555555" -HostPool "AVD-Production" -ResourceGroup "AzureVirtualDesktop-RG"
#>

param ($AppID,$AppSecret,$TenantID,$Subscription,$HostPool,$ResourceGroup)

# Suppress ALL output streams
$ErrorActionPreference = 'SilentlyContinue'
$DebugPreference = 'SilentlyContinue'
$VerbosePreference = 'SilentlyContinue'
$WarningPreference = 'SilentlyContinue'
$InformationPreference = 'SilentlyContinue'

$AvailableHosts = 0
$DrainModeHosts = 0

try {
    # Azure connect - suppress all output
    Disable-AzContextAutosave *>$null
    $AppSecret = ConvertTo-SecureString -String $AppSecret -AsPlainText -Force
    $pscredential = New-Object -TypeName System.Management.Automation.PSCredential($AppID,$AppSecret)
    Connect-AzAccount -ServicePrincipal -Credential $pscredential -Tenant $TenantID -ErrorAction Stop *>$null
    $Context = Get-AzSubscription -SubscriptionId $Subscription -ErrorAction Stop
    Set-AzContext $Context -ErrorAction Stop *>$null

    # Get host pool status - suppress all output
    $AVDHostList = Get-AzWvdSessionHost -ResourceGroupName $ResourceGroup -HostPoolName $HostPool -ErrorAction Stop *>$null
    $TotalAVDHosts = ($AVDHostList).count
    $TotalAVDSessions = ($AVDHostList | Select-Object Session | Measure-Object -Property Session -Sum).Sum
    $hostPoolObj = Get-AzWvdHostPool -ResourceGroupName $ResourceGroup -Name $HostPool -ErrorAction Stop *>$null
    $HostPoolSessionLimit = $hostPoolObj.MaxSessionLimit

    foreach ($AVDHost in $AVDHostList){
        if ($AVDHost.Status -like "Available" -And $AVDHost.AllowNewSession -like "True") {
            $AvailableHosts ++
        }
        if ($AVDHost.Status -like "Available" -And $AVDHost.AllowNewSession -like "False") {
            $DrainModeHosts ++
        }
    }

    $CurrentSessionLimit = $HostPoolSessionLimit * $AvailableHosts
    if ($CurrentSessionLimit -gt 0) {
        $SessionCapacityP = [math]::ceiling(($TotalAVDSessions*100)/($CurrentSessionLimit))
    } else {
        $SessionCapacityP = 0
    }

    $Users = Get-AzWvdUserSession -ResourceGroupName $ResourceGroup -HostPoolName $HostPool -ErrorAction SilentlyContinue *>$null
    if (-not $Users) {
        $Users = @()
    }

    $ActiveUsers = ($Users | Select-Object SessionState | select-string -pattern "Active").count
    $DisconnectedUsers = ($Users | Select-Object SessionState | select-string -pattern "Disconnected").count

    # Display results ONLY
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "AVD Host Pool: $HostPool" -ForegroundColor Blue
    Write-Host ""
    
    if ($AVDHostList.Count -gt 0) {
        Write-Host ($AVDHostList | Select-Object Name,Session,AllowNewSession,Status | Format-Table -AutoSize | Out-String) -NoNewLine
    }
    
    Write-Host "Sessions: $TotalAVDSessions / $CurrentSessionLimit ($SessionCapacityP%)" -ForegroundColor Yellow
    Write-Host "Active Users: $ActiveUsers" -ForegroundColor Yellow
    Write-Host "Disconnected Users: $DisconnectedUsers" -ForegroundColor Yellow
    Write-Host "Available Hosts: $AvailableHosts / $TotalAVDHosts" -ForegroundColor $(if ($AvailableHosts -eq 0) { "Red" } else { "Green" })
    Write-Host "Hosts in drain mode: $DrainModeHosts" -ForegroundColor $(if ($DrainModeHosts -eq 0) { "Green" } else { "Yellow" })
    Write-Host "========================================" -ForegroundColor Cyan

} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    Disconnect-AzAccount -ErrorAction SilentlyContinue *>$null
}
