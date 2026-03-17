# Cheesman AVD Monitoring - Ready-to-Run Script
# Run this script to monitor Cheesman AVD environment

# Suppress DEBUG and VERBOSE output - must be set BEFORE Azure modules are loaded
$DebugPreference = 'SilentlyContinue'
$VerbosePreference = 'SilentlyContinue'
$WarningPreference = 'SilentlyContinue'
$InformationPreference = 'SilentlyContinue'

# Run the monitoring script (first run suppresses DEBUG, second shows output)
# Use $env:AZURE_APP_SECRET or pass -AppSecret from secure storage
.\Monitor-AVDHostPool.ps1 -AppID "1f100e63-f147-4683-aafe-fa7127fde4e2" -AppSecret $env:AZURE_APP_SECRET -TenantID "2106f27c-fb2e-4787-b960-3dc6aac54826" -Subscription "fb8c75fd-6b99-44d1-b127-06b4c3e4c816" -HostPool "hp-ca-avd-g2" -ResourceGroup "rg-ca-prod-uksouth-001" 6>&1 | Out-Null

# Run again to show clean output
.\Monitor-AVDHostPool.ps1 -AppID "1f100e63-f147-4683-aafe-fa7127fde4e2" -AppSecret $env:AZURE_APP_SECRET -TenantID "2106f27c-fb2e-4787-b960-3dc6aac54826" -Subscription "fb8c75fd-6b99-44d1-b127-06b4c3e4c816" -HostPool "hp-ca-avd-g2" -ResourceGroup "rg-ca-prod-uksouth-001"
