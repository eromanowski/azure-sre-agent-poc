targetScope = 'subscription'

@minLength(1)
@maxLength(64)
@description('Name of the environment (e.g., dev, staging, prod)')
param environmentName string

@minLength(1)
@description('Primary location for all resources')
param location string

@description('Name of the App Service (auto-generated if not provided)')
param appServiceName string = ''

@description('Deploy SRE Agent (requires preview access)')
param deploySreAgent bool = true

@description('SRE Agent mode: Review (human approval), Autonomous (auto-remediate), ReadOnly')
@allowed(['Review', 'Autonomous', 'ReadOnly'])
param sreAgentMode string = 'Review'

// Tags for all resources
var tags = {
  'azd-env-name': environmentName
  purpose: 'sre-agent-poc'
}

// Generate unique suffix for resource names
var resourceToken = toLower(uniqueString(subscription().id, environmentName, location))
var abbrs = loadJsonContent('./abbreviations.json')

// Resource Group
resource rg 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: 'rg-${environmentName}'
  location: location
  tags: tags
}

// App Service and monitoring
module appService './modules/appservice.bicep' = {
  name: 'appservice'
  scope: rg
  params: {
    location: location
    tags: tags
    appServiceName: !empty(appServiceName) ? appServiceName : '${abbrs.webSitesAppService}${resourceToken}'
    appServicePlanName: '${abbrs.webServerFarms}${resourceToken}'
    applicationInsightsName: '${abbrs.insightsComponents}${resourceToken}'
    logAnalyticsWorkspaceName: '${abbrs.operationalInsightsWorkspaces}${resourceToken}'
  }
}

// Alert Rule
module alertRule './modules/alert.bicep' = {
  name: 'alertrule'
  scope: rg
  params: {
    appServiceId: appService.outputs.appServiceId
    appServiceName: appService.outputs.appServiceName
    tags: tags
  }
}

// Chaos Studio
module chaosStudio './modules/chaos.bicep' = {
  name: 'chaosstudio'
  scope: rg
  params: {
    location: location
    appServiceName: appService.outputs.appServiceName
    appServiceId: appService.outputs.appServiceId
    tags: tags
  }
}

// SRE Agent (optional - requires preview access)
module sreAgent './modules/sre-agent.bicep' = if (deploySreAgent) {
  name: 'sreagent'
  scope: rg
  params: {
    agentName: 'sre-agent-${resourceToken}'
    location: location
    tags: tags
    targetResourceGroupName: rg.name
    accessLevel: 'High'
    agentMode: sreAgentMode
    applicationInsightsConnectionString: appService.outputs.applicationInsightsConnectionString
    applicationInsightsAppId: appService.outputs.applicationInsightsAppId
  }
}

// Outputs for azd
output AZURE_LOCATION string = location
output AZURE_RESOURCE_GROUP string = rg.name
output AZURE_APP_NAME string = appService.outputs.appServiceName
output AZURE_APP_URL string = appService.outputs.appServiceUrl
output AZURE_CHAOS_EXPERIMENT_NAME string = chaosStudio.outputs.experimentName
output AZURE_SRE_AGENT_NAME string = deploySreAgent ? sreAgent.outputs.agentName : 'not-deployed'
output AZURE_SRE_AGENT_URL string = deploySreAgent ? sreAgent.outputs.agentPortalUrl : ''
