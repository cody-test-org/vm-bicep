// =============================================================================
// Main Orchestrator — Deploys N Virtual Machines per environment
// Usage: az deployment group create -g <rg> -f main.bicep -p environments/dev.bicepparam
// =============================================================================

metadata name = 'VM Deployment Orchestrator'
metadata description = 'Deploys one or more VMs using the SCM-hosted wrapper module. Designed for multi-environment promotion via .bicepparam files.'

targetScope = 'resourceGroup'

// ── Shared / Environment Parameters ──────────────────────────────────────────

@description('Required. Environment name used for naming and tagging (e.g., dev, staging, prod).')
param environment string

@description('Optional. Azure region. Defaults to resource group location.')
param location string = resourceGroup().location

@description('Required. The subnet resource ID for VM NICs.')
param subnetResourceId string

@description('Required. Admin username for all VMs in this deployment.')
param adminUsername string

@description('Optional. Admin password (for Windows VMs or password-based Linux). Use Key Vault reference in production.')
@secure()
param adminPassword string = ''

@description('Optional. SSH public keys for Linux VMs.')
param publicKeys array = []

@description('Optional. Tags applied to all VMs (merged with environment and module defaults).')
param tags object = {}

// ── VM Instance Definitions ──────────────────────────────────────────────────

@description('Required. Array of VM instance configurations. Each object defines a single VM.')
param vmInstances array
// Each vmInstance object should have:
//   name: string (required) — unique VM name
//   osType: 'Linux' | 'Windows' (required)
//   vmSize: string (optional, override per-VM)
//   zone: int (optional)
//   imageReference: object (optional)
//   osDisk: object (optional)
//   dataDisks: array (optional)
//   enablePublicIp: bool (optional)
//   tags: object (optional, merged with shared tags)

// ── VM Deployments (loop) ────────────────────────────────────────────────────

module vms './modules/virtual-machine/main.bicep' = [for (instance, i) in vmInstances: {
  name: 'vm-${instance.name}-${i}'
  params: {
    name: instance.name
    environment: environment
    location: location
    subnetResourceId: subnetResourceId
    osType: instance.osType
    adminUsername: adminUsername
    adminPassword: adminPassword
    vmSize: contains(instance, 'vmSize') ? instance.vmSize : 'Standard_D2s_v3'
    zone: contains(instance, 'zone') ? instance.zone : 0
    imageReference: contains(instance, 'imageReference') ? instance.imageReference : (instance.osType == 'Linux' ? {
      publisher: 'Canonical'
      offer: '0001-com-ubuntu-server-jammy'
      sku: '22_04-lts-gen2'
      version: 'latest'
    } : {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter-azure-edition'
      version: 'latest'
    })
    osDisk: contains(instance, 'osDisk') ? instance.osDisk : {
      caching: 'ReadWrite'
      diskSizeGB: 128
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
    }
    dataDisks: contains(instance, 'dataDisks') ? instance.dataDisks : []
    enablePublicIp: contains(instance, 'enablePublicIp') ? instance.enablePublicIp : false
    publicKeys: publicKeys
    tags: union(tags, contains(instance, 'tags') ? instance.tags : {})
  }
}]

// ── Outputs ──────────────────────────────────────────────────────────────────

@description('Array of deployed VM resource IDs.')
output vmResourceIds array = [for (instance, i) in vmInstances: vms[i].outputs.resourceId]

@description('Array of deployed VM names.')
output vmNames array = [for (instance, i) in vmInstances: vms[i].outputs.name]

@description('The environment this deployment targets.')
output deployedEnvironment string = environment
