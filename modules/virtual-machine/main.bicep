// =============================================================================
// VM Wrapper Module — Wraps AVM br/public:avm/res/compute/virtual-machine
// Hosted in SCM for organizational standardization and environment promotion
// =============================================================================

metadata name = 'Virtual Machine Wrapper Module'
metadata description = 'Wraps the Azure Verified Module (AVM) for Virtual Machines with organizational defaults and simplified interface.'
metadata owner = 'Platform Team'

// ── Target Scope ─────────────────────────────────────────────────────────────
targetScope = 'resourceGroup'

// ── Required Parameters ──────────────────────────────────────────────────────

@description('Required. Name of the virtual machine. Will be used as the resource name.')
@minLength(1)
@maxLength(64)
param name string

@description('Required. The subnet resource ID to attach the VM NIC to.')
param subnetResourceId string

@description('Required. The type of OS. Determines default image and auth settings.')
@allowed([
  'Linux'
  'Windows'
])
param osType string

@description('Required. The admin username for the VM.')
param adminUsername string

@description('Optional. The admin password for the VM. Required for Windows and password-based Linux.')
@secure()
param adminPassword string = ''

// ── Environment & Naming ─────────────────────────────────────────────────────

@description('Required. The environment name (e.g., dev, staging, prod). Used for tagging and naming.')
param environment string

@description('Optional. Azure region for deployment. Defaults to resource group location.')
param location string = resourceGroup().location

// ── VM Configuration ─────────────────────────────────────────────────────────

@description('Optional. The VM size/SKU. Defaults to Standard_D2s_v3.')
param vmSize string = 'Standard_D2s_v3'

@description('Optional. Availability zone. Use 0 for no zone, or 1/2/3.')
@allowed([
  0
  1
  2
  3
])
param zone int = 0

@description('Optional. The OS image reference. Defaults to Ubuntu 22.04 LTS for Linux or Windows Server 2022 for Windows.')
param imageReference object = osType == 'Linux' ? {
  publisher: 'Canonical'
  offer: '0001-com-ubuntu-server-jammy'
  sku: '22_04-lts-gen2'
  version: 'latest'
} : {
  publisher: 'MicrosoftWindowsServer'
  offer: 'WindowsServer'
  sku: '2022-datacenter-azure-edition'
  version: 'latest'
}

@description('Optional. The OS disk configuration.')
param osDisk object = {
  caching: 'ReadWrite'
  diskSizeGB: 128
  managedDisk: {
    storageAccountType: 'Premium_LRS'
  }
}

@description('Optional. Data disk configurations. Empty array means no data disks.')
param dataDisks array = []

// ── Networking ───────────────────────────────────────────────────────────────

@description('Optional. The NIC suffix appended to the VM name. Defaults to -nic-01.')
param nicSuffix string = '-nic-01'

@description('Optional. Whether to create a public IP for the VM. Defaults to false for security.')
param enablePublicIp bool = false



// ── Identity & Security ──────────────────────────────────────────────────────

@description('Optional. Enable system-assigned managed identity. Defaults to true.')
param enableSystemAssignedIdentity bool = true

@description('Optional. SSH public keys for Linux VMs. Array of objects with keyData and path.')
param publicKeys array = []

@description('Optional. Disable password authentication for Linux. Defaults to true if publicKeys are provided.')
param disablePasswordAuthentication bool = length(publicKeys) > 0

// ── Tags ─────────────────────────────────────────────────────────────────────

@description('Optional. Resource-level tags. Merged with default environment tags.')
param tags object = {}

// ── Advanced / Pass-through ──────────────────────────────────────────────────

@description('Optional. Custom computer name. Defaults to the VM name (truncated to 15 chars for Windows).')
param computerName string = ''

@description('Optional. Resource lock configuration.')
param lock object = {}

@description('Optional. Role assignments for the VM.')
param roleAssignments array = []

// ── Computed Values ──────────────────────────────────────────────────────────

var defaultTags = {
  Environment: environment
  ManagedBy: 'Bicep'
  Module: 'virtual-machine-wrapper'
}
var mergedTags = union(defaultTags, tags)

var effectiveComputerName = !empty(computerName)
  ? computerName
  : osType == 'Windows' ? take(name, 15) : name

// Build NIC config with optional public IP
var nicConfigWithPip = [
  {
    nicSuffix: nicSuffix
    ipConfigurations: [
      union(
        {
          name: 'ipconfig01'
          subnetResourceId: subnetResourceId
        },
        enablePublicIp ? {
          pipConfiguration: {
            publicIpNameSuffix: '-pip-01'
          }
        } : {}
      )
    ]
  }
]

var managedIdentities = enableSystemAssignedIdentity ? {
  systemAssigned: true
} : null

// ── AVM Module Deployment ────────────────────────────────────────────────────

module virtualMachine 'br/public:avm/res/compute/virtual-machine:0.11.0' = {
  name: '${name}-deployment'
  params: {
    name: name
    location: location
    zone: zone
    osType: osType
    vmSize: vmSize
    imageReference: imageReference
    osDisk: osDisk
    nicConfigurations: nicConfigWithPip
    adminUsername: adminUsername
    adminPassword: !empty(adminPassword) ? adminPassword : null
    computerName: effectiveComputerName
    tags: mergedTags
    dataDisks: !empty(dataDisks) ? dataDisks : null
    managedIdentities: managedIdentities
    disablePasswordAuthentication: osType == 'Linux' ? disablePasswordAuthentication : false
    publicKeys: osType == 'Linux' && length(publicKeys) > 0 ? publicKeys : null
    lock: !empty(lock) ? lock : null
    roleAssignments: !empty(roleAssignments) ? roleAssignments : null
  }
}

// ── Outputs ──────────────────────────────────────────────────────────────────

@description('The resource ID of the deployed virtual machine.')
output resourceId string = virtualMachine.outputs.resourceId

@description('The name of the deployed virtual machine.')
output name string = virtualMachine.outputs.name

@description('The principal ID of the system-assigned managed identity (if enabled).')
output systemAssignedMIPrincipalId string = virtualMachine.outputs.?systemAssignedMIPrincipalId ?? ''

@description('The location of the deployed virtual machine.')
output location string = virtualMachine.outputs.location
