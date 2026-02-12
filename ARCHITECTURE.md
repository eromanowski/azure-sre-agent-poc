# Architecture

This document describes the architecture of the Azure SRE Agent + Chaos Studio proof of concept.

## Overview

The POC demonstrates a closed-loop autonomous remediation system where:

1. **Chaos Studio** injects a fault (stops the App Service)
2. **Azure Monitor** detects the outage and fires an alert
3. **SRE Agent** receives the alert and automatically remediates by restarting the app

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Azure Subscription                             │
│                                                                             │
│  ┌─────────────────┐                              ┌─────────────────────┐  │
│  │  Chaos Studio   │                              │    Azure Monitor    │  │
│  │                 │                              │                     │  │
│  │  ┌───────────┐  │      Stops App              │  ┌───────────────┐  │  │
│  │  │ Experiment│──┼──────────────────┐          │  │  Alert Rule   │  │  │
│  │  └───────────┘  │                  │          │  │  (5xx errors) │  │  │
│  └─────────────────┘                  │          │  └───────┬───────┘  │  │
│                                       ▼          │          │          │  │
│                              ┌─────────────────┐ │          │          │  │
│                              │   App Service   │ │          │          │  │
│                              │                 │◄┼──────────┘          │  │
│                              │  ┌───────────┐  │ │   Monitors          │  │
│                              │  │  Node.js  │  │ │                     │  │
│                              │  │    API    │  │ │                     │  │
│                              │  └───────────┘  │ │                     │  │
│                              └────────┬────────┘ │                     │  │
│                                       │          └──────────┬──────────┘  │
│                                       │                     │             │
│                                       │              Fires Alert          │
│                                       │                     │             │
│                              ┌────────┴────────┐            │             │
│                              │   Application   │            ▼             │
│                              │    Insights     │   ┌─────────────────┐    │
│                              └─────────────────┘   │    SRE Agent    │    │
│                                       ▲            │                 │    │
│                                       │            │  ┌───────────┐  │    │
│                                       │            │  │ Incident  │  │    │
│                                       └────────────┼──│ Response  │  │    │
│                                      Logs/Metrics  │  │   Plan    │  │    │
│                                                    │  └─────┬─────┘  │    │
│                                                    └────────┼────────┘    │
│                                                             │             │
│                                                      Restarts App         │
│                                                             │             │
│                                                             ▼             │
│                                                    ┌─────────────────┐    │
│                                                    │   App Service   │    │
│                                                    │   (Recovered)   │    │
│                                                    └─────────────────┘    │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Components

### App Service (Target)

A simple Node.js Express API deployed to Azure App Service.

| Endpoint | Purpose |
|----------|---------|
| `GET /` | API info |
| `GET /health` | Health check with uptime |
| `GET /status` | Detailed status with memory usage |
| `GET /error` | Simulates 500 error for testing |

**Configuration:**
- Runtime: Node.js 20 LTS
- SKU: F1 (Free) or B1 (Basic)
- Always On: Disabled (for cost savings in POC)

### Azure Monitor

Monitors the App Service and fires alerts when issues are detected.

**Alert Rule: `app-unhealthy-alert`**
- Metric: `Http5xx`
- Condition: Average > 5 over 5 minutes
- Severity: 2 (Warning)
- Action: Notify SRE Agent

### Application Insights

Collects telemetry from the App Service for observability.

**Captured Data:**
- Request traces
- Exception logs
- Performance metrics
- Availability data

### Chaos Studio

Injects controlled faults to test resilience.

**Experiment: `stop-app-experiment`**
- Target: App Service
- Fault: Stop application
- Duration: 5 minutes
- Identity: System-assigned managed identity with `Website Contributor` role

### SRE Agent

Autonomous agent that responds to incidents.

**Incident Response Plan:**
1. Receive alert from Azure Monitor
2. Diagnose App Service state
3. Execute remediation (start/restart app)
4. Verify recovery
5. Document actions taken

## Data Flow

### Normal Operation

```
User Request → App Service → Response (200 OK)
                    │
                    └──→ Application Insights (telemetry)
```

### Fault Injection Flow

```
1. Chaos Studio starts experiment
   │
   ▼
2. App Service stops (fault injected)
   │
   ▼
3. Incoming requests fail (503 errors)
   │
   ▼
4. Azure Monitor detects Http5xx spike
   │
   ▼
5. Alert rule fires (severity 2)
   │
   ▼
6. SRE Agent receives alert
   │
   ▼
7. SRE Agent executes incident response plan
   │
   ├──→ Check app state: "Stopped"
   │
   ├──→ Execute: az webapp start
   │
   └──→ Verify: app state = "Running"
   │
   ▼
8. App Service recovers
   │
   ▼
9. SRE Agent resolves incident
```

## Security

### Identity & Access

| Component | Identity Type | Required Roles |
|-----------|---------------|----------------|
| Chaos Experiment | System-assigned MI | `Website Contributor` on App Service |
| SRE Agent | System-assigned MI | `Contributor` on Resource Group |
| App Service | System-assigned MI | (optional) for accessing other resources |

### Network

- App Service: Public endpoint (HTTPS)
- All Azure management: Via Azure Resource Manager APIs
- No custom network configuration required for POC

## Deployment

### Resource Dependency Graph

```
Resource Group
    │
    ├── App Service Plan
    │       │
    │       └── App Service (Web App)
    │               │
    │               ├── Chaos Target
    │               │       │
    │               │       └── Stop Capability
    │               │
    │               └── Application Insights
    │
    ├── Alert Rule
    │       │
    │       └── (connected to SRE Agent)
    │
    ├── Chaos Experiment
    │       │
    │       └── Managed Identity → Role Assignment
    │
    └── SRE Agent
            │
            └── Incident Response Plan
```

### Deployment Order

1. `deploy.ps1` - Creates App Service, App Insights, Alert Rule
2. `setup-chaos.ps1` - Enables Chaos Studio, creates experiment
3. Manual: Configure SRE Agent in Azure Portal
4. `start-chaos.ps1` - Triggers the experiment

## Cost Considerations

| Resource | SKU | Estimated Monthly Cost |
|----------|-----|------------------------|
| App Service Plan | F1 (Free) | $0 |
| App Service Plan | B1 (Basic) | ~$13 |
| Application Insights | Pay-as-you-go | ~$2-5 (low volume) |
| Chaos Studio | Per experiment minute | ~$0.10/min |
| SRE Agent | Preview | Free during preview |

**Tip:** Use F1 (Free) tier for testing. Delete resources when not in use.

## Extending the POC

### Add More Fault Types

Edit `chaos-experiment.json` to add additional faults:
- CPU pressure
- Memory pressure
- Network latency
- DNS failure

### Multiple Applications

1. Deploy additional App Services
2. Create separate Chaos targets for each
3. Configure SRE Agent with app-specific response plans

### Custom Remediation

Create Azure Automation runbooks for complex remediation:
- Scale out during high load
- Failover to secondary region
- Rollback to previous deployment
