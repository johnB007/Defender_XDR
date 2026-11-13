# Oscar authenticated manual entries

Two Consumption Logic Apps provide an alternative manual launch surface for
alert and device requests. They bypass the failing Sentinel entity launcher.
They do not create native Defender device or alert buttons.

## Current scope

The workflow fixes the device, evidence job and alert targets at deployment.
It admits existing results only: `mode` is `adopt` and `smoke` is `true`.
It cannot request a new Oscar collection. Changing this requires separate
authorization, implementation and acceptance.

The alert entry preserves the configured Graph alert, XDR incident and native
Sentinel incident. Device only has no invented case target.
The existing host bridge owns verification, publication, emails, comments and
receipts. HTTP 202 means queued, not finished or delivered.

## Authentication and permissions

The Request trigger requires a signed Entra token matching issuer, audience,
tenant and the explicitly approved operator object ID. SAS authentication is
disabled. No app registration or client secret is needed.
Each workflow uses its own managed identity. Its only assigned new role is
Storage Blob Data Contributor at the existing `oscar-requests` container.
No Graph, Defender, Exchange or Sentinel permissions are added to these entries.
The existing host retains its separately approved processing permissions.

Templates deploy Disabled. Before enabling, verify the existing bridge,
protected configuration and explicit evidence parameters. Use the exact
operator object ID, not a display name. Commercial defaults do not establish
Government acceptance.

## Deployment

Supply every required parameter privately. Validate the template against the
intended subscription and resource group before deploying. Assign the scoped
container role to each created identity and independently read it back.
Verify `sasAuthenticationPolicy.state` is `Disabled` and all four caller claims
are present before enablement. Do not export callback URLs containing signatures.

There are no managed connector connections. Operations use the built in
Request, ParseJson, HTTP and Response actions. HTTP Blob writes use managed
identity, `If-None-Match: *`, and no automatic retry.

## Operator launch

Sign in to Azure CLI as the approved operator. Use the actual workflow ARM ID:

```powershell
.\Invoke-OscarManual.ps1 -WorkflowResourceId '<actual workflow ARM ID>' -RequestId '<new GUID>'
```

The helper defaults to the installed Azure CLI Python on the managed device.
Override `-Python` only with an existing compatible CLI installation.
It verifies that the workflow is enabled and its authentication restrictions
are present, obtains a token and sends only the stable request ID.
No tokens or endpoint URLs are printed.

Keep the request ID. Reusing an admitted ID returns HTTP 409 and never
overwrites its request blob. A failed or uncertain call must be reconciled
against the run and host receipt before trying another ID.
The workflow accepts exactly one string field, `requestId`, with length 36.
Use a GUID. Extra fields and invalid lengths fail before the Blob action.

## Acceptance

Verify anonymous, invalid token and wrong audience calls return HTTP 401 or 403.
Verify extra fields and invalid request IDs return HTTP 400, an authorized
request returns HTTP 202, and the same ID is rejected on replay.
The explicit ParseJson action is required: the Request trigger schema alone
did not reject extra properties in the live test. ParseJson does not support
the JSON schema `pattern` keyword in the tested service, so the input length
and type are enforced there and the Blob path component is URI encoded.
No payload field controls device, collection mode or security targets.

For completion, independently read protected and Blob receipts, Sent Items
matches for both notification kinds, applicable exact case comments and
unchanged durable effects on host replay. Submission is not transport delivery.
Document any preliminary admitted test request rather than hiding it.

The commercial lab acceptance completed on 4 November 2026 using retained
evidence. Both entries produced matching local and Blob receipts and both
notification submissions. Alert comments were read back from Graph alert,
XDR incident and Sentinel incident. Device only produced no case comments.
Replay preserved effects, message IDs and comment counts. The two restricted
manual entries are Enabled. The native incident entry was subsequently enabled
for pinned existing evidence adoption; native Alert and Device remain Disabled.
The delivered operator helper reached both live endpoints and correctly
rejected already admitted request IDs with HTTP 409.

An earlier extra field test was admitted before explicit validation was added.
That preliminary request completed as existing evidence adoption and generated
additional test notifications. It could not dispatch collection. The final
validation now rejects extra fields before admission. No evidence was deleted,
and the original hold remains set. New transport delivery and Government
acceptance are not verified.

## Sources

https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-securing-a-logic-app
https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-workflow-actions-triggers

These are prepared source links. No publication or Government test is claimed.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Manual%2Fazuredeploy.json)
[![Deploy to Azure Gov](https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/1-CONTRIBUTION-GUIDE/images/deploytoazuregov.svg)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Manual%2Fazuredeploy.json)
