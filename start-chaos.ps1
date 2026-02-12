# Start Chaos Experiment Script
# Triggers the Chaos Studio experiment to stop the App Service

param(
    [string]$ResourceGroup,
    [string]$ExperimentName
)

# Try to load from azd environment if not provided
if (-not $ResourceGroup -or -not $ExperimentName) {
    $envFile = Join-Path $PSScriptRoot ".azure\$env:AZURE_ENV_NAME\.env"
    if (-not $env:AZURE_ENV_NAME) {
        # Try to find the environment
        $azureDir = Join-Path $PSScriptRoot ".azure"
        if (Test-Path $azureDir) {
            $envDirs = Get-ChildItem -Path $azureDir -Directory | Where-Object { $_.Name -ne ".gitignore" }
            if ($envDirs.Count -eq 1) {
                $envFile = Join-Path $envDirs[0].FullName ".env"
            }
        }
    }
    
    if (Test-Path $envFile) {
        Get-Content $envFile | ForEach-Object {
            if ($_ -match '^([^=]+)="?([^"]*)"?$') {
                Set-Variable -Name $matches[1] -Value $matches[2] -Scope Script
            }
        }
        if (-not $ResourceGroup) { $ResourceGroup = $AZURE_RESOURCE_GROUP }
        if (-not $ExperimentName) { $ExperimentName = $AZURE_CHAOS_EXPERIMENT_NAME }
    }
}

# Fallback defaults
if (-not $ResourceGroup) { $ResourceGroup = "rg-srepoc" }
if (-not $ExperimentName) { $ExperimentName = "stop-app-experiment" }

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Starting Chaos Experiment" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Resource Group: $ResourceGroup"
Write-Host "Experiment: $ExperimentName"
Write-Host ""

$SubscriptionId = az account show --query id --output tsv
$StartUrl = "https://management.azure.com/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroup/providers/Microsoft.Chaos/experiments/$ExperimentName/start?api-version=2024-01-01"

az rest --method POST --url $StartUrl

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "Experiment started successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "What happens next:" -ForegroundColor Yellow
    Write-Host "  1. Chaos Studio stops the App Service (5 min duration)"
    Write-Host "  2. Azure Monitor detects 5xx errors and fires alert"
    Write-Host "  3. SRE Agent receives alert and executes remediation"
    Write-Host "  4. App Service is restarted automatically"
    Write-Host ""
    Write-Host "Monitor in Azure Portal:" -ForegroundColor Gray
    Write-Host "  - Chaos Studio > Experiments > $ExperimentName"
    Write-Host "  - SRE Agent > Activity log"
    Write-Host ""
} else {
    Write-Error "Failed to start experiment. Ensure the experiment exists and has proper permissions."
}
