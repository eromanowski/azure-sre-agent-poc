# Azure SRE Agent + Chaos Studio Proof of Concept

> Demonstrate autonomous incident remediation using Azure SRE Agent and Chaos Studio

This proof of concept shows how to configure Azure SRE Agent to automatically detect and remediate App Service outages triggered by Chaos Studio experiments.

## Architecture

```
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────┐
│  Chaos Studio   │────>│   App Service    │────>│  Azure Monitor  │
│   Experiment    │     │   (Test API)     │     │     Alerts      │
└─────────────────┘     └──────────────────┘     └────────┬────────┘
                                                          │
                                                          ▼
                                                ┌─────────────────┐
                                                │   SRE Agent     │
                                                │   (Remediate)   │
                                                └────────┬────────┘
                                                          │
                                                          ▼
                                                ┌─────────────────┐
                                                │  Auto-Restart   │
                                                │   App Service   │
                                                └─────────────────┘
```

## Quick Start

### Prerequisites

- [Azure Developer CLI (azd)](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd) installed
- Azure CLI installed and authenticated (`az login`)
- Azure subscription with SRE Agent preview access

### Deploy

```powershell
azd up
```

This provisions all infrastructure in one command:
- Resource Group
- App Service Plan (B1 Linux) + Web App with Node.js API
- Application Insights + Log Analytics
- Alert Rule for 5xx errors
- Chaos Studio experiment
- SRE Agent (with managed identity and role assignments)

### Configure SRE Agent

The SRE Agent is deployed automatically. Configure it via:

**Option A: API (Recommended)**
```powershell
.\deploy-subagent.ps1
```

**Option B: Portal UI**

See [SRE-AGENT-SETUP.md](SRE-AGENT-SETUP.md) for step-by-step instructions.

### Run the Test

```powershell
.\start-chaos.ps1
```

Watch the SRE Agent automatically detect and remediate the issue.

### Cleanup

```powershell
azd down
```

## Files

| File | Description |
|------|-------------|
| `azure.yaml` | Azure Developer CLI configuration |
| `infra/` | Bicep templates for infrastructure |
| `api/` | Simple Express API with health endpoint |
| `start-chaos.ps1` | Trigger the chaos experiment |
| `deploy-subagent.ps1` | Deploy subagent via SRE Agent API |
| `subagents/` | YAML definitions for custom subagents |
| `SRE-AGENT-SETUP.md` | SRE Agent configuration guide |
| `ARCHITECTURE.md` | Detailed architecture documentation |
| `CONTRIBUTING.md` | Contribution guidelines |

## API Endpoints

Once deployed, the API exposes:

| Endpoint | Description |
|----------|-------------|
| `GET /` | API info and available endpoints |
| `GET /health` | Health check with uptime |
| `GET /status` | Detailed status with memory usage |
| `GET /error` | Simulated 500 error (for testing) |

## Customization

```powershell
# Deploy without SRE Agent (if you don't have preview access)
azd env set AZURE_DEPLOY_SRE_AGENT false
azd up

# Set SRE Agent to autonomous mode (auto-remediate without approval)
azd env set AZURE_SRE_AGENT_MODE Autonomous
azd up
```

## Troubleshooting

### Chaos experiment fails to start

Check that the experiment's managed identity has the `Website Contributor` role on the App Service.

### SRE Agent not responding

1. Verify alert is firing: Azure Monitor > Alerts
2. Check SRE Agent logs: SRE Agent > Activity log
3. Ensure incident response plan is enabled

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
