# Azure Arc Windows Server benefits

Checks **Activate Azure benefits** for eligible Arc connected Windows Server 2016 and newer in the chosen resource group. Licensing and existing ESU assignments have already been verified. SQL licensing is separate.

## Run

Download `azuredeploy.json` and open its folder in Azure PowerShell. Use subscription Owner or equivalent permissions. The deployment automatically creates or reuses its own policy identity.

For Cloud Shell, select **PowerShell**, not Bash, and upload `azuredeploy.json`. Confirm the uploaded file:

```powershell
Set-Location $HOME
Get-Item .\azuredeploy.json
```

Run the deployment script below from that folder. `-TemplateFile ".\azuredeploy.json"` means the JSON file in your current folder. This is Azure PowerShell, not Azure CLI.

Fill in the subscription and resource group. Change the cloud and region for Government Virginia:

```powershell
$ErrorActionPreference = "Stop"
$subscriptionId = "<subscription-id>"
$resourceGroup = "<resource-group>"
$cloud = "AzureCloud" # Government: AzureUSGovernment
$region = "eastus" # Government Virginia: usgovvirginia

Connect-AzAccount -Environment $cloud -Scope Process
Set-AzContext -SubscriptionId $subscriptionId -Scope Process
New-AzSubscriptionDeployment -Name "arc-win-benefits" `
  -Location $region -TemplateFile ".\azuredeploy.json" `
  -resourceGroupName $resourceGroup -confirmLicenseEntitlement $true
```

## Verify

Open **Azure Policy > Compliance > Arc Windows Server benefits and ESU checks** and check remediation succeeded. Then open the server's **Licenses > Windows Server** and confirm **Activate Azure benefits** is checked.

No keys or license IDs are needed for this deployment. The policy enables the Azure benefits checkbox and checks your existing ESU status. It does not create new ESU assignments.

Activation is asynchronous. Machines that fail prerequisites are reported, not forced on.

[Microsoft Learn](https://learn.microsoft.com/en-us/azure/azure-arc/servers/windows-server-management-overview) | [Policy source](https://github.com/S-Rimmer/azure-arc-license-policies/tree/main/policies/azure-government/windows-azure-hybrid-benefit) | [License](LICENSE.txt)
