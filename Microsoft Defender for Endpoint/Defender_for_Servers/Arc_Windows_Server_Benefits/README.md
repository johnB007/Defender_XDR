# Azure Arc Windows Server benefits

Checks **Activate Azure benefits** for eligible Arc connected Windows Server 2016 and newer in the chosen resource group. Licensing and existing ESU assignments have already been verified. SQL licensing is separate.

## Run

Use **PowerShell in Azure Cloud Shell** in the target Azure portal. Cloud Shell is already signed in. Do not run `Connect-AzAccount`. Use subscription Owner or equivalent permissions. The deployment automatically creates or reuses its own policy identity.

For Cloud Shell, select **PowerShell**, not Bash, and upload `azuredeploy.json`. Confirm the uploaded file:

```powershell
Set-Location $HOME
Get-Item .\azuredeploy.json
```

Run the script below from that folder. This is Azure PowerShell, not Azure CLI.

Replace the subscription and resource group placeholders. Set the region to `usgovvirginia` for Government Virginia or your commercial deployment region, such as `eastus`.

```powershell
$ErrorActionPreference = "Stop"
$subscriptionId = "<subscription-id>"
$resourceGroup = "<resource-group>"
$region = "<deployment-region>"

Set-AzContext -SubscriptionId $subscriptionId -Scope Process
New-AzSubscriptionDeployment -Name "arc-win-benefits" -Location $region -TemplateFile ".\azuredeploy.json" -resourceGroupName $resourceGroup -confirmLicenseEntitlement $true
```

Keep the final command on one line. If you see `>>` instead of `PS`, press **Ctrl+C** and paste the complete command again.

**Run once and wait.** Deployment can stay quiet for several minutes while remediation evaluates. Keep Cloud Shell open. No output does not mean it stopped.

Before any retry, check status in the same subscription:

```powershell
Get-AzSubscriptionDeployment -Name "arc-win-benefits" | Select-Object DeploymentName, ProvisioningState, Timestamp
```

`Running`, `Accepted` or `DeploymentActive`: an operation is still active. Wait; do not cancel, rename or start another deployment. `Succeeded`: deployment completed. `Failed` or `Canceled`: inspect the deployment error before retrying.

If Cloud Shell warns that storage is unavailable, uploaded files will not survive a session restart. Upload the JSON again after restarting.

## Verify

Open **Azure Policy > Compliance > Arc Windows Server benefits and ESU checks** and check remediation succeeded. Then open the server's **Licenses > Windows Server** and confirm **Activate Azure benefits** is checked.

No keys or license IDs are needed for this deployment. The policy enables the Azure benefits checkbox and checks your existing ESU status. It does not create new ESU assignments.

Activation is asynchronous. Machines that fail prerequisites are reported, not forced on.

[Microsoft Learn](https://learn.microsoft.com/en-us/azure/azure-arc/servers/windows-server-management-overview) | [Policy source](https://github.com/S-Rimmer/azure-arc-license-policies/tree/main/policies/azure-government/windows-azure-hybrid-benefit) | [License](LICENSE.txt)
