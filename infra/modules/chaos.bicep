@description('Location for resources')
param location string

@description('Name of the App Service')
param appServiceName string

@description('Resource ID of the App Service')
param appServiceId string

@description('Tags for all resources')
param tags object

var experimentName = 'stop-app-experiment'

// Reference existing App Service
resource appService 'Microsoft.Web/sites@2022-09-01' existing = {
  name: appServiceName
}

// Chaos Target for App Service (child resource)
resource chaosTarget 'Microsoft.Chaos/targets@2024-01-01' = {
  name: 'Microsoft-AppService'
  scope: appService
  properties: {}
}

// Chaos Capability (Stop)
resource chaosCapability 'Microsoft.Chaos/targets/capabilities@2024-01-01' = {
  name: 'Stop-1.0'
  parent: chaosTarget
  properties: {}
}

// Chaos Experiment (depends on target and capability)
resource chaosExperiment 'Microsoft.Chaos/experiments@2024-01-01' = {
  name: experimentName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  dependsOn: [
    chaosCapability
  ]
  properties: {
    selectors: [
      {
        type: 'List'
        id: 'selector1'
        targets: [
          {
            type: 'ChaosTarget'
            id: '${appServiceId}/providers/Microsoft.Chaos/targets/Microsoft-AppService'
          }
        ]
      }
    ]
    steps: [
      {
        name: 'Stop App Service'
        branches: [
          {
            name: 'Stop Branch'
            actions: [
              {
                type: 'continuous'
                name: 'urn:csci:microsoft:appService:stop/1.0'
                duration: 'PT5M'
                parameters: []
                selectorId: 'selector1'
              }
            ]
          }
        ]
      }
    ]
  }
}

// Role assignment for experiment to control App Service
resource roleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(chaosExperiment.id, appServiceId, 'Website Contributor')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'de139f84-1756-47ae-9be6-808fbbe84772') // Website Contributor
    principalId: chaosExperiment.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

output experimentName string = chaosExperiment.name
output experimentId string = chaosExperiment.id
