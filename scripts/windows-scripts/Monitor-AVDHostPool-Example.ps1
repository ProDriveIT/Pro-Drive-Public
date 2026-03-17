<#
.SYNOPSIS
    Example usage script for Monitor-AVDHostPool.ps1

.DESCRIPTION
    This script demonstrates how to use the Monitor-AVDHostPool.ps1 script with different configurations.
    Copy and modify the examples below for your specific client environments.

.NOTES
    Before running, ensure you have:
    1. Created a service principal (see AVD-Monitoring-Setup-Guide.md)
    2. Have all required values: AppID, AppSecret, TenantID, SubscriptionID, HostPoolName, ResourceGroupName
    3. Installed required PowerShell modules: Az.Accounts, Az.DesktopVirtualization
#>

# Example 1: Basic usage with all parameters
# Replace the placeholder values with your actual service principal and AVD details
Write-Host "Example 1: Basic Monitoring" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

$params = @{
    AppID            = "12345678-1234-1234-1234-123456789012"  # Your Application (Client) ID
    AppSecret        = "YourSecretValue123"                    # Your Client Secret
    TenantID         = "87654321-4321-4321-4321-210987654321"  # Your Directory (Tenant) ID
    SubscriptionID   = "11111111-2222-3333-4444-555555555555"  # Your Subscription ID
    HostPoolName     = "AVD-Production"                        # Your Host Pool Name
    ResourceGroupName = "AzureVirtualDesktop-RG"              # Your Resource Group Name
}

# Uncomment the line below to run:
# .\Monitor-AVDHostPool.ps1 @params

Write-Host "`n"

# Example 2: Using variables for easier management
# This approach makes it easier to switch between different clients
Write-Host "Example 2: Using Variables" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

# Client 1 - Production Environment
$Client1_AppID = "12345678-1234-1234-1234-123456789012"
$Client1_AppSecret = "YourSecretValue123"
$Client1_TenantID = "87654321-4321-4321-4321-210987654321"
$Client1_SubscriptionID = "11111111-2222-3333-4444-555555555555"
$Client1_HostPoolName = "AVD-Production"
$Client1_ResourceGroup = "AzureVirtualDesktop-RG"

# Uncomment to monitor Client 1:
# .\Monitor-AVDHostPool.ps1 `
#     -AppID $Client1_AppID `
#     -AppSecret $Client1_AppSecret `
#     -TenantID $Client1_TenantID `
#     -SubscriptionID $Client1_SubscriptionID `
#     -HostPoolName $Client1_HostPoolName `
#     -ResourceGroupName $Client1_ResourceGroup

Write-Host "`n"

# Example 3: Reading credentials from secure storage (Recommended for Production)
# This example shows how to use Windows Credential Manager to store secrets securely
Write-Host "Example 3: Using Windows Credential Manager" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

<#
# First, store the secret using Credential Manager (run once):
# $cred = Get-Credential -UserName "AVD-Monitoring-AppID" -Message "Enter App Secret"
# $cred | Export-Clixml -Path "$env:USERPROFILE\avd-monitoring-cred.xml"

# Then in your script, retrieve it:
$storedCred = Import-Clixml -Path "$env:USERPROFILE\avd-monitoring-cred.xml"
$AppSecret = $storedCred.GetNetworkCredential().Password
$AppID = $storedCred.UserName

# Use the retrieved values:
# .\Monitor-AVDHostPool.ps1 `
#     -AppID $AppID `
#     -AppSecret $AppSecret `
#     -TenantID "87654321-4321-4321-4321-210987654321" `
#     -SubscriptionID "11111111-2222-3333-4444-555555555555" `
#     -HostPoolName "AVD-Production" `
#     -ResourceGroupName "AzureVirtualDesktop-RG"
#>

Write-Host "`n"

# Example 4: Monitoring multiple host pools in the same subscription
# Useful when a client has multiple host pools (e.g., Production and UAT)
Write-Host "Example 4: Monitoring Multiple Host Pools" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

<#
$commonParams = @{
    AppID            = "12345678-1234-1234-1234-123456789012"
    AppSecret        = "YourSecretValue123"
    TenantID         = "87654321-4321-4321-4321-210987654321"
    SubscriptionID   = "11111111-2222-3333-4444-555555555555"
}

$hostPools = @(
    @{ Name = "AVD-Production"; ResourceGroup = "AzureVirtualDesktop-RG" },
    @{ Name = "AVD-UAT"; ResourceGroup = "AzureVirtualDesktop-RG" },
    @{ Name = "AVD-Development"; ResourceGroup = "AzureVirtualDesktop-RG" }
)

foreach ($pool in $hostPools) {
    Write-Host "`nMonitoring Host Pool: $($pool.Name)" -ForegroundColor Yellow
    .\Monitor-AVDHostPool.ps1 `
        -AppID $commonParams.AppID `
        -AppSecret $commonParams.AppSecret `
        -TenantID $commonParams.TenantID `
        -SubscriptionID $commonParams.SubscriptionID `
        -HostPoolName $pool.Name `
        -ResourceGroupName $pool.ResourceGroup
    
    Start-Sleep -Seconds 2  # Small delay between checks
}
#>

Write-Host "`n"

# Example 5: Capturing output for logging or reporting
Write-Host "Example 5: Capturing Output" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

<#
$logFile = "AVD-Monitor-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"

# Run the script and capture output
$output = .\Monitor-AVDHostPool.ps1 `
    -AppID "12345678-1234-1234-1234-123456789012" `
    -AppSecret "YourSecretValue123" `
    -TenantID "87654321-4321-4321-4321-210987654321" `
    -SubscriptionID "11111111-2222-3333-4444-555555555555" `
    -HostPoolName "AVD-Production" `
    -ResourceGroupName "AzureVirtualDesktop-RG" 2>&1

# Save to log file
$output | Out-File -FilePath $logFile

# Check exit code
if ($LASTEXITCODE -eq 0) {
    Write-Host "Status: Healthy" -ForegroundColor Green
} elseif ($LASTEXITCODE -eq 1) {
    Write-Host "Status: Warning" -ForegroundColor Yellow
} else {
    Write-Host "Status: Critical" -ForegroundColor Red
}
#>

Write-Host "`n"

# Example 6: Scheduled Task Setup (for automation)
Write-Host "Example 6: Creating Scheduled Task" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

<#
# Create a scheduled task to run the monitoring script daily
$action = New-ScheduledTaskAction -Execute "PowerShell.exe" `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\Monitor-AVDHostPool.ps1`" -AppID '12345678-1234-1234-1234-123456789012' -AppSecret 'YourSecretValue123' -TenantID '87654321-4321-4321-4321-210987654321' -SubscriptionID '11111111-2222-3333-4444-555555555555' -HostPoolName 'AVD-Production' -ResourceGroupName 'AzureVirtualDesktop-RG'"

$trigger = New-ScheduledTaskTrigger -Daily -At "09:00"

$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive

Register-ScheduledTask -TaskName "AVD Host Pool Monitor" `
    -Action $action `
    -Trigger $trigger `
    -Principal $principal `
    -Description "Monitors AVD Host Pool status daily"
#>

Write-Host "`n"

# Example 7: Error handling and retry logic
Write-Host "Example 7: Error Handling with Retry" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

<#
$maxRetries = 3
$retryCount = 0
$success = $false

while ($retryCount -lt $maxRetries -and -not $success) {
    try {
        .\Monitor-AVDHostPool.ps1 `
            -AppID "12345678-1234-1234-1234-123456789012" `
            -AppSecret "YourSecretValue123" `
            -TenantID "87654321-4321-4321-4321-210987654321" `
            -SubscriptionID "11111111-2222-3333-4444-555555555555" `
            -HostPoolName "AVD-Production" `
            -ResourceGroupName "AzureVirtualDesktop-RG"
        
        if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 1 -or $LASTEXITCODE -eq 2) {
            $success = $true
        } else {
            throw "Script exited with unexpected code: $LASTEXITCODE"
        }
    } catch {
        $retryCount++
        Write-Warning "Attempt $retryCount failed. Retrying in 30 seconds..."
        if ($retryCount -lt $maxRetries) {
            Start-Sleep -Seconds 30
        } else {
            Write-Error "Failed after $maxRetries attempts: $_"
        }
    }
}
#>

Write-Host "`n"
Write-Host "========================================" -ForegroundColor Green
Write-Host "Examples Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "`nTo use these examples:"
Write-Host "1. Uncomment the example you want to use (remove <# and #> markers)"
Write-Host "2. Replace placeholder values with your actual credentials"
Write-Host "3. Run the script"
Write-Host "`nFor setup instructions, see: AVD-Monitoring-Setup-Guide.md" -ForegroundColor Yellow

