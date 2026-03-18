using '../main.bicep'

param environment = 'staging'
param location = 'eastus2'
param subnetResourceId = '<subnet-resource-id>'
param adminUsername = 'azureadmin'

param tags = {
  CostCenter: 'Staging'
  Project: 'Infrastructure'
}

param vmInstances = [
  {
    name: 'app-stg-vm-01'
    osType: 'Linux'
    vmSize: 'Standard_D2s_v3'
    zone: 1
  }
  {
    name: 'app-stg-vm-02'
    osType: 'Linux'
    vmSize: 'Standard_D2s_v3'
    zone: 2
  }
  {
    name: 'app-stg-vm-03'
    osType: 'Windows'
    vmSize: 'Standard_D2s_v3'
    zone: 1
  }
]
