# Deploy subagent to Azure SRE Agent via API
# Usage: .\deploy-subagent.ps1 [-YamlFile <path>]

param(
    [string]$YamlFile = ".\subagents\app-service-restart.yaml"
)

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Deploy Subagent to Azure SRE Agent" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Get SRE Agent resource
Write-Host "Finding SRE Agent resource..." -ForegroundColor Yellow
$agentResourceId = az resource list --resource-type "Microsoft.App/agents" --query "[0].id" -o tsv
if (-not $agentResourceId) {
    Write-Host "Error: No SRE Agent found in subscription" -ForegroundColor Red
    Write-Host "Deploy with: azd up" -ForegroundColor Yellow
    exit 1
}

$agentName = ($agentResourceId -split "/")[-1]
Write-Host "  Agent: $agentName" -ForegroundColor Green

# Get agent endpoint
Write-Host "Getting agent endpoint..." -ForegroundColor Yellow
$agentEndpoint = az resource show --ids $agentResourceId --query "properties.agentEndpoint" -o tsv
if (-not $agentEndpoint) {
    Write-Host "Error: Could not get agent endpoint" -ForegroundColor Red
    exit 1
}
Write-Host "  Endpoint: $agentEndpoint" -ForegroundColor Green

# Ensure user has SRE Agent Administrator role
Write-Host "Checking role assignment..." -ForegroundColor Yellow
$userId = az ad signed-in-user show --query id -o tsv
$roleCheck = az role assignment list --scope $agentResourceId --assignee $userId --query "[?roleDefinitionName=='SRE Agent Administrator']" -o json | ConvertFrom-Json
if ($roleCheck.Count -eq 0) {
    Write-Host "  Assigning SRE Agent Administrator role..." -ForegroundColor Yellow
    az role assignment create --assignee $userId --role "SRE Agent Administrator" --scope $agentResourceId | Out-Null
    Write-Host "  Role assigned. Waiting for propagation..." -ForegroundColor Yellow
    Start-Sleep -Seconds 10
}
Write-Host "  Role: SRE Agent Administrator" -ForegroundColor Green

# Get access token
Write-Host "Getting access token..." -ForegroundColor Yellow
$token = az account get-access-token --resource "https://azuresre.ai" --query accessToken -o tsv
if (-not $token) {
    Write-Host "Error: Could not get access token" -ForegroundColor Red
    exit 1
}
Write-Host "  Token acquired" -ForegroundColor Green

# Read YAML file
if (-not (Test-Path $YamlFile)) {
    Write-Host "YAML file not found: $YamlFile" -ForegroundColor Red
    Write-Host ""
    Write-Host "Creating default subagent YAML..." -ForegroundColor Yellow
    
    # Create subagents directory
    $subagentsDir = Join-Path $PSScriptRoot "subagents"
    if (-not (Test-Path $subagentsDir)) {
        New-Item -ItemType Directory -Path $subagentsDir | Out-Null
    }
    
    # Create default YAML
    $defaultYaml = @"
api_version: azuresre.ai/v1
kind: AgentConfiguration
spec:
  name: AppServiceRestartHandler
  system_prompt: |
    Goal: Restart Azure App Service when it is stopped or returning errors.
    
    When an App Service alert fires for HTTP 4xx or 5xx errors:
    1. Get the app name and resource group from the alert context
    2. Check the current app state: az webapp show --name <name> --resource-group <rg> --query state
    3. If stopped, start it: az webapp start --name <name> --resource-group <rg>
    4. If running but unhealthy, restart: az webapp restart --name <name> --resource-group <rg>
    5. Verify the app is running and healthy
    6. Document all actions taken and results
    
    Always verify the fix by checking the app state after remediation.
  tools:
    - RunAzCliWriteCommands
    - RunAzCliReadCommands
    - GetResourceDetailedProperties
    - GetResourceHealthInfo
  handoff_description: Use this agent when Azure App Service is stopped or returning HTTP 4xx/5xx errors.
  agent_type: Autonomous
"@
    $defaultPath = Join-Path $subagentsDir "app-service-restart.yaml"
    $defaultYaml | Out-File -FilePath $defaultPath -Encoding UTF8
    Write-Host "  Created: $defaultPath" -ForegroundColor Green
    $YamlFile = $defaultPath
}

Write-Host "Reading YAML: $YamlFile" -ForegroundColor Yellow
$yaml = Get-Content -Path $YamlFile -Raw
Write-Host "  YAML loaded ($($yaml.Length) bytes)" -ForegroundColor Green

# Deploy subagent
Write-Host ""
Write-Host "Deploying subagent..." -ForegroundColor Yellow
$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/x-yaml"
    "Accept" = "application/json"
}

try {
    $response = Invoke-WebRequest -Uri "$agentEndpoint/api/v1/extendedAgent/apply" `
        -Headers $headers -Method PUT -Body $yaml -UseBasicParsing -TimeoutSec 60
    
    $result = $response.Content | ConvertFrom-Json
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "Deployment Successful!" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Status: $($result.status)" -ForegroundColor Green
    Write-Host "Agent: $($result.details.agent_name)" -ForegroundColor Green
    Write-Host "Tools: $($result.details.tools_count)" -ForegroundColor Green
    Write-Host ""
    Write-Host "View in portal: $agentEndpoint" -ForegroundColor Cyan
} catch {
    Write-Host ""
    Write-Host "Deployment Failed!" -ForegroundColor Red
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    if ($_.Exception.Response) {
        $reader = [System.IO.StreamReader]::new($_.Exception.Response.GetResponseStream())
        Write-Host "Response: $($reader.ReadToEnd())" -ForegroundColor Red
    }
    exit 1
}

# Verify deployment
Write-Host ""
Write-Host "Verifying deployment..." -ForegroundColor Yellow
Start-Sleep -Seconds 3
$verifyHeaders = @{
    "Authorization" = "Bearer $token"
    "Accept" = "application/json"
}
$agents = Invoke-RestMethod -Uri "$agentEndpoint/api/v1/extendedAgent/agents?page=1&limit=200" -Headers $verifyHeaders
Write-Host "  Total subagents: $($agents.total_count)" -ForegroundColor Green
foreach ($agent in $agents.data) {
    Write-Host "  - $($agent.name) ($($agent.agentType))" -ForegroundColor Green
}

Write-Host ""
Write-Host "Done!" -ForegroundColor Green
