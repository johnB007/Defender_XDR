# Oscar Collection playbooks

Three Consumption workflows, deployed Disabled by default, receive Microsoft Sentinel incident, alert,
or Host entity triggers and queue one authenticated JSON BlockBlob request.
Queued means durable admission only, not collection or notification completion.
The host owns LR dispatch, monitoring, publication, mail and both comment paths.

## Prerequisites
Supply private parameters for the storage account and approved device identity.
Grant each workflow Blob Data Contributor only on oscar-requests.
Native Sentinel triggers separately require Sentinel Reader on the workspace.
Sentinel Reader was explicitly approved, granted, and verified for all three
workflow identities at the SOC-Central workspace scope.
New scoped Sentinel connections use system assigned managed identity. No secrets.

## Safety and limitations
All workflows deploy Disabled. Do not enable until the host bridge is ready.
Exactly one Host entity must match the pinned hostname. Any exposed MDE ID must
also match. Missing or ambiguous hosts are rejected, including in smoke mode.
Incident preserves its ARM ID and provider incident ID.
Only recognized Microsoft XDR or Microsoft 365 Defender incident providers populate
the XDR incident ID. Other providers retain the Sentinel ARM origin only.
Real alert launches queue top level providerAlertId and sentinelWorkspaceArmId,
with xdr empty until authoritative host resolution. Sentinel ProviderAlertId is
not assumed to be a Graph alerts_v2 ID. No prefix conversion is performed here.
The installed host bridge passed 85 checks. Provider resolution uses an explicit
parent Graph incident expansion when available; otherwise it scans at most 500
recent Graph alerts_v2 candidates. It verifies the exact providerAlertId and device
evidence, maps the parent incident to Sentinel, and persists the resolution
immutably before any collection. It does not use machine-scoped MDE alert
candidates: that route returned 403, and no new permission was granted.
The actual 324 expanded-parent mapping passed live verification. The bounded
recent-500 scan did not find the older 324 alert; an explicit parent incident or
Graph alert ID is required for targets outside that bound.
Standalone Sentinel alerts absent from Graph must fail clearly on the host.
Workspace ARM from trigger is accepted only when equal to the pinned workspace;
a workspace GUID or absent value uses the explicitly pinned workspace ARM.
Keep workflows disabled unless their operating scope is explicitly approved.
The incident entry is now approved and Enabled for pinned existing evidence
adoption only. Alert and Device remain Disabled.
Optional IDs are omitted, never emitted as empty strings. Smoke also requires
the exact approved incident or alert origin; a different 324 incident is rejected.
Host entity smoke requires the matching exposed MDE ID.
Host entity invocation has no inferred incident. The host must validate targets.
No Graph or MDE lookup permissions are granted to these workflows.
These are Sentinel entry points, not a claimed native Defender device action.
Manual LR requires separate explicit job adoption into the host bridge.

SmokeMode defaults false. SmokeExistingJobId defaults empty. Smoke mode queues
adoption only and requires explicit existing evidence and mapped incident parameters.
No callback URL is exported. Inputs and outputs are secured. Request blobs are
created with If-None-Match *, no overwrite and no automatic HTTP retries.
The host writes receipts/<sha256(requestId) first 32 lowercase hex>.json.
Only a successful enqueue reaches Queued_Not_Completed; host receipts prove completion.

## Post deployment
An approved alternative operator command is available in the separate protected
runner handoff: `Submit-OscarRequest.py`. It admits alert or device requests
from an authenticated host session into the same durable bridge. The current
command supports existing evidence smoke only, not a new collection. It requires
the explicit pinned device ID and name, stable request ID and existing worker
job. Alert admission verifies Graph record identity and exact device evidence.
Device requests without a case record keep protected receipt and email status.
No new listener, cloud resource, credential or permission is introduced.
The host suite now has 90 checks; ten opening checks remain separate.
This replacement does not make unavailable native portal launch actions work.
Both operator entries passed live adoption on 324 using retained evidence:
publication, both notification submissions, matching local and Blob receipts,
and applicable alert, XDR incident and native Sentinel comments. Device only
correctly posted no comments. Replay of all four entry sources preserved
effect hashes, sent message IDs and comment counts. No collection or deletion.

Verify managed identity connection bindings and the existing, verified workspace
Sentinel Reader assignments; do not add or broaden permissions.
Attach an automation rule only after explicit approval and a successful smoke.
Do not grant automation service permissions or reconfigure unrelated connections.
No workflow is enabled or invoked by this package deployment.

## Verified launch status and remaining gaps
The incident workflow was verified Enabled at 13:44:59 UTC on 4 November 2026.
It retains SmokeMode true and the pinned existing evidence job. This enablement
did not invoke a workflow or dispatch collection. The user's incident selector
now lists `Oscar-Collection-Incident`. Alert and Device remain Disabled.
Native incident launch for the
approved 324 mapping succeeded and durably queued the existing-evidence adoption
request. This proves enqueue only, not end-to-end processing.
The native Defender alert playbook selector showed zero eligible playbooks even
after a temporary adoption-only enable and refresh. No alert run was invoked.
Sentinel Host entity runPlaybook returned 404; the native incident full-details
UI rendered its header but not usable entity controls. Host launch coverage
remains blocked. A Sentinel Host entity is not a native Defender device action.
Downstream incident and manual adoption passed on 324 using existing evidence.
Both notification kinds had one Sent Items match, exact comments were read back
from the XDR incident, its alert and native Sentinel incident, and local and Blob
receipts agreed. Replay preserved completed effects, message IDs and comment
counts. The unified incident showed two matching copies per monitoring job before
and after replay; the alert showed one. No new collection or deletion occurred.
This does not establish native alert or Host entity launch coverage.
Microsoft documents manual alert playbook launch as unsupported in the Defender
portal. Do not request extra permissions as a speculative fix for that boundary.
The current documented entity API version 2025-06-01 also returned HTTP 404 for
the approved Host association, with no new run and the workflow left Disabled.
Use the verified incident surface or manual LR monitoring until another launch
surface is agreed and accepted.
https://learn.microsoft.com/en-us/azure/sentinel/automation/run-playbooks
Do not mark end-to-end delivery passed.

## Fresh collection readiness

The user explicitly approved the unsigned package, unsigned worker and worker
process execution policy bypass for one 324 laboratory collection. This is
applied to a separate protected job configuration, not the shared host
configuration or the native workflow. The protected host submitted the fresh
collection at 13:55:02 UTC on 4 November 2026. MDE reports its RunScript action
Succeeded with the command Completed. That proves worker launch, not completed
collection or results publication. Downstream verification is still running.
This protected host test does not establish a fresh native incident launch.

The shared adoption configuration omitted collector arguments. An initial
attempt failed argument validation before any MDE dispatch and submitted a
failure notification and failure comments. Its receipt is retained. The next
preflight exposed a narrower email character class than the existing worker;
the adapter now accepts the same hyphenated address form, with a regression
test. The current runner suite contains 91 checks. Previous handoff ZIPs
contain the historical 90 check source and are not this revised build.

The device reported Active health but its last seen timestamp was
02:14:33 UTC on 4 November 2026, approximately eleven hours before inspection.
That timestamp alone does not prove Live Response is available or unavailable.
The optional library metadata read returned HTTP 403. No permission was added.
Existing requests were complete and the original evidence hold remained set.
No Government target has been selected or accepted.

Earlier handoff ZIP files remain dated acceptance snapshots. Their recorded
all native workflows Disabled state predates this incident enablement.

## Sources
https://learn.microsoft.com/en-us/connectors/azuresentinel/
https://learn.microsoft.com/en-us/azure/sentinel/automation/authenticate-playbooks-to-sentinel
https://github.com/Azure/Azure-Sentinel/tree/master/Playbooks/AS-Incident-Host-Exposure-Level
https://github.com/Azure/Azure-Sentinel/tree/master/Playbooks/AS-Disable-Microsoft-Entra-ID-User-From-Entity
https://github.com/Azure/Azure-Sentinel/tree/master/Playbooks/Get-GeoFromIPandTagIncident-EmailAlertBasedonGeo

Deployment links below are prepared links only. No commit or push was requested;
the template has not been verified published at these remote URLs.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Collection%2Fazuredeploy.json)
[![Deploy to Azure Gov](https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/1-CONTRIBUTION-GUIDE/images/deploytoazuregov.svg)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Collection%2Fazuredeploy.json)
