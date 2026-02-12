@description('Name of the SRE Agent')
param agentName string

@description('Location for the SRE Agent')
param location string

@description('Tags for all resources')
param tags object

@description('Resource group name to grant agent access to')
param targetResourceGroupName string

@description('Access level for the agent (High or Low)')
@allowed(['High', 'Low'])
param accessLevel string = 'High'

@description('Agent mode (Review, Autonomous, or ReadOnly)')
@allowed(['Review', 'Autonomous', 'ReadOnly'])
param agentMode string = 'Review'

@description('Existing Application Insights connection string')
param applicationInsightsConnectionString string

@description('Existing Application Insights App ID')
param applicationInsightsAppId string

// User-assigned managed identity for SRE Agent
#disable-next-line BCP073
resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: '${agentName}-identity'
  location: location
  tags: tags
  properties: {
    isolationScope: 'Regional'
  }
}

// SRE Agent (using correct preview API)
#disable-next-line BCP081
resource sreAgent 'Microsoft.App/agents@2025-05-01-preview' = {
  name: agentName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned, UserAssigned'
    userAssignedIdentities: {
      '${managedIdentity.id}': {}
    }
  }
  properties: {
    knowledgeGraphConfiguration: {
      identity: managedIdentity.id
      managedResources: []
    }
    actionConfiguration: {
      accessLevel: accessLevel
      identity: managedIdentity.id
      mode: agentMode
    }
    logConfiguration: {
      applicationInsightsConfiguration: {
        appId: applicationInsightsAppId
        connectionString: applicationInsightsConnectionString
      }
    }
  }
}

// Role assignments for the managed identity
var contributorRoleId = 'b24988ac-6180-42a0-ab88-20f7382dd24c'
var readerRoleId = 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
var logAnalyticsReaderRoleId = '73c42c96-874c-492b-b04d-ab87d138a893'

resource contributorRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (accessLevel == 'High') {
  name: guid(managedIdentity.id, targetResourceGroupName, contributorRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', contributorRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource readerRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (accessLevel == 'Low') {
  name: guid(managedIdentity.id, targetResourceGroupName, readerRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', readerRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource logAnalyticsReaderRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(managedIdentity.id, targetResourceGroupName, logAnalyticsReaderRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', logAnalyticsReaderRoleId)
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

output agentName string = sreAgent.name
output agentId string = sreAgent.id
output agentPortalUrl string = 'https://portal.azure.com/#view/Microsoft_Azure_PaasServerless/AgentFrameBlade.ReactView/id/${replace(sreAgent.id, '/', '%2F')}'
output managedIdentityId string = managedIdentity.id
output managedIdentityPrincipalId string = managedIdentity.properties.principalId
