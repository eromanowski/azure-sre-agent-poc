@description('Resource ID of the App Service to monitor')
param appServiceId string

@description('Name of the App Service')
param appServiceName string

@description('Tags for all resources')
param tags object

// Metric Alert for 5xx errors
resource httpErrorAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'app-unhealthy-alert'
  location: 'global'
  tags: tags
  properties: {
    description: 'App Service returning 5xx errors - triggers SRE Agent'
    severity: 2
    enabled: true
    scopes: [
      appServiceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Http5xxErrors'
          metricName: 'Http5xx'
          operator: 'GreaterThan'
          threshold: 5
          timeAggregation: 'Total'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    autoMitigate: true
  }
}

// Metric Alert for 4xx errors (catches 403 when app is stopped)
resource http4xxErrorAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'app-stopped-alert'
  location: 'global'
  tags: tags
  properties: {
    description: 'App Service returning 4xx errors (stopped/unavailable) - triggers SRE Agent'
    severity: 1
    enabled: true
    scopes: [
      appServiceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT1M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Http4xxErrors'
          metricName: 'Http4xx'
          operator: 'GreaterThan'
          threshold: 3
          timeAggregation: 'Total'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    autoMitigate: true
  }
}

output alertRuleName string = httpErrorAlert.name
output stoppedAlertRuleName string = http4xxErrorAlert.name
