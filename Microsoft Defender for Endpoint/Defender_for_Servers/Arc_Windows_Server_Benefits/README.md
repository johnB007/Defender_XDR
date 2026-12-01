# Azure Arc Windows Server benefits

Checks **Activate Azure benefits** for eligible Arc connected Windows Server 2016 and newer in the chosen resource group. Licensing and ESU entitlement have already been confirmed. SQL licensing is separate.

## Run

Download `azuredeploy.json` and open its folder in Azure PowerShell. Use subscription Owner or equivalent permissions. The deployment automatically creates or reuses its own policy identity.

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

No keys are needed. Existing ESU assignments are unchanged. If an ESU assignment is missing, add `-existingEsuLicenseId "<existing-Arc-license-resource-id>"` to the deployment command; confirmed entitlement alone does not create that assignment.

Activation is asynchronous. Machines that fail prerequisites are reported, not forced on.

[Microsoft Learn](https://learn.microsoft.com/en-us/azure/azure-arc/servers/windows-server-management-overview) | [Policy source](https://github.com/S-Rimmer/azure-arc-license-policies/tree/main/policies/azure-government/windows-azure-hybrid-benefit) | [License](LICENSE.txt)
