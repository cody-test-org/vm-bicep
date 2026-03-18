# Azure VM Bicep Module

## Overview

A scalable, modular Bicep solution for deploying Azure Virtual Machines across multiple environments.

- **Azure Verified Modules (AVM)** — uses [`br/public:avm/res/compute/virtual-machine:0.11.0`](https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/compute/virtual-machine) as the underlying VM resource module
- **SCM-hosted wrapper** — the AVM module is wrapped in a local module (`modules/virtual-machine/main.bicep`) to enforce organizational standards, defaults, and naming conventions
- **Multi-environment promotion** — environment-specific configuration lives in `.bicepparam` files, enabling consistent deployments from dev through production

## Architecture

The project follows a **3-layer delegation pattern**:

```
.bicepparam          →  main.bicep          →  modules/virtual-machine/main.bicep  →  AVM Module
(environment config)    (orchestration)         (org wrapper)                          (registry)
```

1. **`.bicepparam` files** supply environment-specific values (VM count, sizes, zones, disks).
2. **`main.bicep`** orchestrates the deployment — loops over VM instances and delegates to the wrapper module.
3. **`modules/virtual-machine/main.bicep`** applies organizational defaults and passes configuration to the AVM public registry module.
4. **AVM `br/public:avm/res/compute/virtual-machine:0.11.0`** provisions the actual Azure resources.

### Directory Structure

```
vm-bicep/
├── bicepconfig.json              # Module aliases and linting rules
├── main.bicep                    # Entry point — orchestrates VM deployments
├── modules/
│   └── virtual-machine/
│       └── main.bicep            # Wrapper around AVM VM module
├── environments/
│   ├── dev.bicepparam            # Dev: 2 VMs, B-series, no zones
│   ├── staging.bicepparam        # Staging: 3 VMs, D2s, zone-distributed
│   └── prod.bicepparam           # Prod: 3 VMs, D4s, Premium disks, full HA
└── README.md
```

## Prerequisites

| Requirement | Details |
|---|---|
| **Azure CLI** | Version 2.50+ with Bicep CLI (`az bicep version`) |
| **Azure subscription** | With a pre-existing resource group for the target environment |
| **Virtual network** | A VNet with at least one subnet — you need the full subnet resource ID |
| **RBAC permissions** | **Contributor** role (or equivalent) on the target resource group |

## Quick Start

### Deploy to Dev

```bash
az deployment group create \
  --resource-group rg-dev \
  --template-file main.bicep \
  --parameters environments/dev.bicepparam \
  --parameters adminPassword='<secure-password>'
```

### Deploy to Staging

```bash
az deployment group create \
  --resource-group rg-staging \
  --template-file main.bicep \
  --parameters environments/staging.bicepparam \
  --parameters adminPassword='<secure-password>'
```

### Deploy to Production

```bash
az deployment group create \
  --resource-group rg-prod \
  --template-file main.bicep \
  --parameters environments/prod.bicepparam \
  --parameters adminPassword='<secure-password>'
```

> **Tip:** Use `--what-if` before deploying to preview changes:
>
> ```bash
> az deployment group what-if \
>   --resource-group rg-dev \
>   --template-file main.bicep \
>   --parameters environments/dev.bicepparam \
>   --parameters adminPassword='<secure-password>'
> ```

## Adding a New Environment

1. **Copy** an existing `.bicepparam` file as a starting point:

   ```bash
   cp environments/dev.bicepparam environments/uat.bicepparam
   ```

2. **Update** the environment name, VM names, sizes, and zones to match the new environment.

3. **Replace** the subnet resource ID with the target environment's subnet.

4. **Deploy** using the new parameter file:

   ```bash
   az deployment group create \
     --resource-group rg-uat \
     --template-file main.bicep \
     --parameters environments/uat.bicepparam \
     --parameters adminPassword='<secure-password>'
   ```

### Minimal Example (`.bicepparam`)

```bicep
using '../main.bicep'

param environmentName = 'uat'
param location = 'eastus2'
param subnetResourceId = '/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.Network/virtualNetworks/<vnet>/subnets/<subnet>'
param adminUsername = 'azureuser'

param vmInstances = [
  {
    name: 'vm-uat-01'
    osType: 'Linux'
    vmSize: 'Standard_D2s_v5'
  }
]
```

## VM Instance Configuration

Each entry in the `vmInstances` array supports the following fields:

| Field | Type | Required | Description |
|---|---|---|---|
| `name` | `string` | **Yes** | The VM resource name. Must be unique within the deployment. |
| `osType` | `'Linux' \| 'Windows'` | **Yes** | The operating system type. Determines default image and OS disk settings. |
| `vmSize` | `string` | No | Azure VM SKU (e.g., `Standard_B2s`, `Standard_D4s_v5`). Falls back to the environment default. |
| `availabilityZone` | `string` | No | Availability zone (`'1'`, `'2'`, or `'3'`). Omit for no zone pinning. |
| `imageReference` | `object` | No | Custom image reference (`publisher`, `offer`, `sku`, `version`). Defaults to Ubuntu 22.04 LTS for Linux or Windows Server 2022 for Windows. |
| `osDisk` | `object` | No | OS disk configuration (`diskSizeGB`, `managedDisk.storageAccountType`). Defaults to `StandardSSD_LRS`. |
| `dataDisks` | `array` | No | Array of additional data disks with `diskSizeGB`, `lun`, and `managedDisk` properties. |
| `enablePublicIp` | `bool` | No | Whether to attach a public IP. Defaults to `false`. |
| `tags` | `object` | No | Additional tags to merge with the default resource tags. |

### Example

```bicep
param vmInstances = [
  {
    name: 'vm-prod-web-01'
    osType: 'Linux'
    vmSize: 'Standard_D4s_v5'
    availabilityZone: '1'
    osDisk: {
      diskSizeGB: 128
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
    }
    dataDisks: [
      {
        diskSizeGB: 256
        lun: 0
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }
    ]
    tags: {
      role: 'web'
    }
  }
]
```

## Security Considerations

- **`adminPassword`** — Never commit passwords to source control. Pass them at deploy time via `--parameters adminPassword=...`, a Key Vault reference, or CI/CD pipeline secrets.
- **SSH keys** — Preferred over passwords for Linux VMs. Configure key-based authentication for production workloads.
- **Public IPs** — Disabled by default (`enablePublicIp: false`). Enable only when necessary and pair with NSG rules.
- **Managed identity** — System-assigned managed identity is enabled by default, allowing the VM to authenticate to Azure services without stored credentials.

## CI/CD Integration

### GitHub Actions

```yaml
name: Deploy VMs

on:
  push:
    branches: [main]

jobs:
  deploy-dev:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - uses: azure/login@v2
        with:
          creds: ${{ secrets.AZURE_CREDENTIALS }}

      - name: Deploy to Dev
        uses: azure/arm-deploy@v2
        with:
          resourceGroupName: rg-dev
          template: main.bicep
          parameters: environments/dev.bicepparam adminPassword=${{ secrets.VM_ADMIN_PASSWORD }}
```

### Azure DevOps

```yaml
trigger:
  branches:
    include:
      - main

pool:
  vmImage: ubuntu-latest

steps:
  - task: AzureResourceManagerTemplateDeployment@3
    inputs:
      azureResourceManagerConnection: 'service-connection'
      resourceGroupName: 'rg-dev'
      location: 'eastus2'
      templateLocation: 'Linked artifact'
      csmFile: 'main.bicep'
      csmParametersFile: 'environments/dev.bicepparam'
      overrideParameters: '-adminPassword $(vmAdminPassword)'
```

## Publishing to Private Registry (Optional)

To share the wrapper module across teams, publish it to an Azure Container Registry (ACR):

```bash
# Create an ACR for Bicep modules (one-time setup)
az acr create --name myorgbicepregistry --resource-group rg-shared --sku Standard

# Publish the module
az bicep publish \
  --file modules/virtual-machine/main.bicep \
  --target br:myorgbicepregistry.azurecr.io/bicep/modules/virtual-machine:1.0.0
```

Then reference it from other projects:

```bicep
module vm 'br:myorgbicepregistry.azurecr.io/bicep/modules/virtual-machine:1.0.0' = {
  name: 'vm-deployment'
  params: {
    // ...
  }
}
```

## AVM Module Reference

| Resource | Link |
|---|---|
| Azure Verified Modules (AVM) | <https://azure.github.io/Azure-Verified-Modules/> |
| AVM VM Module (source) | <https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/compute/virtual-machine> |
| **Current version used** | `0.11.0` |

## License

This project is for **internal / organizational use only**. Not licensed for external distribution.
