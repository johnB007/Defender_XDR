# Oscar direct Blob copy

Consumption Logic App for the missing transfer step after a completed MDE
GetFile command. Azure Storage copies directly from the signed MDE source
Blob into a dedicated private container in an existing storage account.
No archive bytes pass through the workflow. No Function, hosting plan,
orchestration VM, storage account or Key Vault is created.

## Input and scope

The authenticated operator submits `actionId` and `commandIndex`.
The workflow requires a completed GetFile command for the pinned machine.
It obtains a fresh source URL, pins its host, starts a conditional copy,
polls the saved copy ID and checks the copied transport length. Existing
matching copies are resumed without overwriting. Failed or expired copies
require operator review rather than automatic destructive replacement.

This component does not launch Oscar, issue GetFile, run cleanup, or
replace existing collection entry points. Invoke once per completed archive
part. A comment describes one copied object, never the entire collection.
It does not fix a failed MDE GetFile action.

`Invoke-OscarBlobCopy.ps1` invokes the authenticated workflow from an analyst
computer. Pass the workflow ARM ID and the existing action ID. Add
`-WaitForCompletion` to check the run rather than treating HTTP 202 as success.
The workflow serializes runs and uses asynchronous responses. Invalid inputs
can be accepted as HTTP 202 but fail ParseJson before any MDE access.
Check the run outcome, not the initial response.

## Access and prerequisites

Deployment defaults to Disabled. Request SAS authentication is disabled.
Entra authentication is restricted to the configured tenant and operator.
The workflow identity needs the documented MDE `Machine.ReadWrite.All`
application permission to obtain result URLs. Despite that broad API
permission, this definition contains only MDE GET requests.

Two custom roles grant Blob read and write only on the dedicated container
and comment read and write only on the configured Sentinel incident.
Neither role grants deletion, account keys or delegation key generation.
Grant the MDE application permission separately and verify propagation
before enabling the workflow. No connector connections are required.

Analysts use their existing authorized Entra identity to download from
Storage Browser. Comments include the private object URI and Storage Browser
link. They do not contain a public link or bearer SAS token. Existing analyst
access must be verified; deployment does not grant analyst permissions.

## Transport and evidence

The destination uses `.mde-download` because direct copy preserves the MDE
transport exactly. It may be a GZip wrapper around an Oscar `.7z` archive
part. Decode that wrapper before opening the original split archive.
Preserve all original parts. Copy status and matching transport length do
not prove the original archive SHA256. The workflow explicitly reports
`originalIntegrityVerified: false`.

No evidence retention policy is modified. Stored objects persist subject
to the storage account's existing lifecycle rules. A retained object is
independent of the original MDE URL expiry. Government is not validated.

## Cost and deployment

Charges are Consumption action executions, Blob capacity, storage
operations and applicable data transfer. There is no dedicated hourly
compute allocation. Polling is bounded to 60 iterations and 20 minutes.

Deploy `azuredeploy.json` with the existing storage account, machine,
incident, operator and actual MDE source Blob host allowlist. Different
results can use different Microsoft storage accounts; observe each host
from the MDE API before allowing it. Do not accept a caller supplied source
URL or widen the allowlist to arbitrary domains. Inspect the incremental
preview before deployment. Authorize the identity, enable only after
checking actual resource settings, and invoke using an Entra bearer token.
Do not attach an automatic Sentinel rule until collection integration and
full size acceptance have passed. No source download URL is an output.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-BlobCopy%2Fazuredeploy.json)
[![Deploy to Azure Gov](https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/1-CONTRIBUTION-GUIDE/images/deploytoazuregov.svg)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-BlobCopy%2Fazuredeploy.json)

Deploy buttons require explicit publication to the referenced branch.
Local creation and Azure deployment do not publish files to GitHub.

## Independent verification

`Verify-OscarCopy.py` streams the entire copied object using the operator's
existing Azure CLI storage token. It detects a GZip wrapper, checks its
integrity, and verifies decoded original length and SHA256 against the
approved collection manifest. It also computes transport SHA256. No archive
bytes or tokens are written to disk by this verifier. It uses Python standard
libraries and does not install dependencies.

The operator needs Blob read access on the destination container. Azure
Owner is not equivalent to Blob data access. This deployment grants data
access to the workflow only, not to the deploying operator or other analysts.
Do not silently grant analyst access to make verification pass.

Example from the analyst computer:

```powershell
python .\Verify-OscarCopy.py --account <existing-account> `
  --action-id <completed-action-guid> --command-index 0 `
  --expected-bytes <manifest-length> --expected-sha256 <manifest-sha256>
```

Replaying the same action and command resumes its existing copy without
overwriting or storing another archive. Each successful invocation posts a
new comment; operators should reconcile the original run before replaying.

## Lab deployment evidence

On November 5, 2026 the Consumption workflow was deployed and enabled.
Its deployed definition exactly matched the local template. A small
existing MDE result and both existing original Oscar archive parts were
copied. The archive transport sizes were 1992902148 and 342975919 bytes.
Both corresponding incident comments were independently read.
These were existing completed GetFile results, not a fresh collection.

Thirteen local tests passed. Calls without a bearer token and with the wrong
audience returned HTTP 401. An extra request property failed ParseJson and
did not reach MDE. The dedicated container remained private and neither
rejected compute plan was recreated.

After explicit approval, the lab operator received Storage Blob Data Reader
only on the new container. The assignment was independently read back.
Initial HTTP 403 responses cleared after permission propagation. Both entire
private objects were then streamed with that operator identity and their
GZip wrappers decoded. The original lengths, 1992294400 and 342871311 bytes,
and both original SHA256 values matched the approved collection manifest.
See `validation-results.json` for the individual readback receipts.

This verifies authenticated file download and original integrity for these
two existing results. Other analysts still need their own approved access.
The deployment is not a complete collector launch replacement, Government
acceptance, or a new retention implementation. Hash verification was an
independent acceptance check, not an automatic step inside the Logic App.

## References

1. [Copy Blob](https://learn.microsoft.com/en-us/rest/api/storageservices/copy-blob)
2. [MDE result links](https://learn.microsoft.com/en-us/defender-endpoint/api/get-live-response-result)
3. [Machine actions](https://learn.microsoft.com/en-us/defender-endpoint/api/machineaction)
4. [Sentinel incident comments](https://learn.microsoft.com/en-us/rest/api/securityinsights/incident-comments/create-or-update?view=rest-securityinsights-2025-06-01)
