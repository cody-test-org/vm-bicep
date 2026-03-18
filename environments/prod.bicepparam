using '../main.bicep'

param environment = 'prod'
param location = 'eastus2'
param subnetResourceId = '<subnet-resource-id>'
param adminUsername = 'azureadmin'

param tags = {
  CostCenter: 'Production'
  Project: 'Infrastructure'
  Criticality: 'High'
}

param vmInstances = [
  {
    name: 'app-prd-vm-01'
    osType: 'Linux'
    vmSize: 'Standard_D4s_v3'
    zone: 1
    osDisk: {
      caching: 'ReadWrite'
      diskSizeGB: 256
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
    }
    dataDisks: [
      {
        caching: 'ReadOnly'
        createOption: 'Empty'
        diskSizeGB: 512
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }
    ]
  }
  {
    name: 'app-prd-vm-02'
    osType: 'Linux'
    vmSize: 'Standard_D4s_v3'
    zone: 2
    osDisk: {
      caching: 'ReadWrite'
      diskSizeGB: 256
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
    }
    dataDisks: [
      {
        caching: 'ReadOnly'
        createOption: 'Empty'
        diskSizeGB: 512
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }
    ]
  }
  {
    name: 'app-prd-vm-03'
    osType: 'Windows'
    vmSize: 'Standard_D4s_v3'
    zone: 3
    osDisk: {
      caching: 'ReadWrite'
      diskSizeGB: 256
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
    }
  }
]
