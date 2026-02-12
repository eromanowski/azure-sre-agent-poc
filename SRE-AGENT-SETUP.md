# Azure SRE Agent Configuration Guide

This guide walks through configuring Azure SRE Agent to automatically remediate issues detected by Azure Monitor when Chaos Studio injects faults.

## Prerequisites

- Completed deployment with `azd up` (SRE Agent is provisioned automatically)
- Or: Azure subscription with SRE Agent preview access for manual setup
- `SRE Agent Administrator` RBAC role for API access

## Configuration Options

| Method | Use Case |
|--------|----------|
| **API (Recommended)** | Fully automated, CI/CD integration, infrastructure as code |
| **Portal UI** | Visual configuration, manual setup, exploration |

---

## Option A: Programmatic Configuration (API)

### Step A1: Assign Required Role

The SRE Agent data plane API requires the `SRE Agent Administrator` role:

```powershell
# Get your user ID and assign the role
$userId = az ad signed-in-user show --query id -o tsv
$agentResourceId = az resource list --resource-type "Microsoft.App/agents" --query "[0].id" -o tsv
az role assignment create --assignee $userId --role "SRE Agent Administrator" --scope $agentResourceId
```

### Step A2: Deploy Subagent via API

Use the YAML-based API to create subagents programmatically:

```powershell
# Get the agent endpoint
$agentEndpoint = az resource show --ids $agentResourceId --query "properties.agentEndpoint" -o tsv

# Get access token
$token = az account get-access-token --resource "https://azuresre.ai" --query accessToken -o tsv
$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/x-yaml"
}

# Define subagent as YAML
$yaml = @"
api_version: azuresre.ai/v1
kind: AgentConfiguration
spec:
  name: AppServiceRestartHandler
  system_prompt: |
    Goal: Restart Azure App Service when it is stopped or returning errors.
    
    When an App Service alert fires for HTTP 4xx or 5xx errors:
    1. Check the current app state: az webapp show --name <name> --resource-group <rg> --query state
    2. If stopped, start it: az webapp start --name <name> --resource-group <rg>
    3. If running but unhealthy, restart: az webapp restart --name <name> --resource-group <rg>
    4. Verify health endpoint returns 200
    5. Document all actions taken
  tools:
    - RunAzCliWriteCommands
    - RunAzCliReadCommands
    - GetResourceDetailedProperties
    - GetResourceHealthInfo
  handoff_description: Use this agent when Azure App Service is stopped or returning HTTP errors.
  agent_type: Autonomous
"@

# Deploy the subagent
Invoke-WebRequest -Uri "$agentEndpoint/api/v1/extendedAgent/apply" `
    -Headers $headers -Method PUT -Body $yaml
```

### Step A3: Verify Deployment

```powershell
# List deployed subagents
$headers = @{ "Authorization" = "Bearer $token"; "Accept" = "application/json" }
Invoke-RestMethod -Uri "$agentEndpoint/api/v1/extendedAgent/agents" -Headers $headers
```

### API Reference

| Endpoint | Method | Content-Type | Description |
|----------|--------|--------------|-------------|
| `/api/v1/extendedAgent/apply` | PUT | `application/x-yaml` | Create/update subagent |
| `/api/v1/extendedAgent/agents` | GET | - | List all subagents |
| `/api/v1/extendedAgent/tools` | GET | - | List custom tools |
| `/api/v1/extendedAgent/systemtools` | GET | - | List system tools |
| `/api/v1/incidentPlayground/filters` | GET | - | List incident filters |
| `/api/v1/incidentPlayground/handlers` | GET | - | List incident handlers |
| `/api/v1/threads` | GET | - | List chat threads |

### YAML Schema Reference

```yaml
api_version: azuresre.ai/v1
kind: AgentConfiguration
spec:
  name: <unique-agent-name>
  system_prompt: |
    <detailed instructions for the agent>
  tools:
    - RunAzCliWriteCommands    # Execute write operations
    - RunAzCliReadCommands     # Execute read-only operations
    - GetResourceDetailedProperties
    - GetResourceHealthInfo
    - SendOutlookEmail         # For notifications
    - QueryLogAnalyticsByResourceId
  handoff_description: <when to use this agent>
  agent_type: Autonomous       # or Review
```

---

## Option B: Portal Configuration (UI)

### Step B1: Access Your SRE Agent

If you deployed with `azd up`, the SRE Agent was created automatically. Access it via:

1. Navigate to [Azure Portal](https://portal.azure.com)
2. Go to your resource group (`rg-{environment-name}`)
3. Click on the SRE Agent resource

Or use the portal URL from the deployment output:
```powershell
azd env get-values | Select-String "AZURE_SRE_AGENT_URL"
```

> **Note:** If you deployed without SRE Agent (`AZURE_DEPLOY_SRE_AGENT=false`), follow the [manual setup instructions](#manual-sre-agent-creation) below.

### Step B2: Configure Incident Response Plan

1. Go to **Incident response plans** in the left menu
2. Click **+ Create incident response plan**
3. Configure the plan:

   **Name:** `app-service-recovery`
   
   **Trigger Configuration:**
   - Source: Azure Monitor Alerts
   - Alert Rule: `app-unhealthy-alert`
   
   **Custom Instructions:**
   ```
   When an alert is triggered for the App Service:
   
   1. First, check the current status of the app:
      az webapp show --name {app-name} --resource-group {resource-group} --query state
   
   2. If the app is stopped, restart it:
      az webapp start --name {app-name} --resource-group {resource-group}
   
   3. Verify the app is running:
      az webapp show --name {app-name} --resource-group {resource-group} --query state
   
   4. Check the health endpoint:
      curl https://{app-name}.azurewebsites.net/health
   
   5. If the app is running but unhealthy, try a full restart:
      az webapp restart --name {app-name} --resource-group {resource-group}
   
   Always document the actions taken and the results.
   ```

4. Click **Save**

### Step B3: Create a Subagent (Optional - For Advanced Remediation)

For more sophisticated remediation, create a custom subagent:

1. Go to **Agent builder** in the left menu
2. Click **+ Create subagent**
3. Configure:

   **Name:** `app-service-healer`
   
   **Description:** `Handles App Service availability issues`
   
   **Tools to include:**
   - Azure CLI execution
   - Azure REST API calls
   
   **Instructions:**
   ```
   You are an App Service recovery specialist. When called:
   
   1. Diagnose the issue by checking:
      - App Service state (running/stopped)
      - Recent deployment status
      - Application logs for errors
   
   2. Take appropriate action:
      - If stopped: Start the app
      - If running but unhealthy: Restart the app
      - If persistent issues: Scale up temporarily
   
   3. Verify recovery:
      - Confirm app state is "Running"
      - Test health endpoint returns 200
      - Monitor for 2 minutes to ensure stability
   
   4. Report findings and actions taken
   ```

4. **Test in Playground:**
   - Use the playground feature to test: "The app service sre-test-api-XXXX is returning 503 errors"
   
5. Click **Save**

## Step 4: Connect Azure Monitor Alerts

1. Go to **Integrations** in the left menu
2. Under **Azure Monitor**, click **Configure**
3. Enable the integration
4. Select the alerts to monitor:
   - `app-unhealthy-alert`
5. Map alerts to your incident response plan

---

## Testing the Setup

### Manual Test

1. Stop the App Service manually:
   ```powershell
   $AppName = Get-Content .app-name
   az webapp stop --name $AppName --resource-group rg-sre-agent-poc
   ```

2. Wait for Azure Monitor to detect the issue (~2-5 minutes)

3. Observe SRE Agent:
   - Check the agent's activity log
   - Verify it detects the alert
   - Confirm it executes remediation steps
   - Validate the app is restarted

### Chaos Studio Test

1. Run the chaos experiment:
   ```powershell
   # If using azd
   .\scripts\start-chaos.ps1
   
   # If using legacy scripts
   .\start-chaos.ps1
   ```

2. Monitor the SRE Agent dashboard for:
   - Incident detection
   - Automated triage
   - Remediation execution
   - Resolution confirmation

## Manual SRE Agent Creation

If you didn't deploy with `azd up` or set `AZURE_DEPLOY_SRE_AGENT=false`:

1. Navigate to [Azure Portal](https://portal.azure.com)
2. Search for "SRE Agent" in the search bar
3. Select "Azure SRE Agent (Preview)"
4. Click "Create"
5. Configure:
   - Subscription: Select your subscription
   - Resource Group: Your resource group
   - Name: `sre-agent-poc`
   - Region: Same as your resources
   - Access Level: High
   - Agent Mode: Review (or Autonomous for auto-remediation)
6. Click "Review + Create" then "Create"
7. After creation, assign the managed identity `Contributor` role on your resource group

## Runbook Reference

### Restart App Service

```bash
az webapp restart \
  --name <app-name> \
  --resource-group rg-sre-agent-poc
```

### Start Stopped App Service

```bash
az webapp start \
  --name <app-name> \
  --resource-group rg-sre-agent-poc
```

### Check App Service Status

```bash
az webapp show \
  --name <app-name> \
  --resource-group rg-sre-agent-poc \
  --query "{name:name, state:state, hostnames:hostNames}"
```

### Scale Up (Emergency)

```bash
az appservice plan update \
  --name <plan-name> \
  --resource-group rg-sre-agent-poc \
  --sku S1
```

## Troubleshooting

### SRE Agent Not Responding to Alerts

1. Verify the alert rule is firing:
   ```bash
   az monitor metrics alert show \
     --name app-unhealthy-alert \
     --resource-group rg-sre-agent-poc
   ```

2. Check SRE Agent has correct permissions (Contributor on resource group)

3. Verify the incident response plan is active

### Remediation Failing

1. Check the SRE Agent activity log for errors
2. Verify the managed identity has `Website Contributor` role
3. Test the remediation commands manually

## Expected Flow

```
Chaos Studio          Azure Monitor         SRE Agent
     |                      |                    |
     | Stop App Service     |                    |
     |--------------------->|                    |
     |                      | Detect 5xx errors  |
     |                      |------------------->|
     |                      |                    | Triage incident
     |                      |                    | Execute runbook
     |                      |<-------------------|
     |                      |    Restart app     |
     |                      |                    |
     |                      | App healthy again  |
     |                      |------------------->|
     |                      |                    | Resolve incident
```
