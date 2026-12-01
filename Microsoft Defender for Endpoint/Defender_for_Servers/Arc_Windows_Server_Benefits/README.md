# Azure Arc Windows Server benefits

Automatically checks **Activate Azure benefits** for eligible Arc connected Windows Server 2016, 2019, 2022 and 2025, Standard and Datacenter, in one resource group.

One JSON deploys three checks in one initiative: benefits activation, prerequisite auditing and Server 2016 ESU readiness auditing. SQL licensing is not included.

## Before deploying

1. Have the subscription ID, resource group and deployment region.
2. Confirm active Software Assurance or eligible Windows Server subscriptions for every targeted present and future server.
3. Use Azure subscription Owner or equivalent deployment, policy and role assignment permissions.
4. Allow one system assigned identity on the policy assignment. The JSON creates it automatically for a new assignment and reuses it when updating the same assignment. No separate identity resource, app registration or secret is needed. It cannot borrow another assignment's system assigned identity.
5. Machines must report **Licensed**, be connected to Arc and run Arc agent 1.47 or newer. AMA is not required for this checkbox.

The policy identity receives **Azure Connected Machine Resource Administrator** at the target resource group only.

## Choose the Azure cloud

| Target | Cloud selection | Deployment region |
| --- | --- | --- |
| Commercial Azure | `AzureCloud` | For example, `eastus` |
| Azure Government Virginia | `AzureUSGovernment` | `usgovvirginia` |

Government Virginia activation has been verified by the customer in their environment, and this JSON permits it. Microsoft Learn currently still lists Virginia among the excluded regions; this is a documented difference from the customer's observed result, not a claim of general Microsoft support. Validate the result in the target environment. US Gov Arizona and the excluded China regions remain blocked by this package.

## Deploy with Azure CLI

Download `azuredeploy.json` and open its folder. Use an Azure CLI session already signed in to the correct cloud through your approved interactive sign in method. No device code flow is required.

If needed, select the cloud **before** signing in:

```powershell
az cloud set --name "<cloud-name>"
```

Replace `<cloud-name>` with one value from the table, then sign in using the approved method.

Run this one deployment command, replacing the three placeholders:

```powershell
az deployment sub create `
  --subscription "<subscription-id>" `
  --name "arc-win-benefits" `
  --location "<deployment-region>" `
  --template-file ".\azuredeploy.json" `
  --parameters resourceGroupName="<resource-group>" confirmLicenseEntitlement=true
```

The examples use PowerShell line continuation. Signing in alone does not deploy the policy. If Azure CLI authentication is blocked by organizational policy, use the Azure PowerShell alternative below rather than bypassing that restriction.

## Azure PowerShell alternative

Use the appropriate sign in command, then deploy:

```powershell
Connect-AzAccount -Environment "<cloud-name>" -Scope Process
Set-AzContext -SubscriptionId "<subscription-id>" -Scope Process
New-AzSubscriptionDeployment -Name "arc-win-benefits" `
  -Location "<deployment-region>" -TemplateFile ".\azuredeploy.json" `
  -resourceGroupName "<resource-group>" -confirmLicenseEntitlement $true
```

## Optional: assign an existing Server 2016 Arc ESU license

For CLI, add `existingEsuLicenseId="/subscriptions/<id>/resourceGroups/<group>/providers/Microsoft.HybridCompute/licenses/<license>"` after `--parameters`.

For PowerShell, add `-existingEsuLicenseId "<license-resource-id>"` to the deployment command.

The license must already be activated, target Windows Server 2016, be in the same resource group and region as the covered machines, and have sufficient purchased core coverage. Physical core licensing conservatively matches the server edition; a Standard virtual core license can cover either edition when the licensing basis is valid. Confirm the covered scope before supplying the ID. ESU linking requires Arc agent 1.62 or newer.

Existing ESU links are preserved. No license is purchased, activated or resized. Without this parameter, benefits activation still runs and existing ESU assignments remain unchanged. Annual volume licensing ESUs and Arc ESU resources are different; an ESU agreement or MAK is not an Arc license resource ID. No product key is supplied to this JSON.

## Check the result

Open **Azure Policy > Compliance > Arc Windows Server benefits and ESU checks**. Initial remediation handles existing eligible machines; evaluation and activation are asynchronous.

On each eligible server, open **Licenses > Windows Server** and confirm **Activate Azure benefits** is checked. When using optional ESU linking, also check **Licenses > ESU license 2016** and confirm the assigned license and active key state. A successful deployment or compliant policy does not prove sufficient licensed cores or installed patches.

New or updated eligible machines are handled after Arc publishes their inventory. Existing machines that become eligible later may need another benefits remediation. A compliance scan alone does not remediate existing drift. If role permissions have not propagated, resolve the reported error and rerun remediation.

The policy does not activate guest Windows, install AMA, configure every included service, enroll Hotpatch or configure SQL licensing. Resolve a Windows **Unlicensed** report through the customer's existing activation method. Benefits differ by OS version; storage, networking and log ingestion can still incur charges.

## Verification

The preceding version was deployed successfully in a commercial Azure lab, preserving its existing policy identity. Initial remediation succeeded with zero required profile deployments because the Server 2025 target already had benefits checked. All machine license profiles remained unchanged. This does not prove a new activation transition or live Server 2016 ESU delivery.

Version 1.3 removes the Virginia block based on customer verification. It passed 13 local regression test groups and ARM Provider validation in commercial Azure. No independent Government deployment or ESU delivery test is claimed.

## References

1. [Microsoft Learn: Windows Server management benefits and requirements](https://learn.microsoft.com/en-us/azure/azure-arc/servers/windows-server-management-overview)
2. [Microsoft Learn: prepare Server 2016 ESUs](https://learn.microsoft.com/en-us/azure/azure-arc/servers/prepare-extended-security-updates?pivots=windows-server-2016)
3. [Microsoft Learn: assign Arc ESU licenses](https://learn.microsoft.com/en-us/azure/azure-arc/servers/deliver-extended-security-updates?pivots=windows-server-2016)
4. [Microsoft Learn: policy remediation and identity](https://learn.microsoft.com/en-us/azure/governance/policy/how-to/remediate-resources)

The activation approach follows the [community Arc licensing policy example](https://github.com/S-Rimmer/azure-arc-license-policies/tree/main/policies/azure-government/windows-azure-hybrid-benefit). Its MIT notice is retained in [LICENSE.txt](LICENSE.txt).
