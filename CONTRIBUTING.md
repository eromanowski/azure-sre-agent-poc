# Contributing to Azure SRE Agent POC

Thank you for your interest in contributing! This project demonstrates autonomous incident remediation using Azure SRE Agent and Chaos Studio.

## Getting Started

1. Fork the repository
2. Clone your fork locally
3. Install dependencies: `cd api && npm install`
4. Deploy to Azure: `azd up`

## Development

### Prerequisites

- [Azure CLI](https://docs.microsoft.com/cli/azure/install-azure-cli)
- [Azure Developer CLI (azd)](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd)
- [Node.js](https://nodejs.org/) (v18+)
- Azure subscription with SRE Agent preview access

### Project Structure

```
azure-sre-poc/
├── api/                    # Express.js API application
├── infra/                  # Bicep infrastructure templates
│   ├── main.bicep          # Main orchestration
│   └── modules/            # Resource modules
├── subagents/              # YAML definitions for custom subagents
├── azure.yaml              # Azure Developer CLI config
├── deploy-subagent.ps1     # Deploy subagents via API
└── start-chaos.ps1         # Trigger chaos experiment
```

### Making Changes

1. Create a feature branch: `git checkout -b feature/my-feature`
2. Make your changes
3. Test locally and in Azure
4. Commit with a clear message
5. Push and create a Pull Request

### Code Style

- Use consistent indentation (2 spaces for JS/YAML, 4 for PowerShell)
- Follow existing patterns in the codebase
- Keep infrastructure modular (one Bicep module per resource type)

## Reporting Issues

When reporting issues, please include:

- Azure region used
- Error messages (redact subscription IDs)
- Steps to reproduce
- Expected vs actual behavior

## Pull Requests

- Keep PRs focused on a single change
- Update documentation if needed
- Test deployment with `azd up` before submitting
- Ensure `azd down` cleans up all resources

## Questions?

Open an issue for questions about the project or Azure SRE Agent.
