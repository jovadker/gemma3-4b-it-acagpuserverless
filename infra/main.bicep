// Azure Container Apps with GPU Support for gemma-3-4b-it
// Note: GPU workload profiles in Azure Container Apps are currently in preview
// and may not be available in all regions

targetScope = 'resourceGroup'

@description('Location for all resources')
param location string = resourceGroup().location

@description('Name of the Container App (legacy)')
param containerAppName string = 'gemma3-4b-llm-app'

@description('Name of the Container Apps Environment (legacy)')
param environmentName string = 'gemma3-4b-env'

@description('Name of the Container Apps managed environment')
param managedEnvironments_me_gpullm_name string = environmentName

@description('Name of the Azure Container Registry')
param registries_jvllmcontainers_name string = 'jvllmcontainersregistry'

@description('Name of the Log Analytics workspace')
param workspaces_workspacegpullmrg9013_name string = 'workspacegpullmrg9013'

@description('Container image to deploy')
param containerImageName string = 'mcr.microsoft.com/placeholder:latest' // Replace with your ACR image

@description('CPU cores for the container')
param cpuCores string = '4.0'

@description('Memory for the container')
param memorySize string = '16Gi'

@description('Minimum replicas')
param minReplicas int = 2

@description('Maximum replicas')
param maxReplicas int = 2

@description('HTTP scaling threshold: concurrent requests per replica before scaling out')
param httpScaleConcurrentRequests int = 1

// Log Analytics Workspace for monitoring
resource workspaces_workspacegpullmrg9013_name_resource 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaces_workspacegpullmrg9013_name
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource registries_jvllmcontainers_name_resource 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: registries_jvllmcontainers_name
  location: location
  sku: {
    name: 'Basic'
  }
  properties: {
    adminUserEnabled: false
  }
}

var acrLoginServer = registries_jvllmcontainers_name_resource.properties.loginServer

resource managedEnvironments_me_gpullm_name_resource 'Microsoft.App/managedEnvironments@2026-01-01' = {
  name: managedEnvironments_me_gpullm_name
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: workspaces_workspacegpullmrg9013_name_resource.properties.customerId
        sharedKey: workspaces_workspacegpullmrg9013_name_resource.listKeys().primarySharedKey
      }
    }
    zoneRedundant: false
    kedaConfiguration: {}
    daprConfiguration: {}
    customDomainConfiguration: {}
    workloadProfiles: [
      {
        workloadProfileType: 'Consumption'
        name: 'Consumption'
      }
      {
        workloadProfileType: 'Consumption-GPU-NC8as-T4'
        name: 'NC8as-T4'
      }
      {
        workloadProfileType: 'Consumption-GPU-NC24-A100'
        name: 'NC24-A100'
      }
    ]
    peerAuthentication: {
      mtls: {
        enabled: false
      }
    }
    peerTrafficConfiguration: {
      encryption: {
        enabled: false
      }
    }
    publicNetworkAccess: 'Enabled'
  }
}

resource containerapps_gemma_3_4b_gpu_name_resource 'Microsoft.App/containerApps@2024-03-01' = {
  name: containerAppName
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    environmentId: managedEnvironments_me_gpullm_name_resource.id
    // For Consumption GPU, this must match the environment workload profile *name*
    // e.g. "NC24-A100" (type: "Consumption-GPU-NC24-A100")
    workloadProfileName: 'NC24-A100'
    configuration: {
      activeRevisionsMode: 'Single'
      ingress: {
        external: true
        targetPort: 5000
        transport: 'http'
        allowInsecure: false
      }
      maxInactiveRevisions: 100
    }
    template: {
      containers: [
        {
          name: containerAppName
          image: 'mcr.microsoft.com/azuredocs/containerapps-helloworld:latest'
          resources: {
            cpu: json(cpuCores)
            memory: memorySize
          }
        }
      ]
      scale: {
        minReplicas: 0
        maxReplicas: 1
      }
    }
  }
}

resource acrPullRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registries_jvllmcontainers_name_resource.id, containerapps_gemma_3_4b_gpu_name_resource.id, 'acrpull')
  scope: registries_jvllmcontainers_name_resource
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d') // AcrPull
    principalId: containerapps_gemma_3_4b_gpu_name_resource.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

output containerAppUrl string = 'https://${containerapps_gemma_3_4b_gpu_name_resource.properties.configuration.ingress.fqdn}'
output containerAppName string = containerapps_gemma_3_4b_gpu_name_resource.name
output logAnalyticsWorkspaceId string = workspaces_workspacegpullmrg9013_name_resource.id
output acrLoginServer string = registries_jvllmcontainers_name_resource.properties.loginServer
