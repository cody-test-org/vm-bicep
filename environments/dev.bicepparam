using '../main.bicep'

param environment = 'dev'
param location = 'eastus2'
param subnetResourceId = '<subnet-resource-id>'
param adminUsername = 'azureadmin'

param tags = {
  CostCenter: 'Development'
  Project: 'Infrastructure'
}

param vmInstances = [
  {
    name: 'app-dev-vm-01'
    osType: 'Linux'
    vmSize: 'Standard_B2ms'
    zone: 0
  }
  {
    name: 'app-dev-vm-02'
    osType: 'Windows'
    vmSize: 'Standard_B2ms'
    zone: 0
  }
]
