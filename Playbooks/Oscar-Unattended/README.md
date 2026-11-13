# Oscar unattended local candidate

Commercial lab preparation only. The generated Consumption workflow remains
Disabled. No deployment, grants, mail, or endpoint actions were performed.
Fresh unattended operation is not proven. The Free integration account option
is unavailable in Azure Government. This candidate is not a Government package.

## Confirmed Consumption deployment blocker

Microsoft documents a maximum of **1,024 code characters per inline action**
in Consumption. The copied decoder and metadata validators exceed this limit.
An integration account does not raise it. This expanded template is therefore
**not deployable as authored**, regardless of passing local JavaScript tests.
The earlier launch slice ARM result does not apply to it.

The generated template records each offending action and code size in top level
metadata. Admission also contains a literal false guard, in addition to Disabled
state, so changing state alone cannot launch the endpoint from this candidate.
`python -B Build-Coordinator.py --check-consumption` reports the exact blocker
and exits 2. That expected failure is not a passed deployment validation.

Resolving this needs a separately designed supported metadata transport or
computation path within approved cost and hosting constraints. No Standard,
Function, host, dynamic code evaluation or undocumented inline limit override
was substituted. Existing local logic and tests are preserved for that decision.

## Implemented control path

1. Restricted Entra Request trigger with SAS disabled and explicit ParseJson schema.
2. Lowercase 32 hex job identity and reviewed configuration admission.
3. Conditional private Blob admission marker using `If-None-Match: *`.
4. Pinned MDE machine read and collector Start with `-TemporaryTask`.
5. Immutable launch action receipt and bounded action polling.
6. Repeated Status RunScript requests, each recorded before bounded polling.
7. Exact host gated metadata download and bounded GZip transcript decoding.
8. Real collection manifest validation, original sequence and common case identity checks.
9. Sequential `Split-OscarJobTransfer.ps1 -JobId <job> -Part N -Remediate` calls.
10. Staging manifest validation, exact chunk coverage and deterministic paths.
11. One sequential GetFile command per chunk, never a full original archive.
12. Existing private copy workflow invocation with only action ID and command index.
13. Pinned copy response and private destination validation, immutable copy receipts.
14. Gated existing Office 365 `/v2/Mail` completion notification.
15. Immutable connector acceptance receipt explicitly recording delivered false and independent original hash verification false.

No host, Function, Standard plan, integration account, role, storage, connection,
or copy workflow change is created by the template. The identity, integration
account, private containers and mail connection must already exist and be approved.

## Safety semantics

All HTTP and mail actions disable retries. Admission is immutable and scoped to
the machine and supplied job identity. A failed or uncertain run never deletes
admission or allocates a replacement job automatically. Distinct authorized job
identities are distinct requests, not business request deduplication.

A lost POST response is `NeedsReconciliation`, not permission to repeat the
launch. Status, staging and GetFile actions also persist their accepted IDs before
polling. Failure to save an action receipt stops the dependent path. Loop failure
guards deliberately fail ParseJson because Terminate cannot be nested in Until
or Foreach. Such failures preserve receipts and prevent final mail. Do not
resubmit individual POST actions through the portal.

Collection and action polls are bounded. Parts and chunks run sequentially.
The metadata decoder is never used for archive bytes. It limits compressed and
decoded wrapper bytes to 1 MiB, the single structured result line to 64 KiB, and
decoder time to three seconds. It validates GZip CRC and strict UTF8, wrapper
exit code, script errors and exactly one structured result. Metadata downloads
request only the first 1 MiB plus one byte; decoder limits remain mandatory if
the source ignores Range.

The generic splitter independently checks protected endpoint state, original
hashes and temporary task absence. The coordinator compares its stage results
to the final collection manifest. Original evidence and partial chunks are
preserved. No retention deletion or cleanup is implemented.

## Integrity and notification labels

The private copy workflow preserves MDE transport bytes. Successful copy, ETags,
stored transport length and endpoint original hashes do not independently verify
decoded original archive bytes. Final mail and durable receipts explicitly state
that independent original hash audit has not occurred. That audit can run
separately after automatic transfer and notification.

The mail connector is parameterized and disabled by default. The parent reported
an independent ARM read proving the existing commercial connector sender identity
and Connected state, and an approved recipient configuration. This local folder
contains no personal mailbox values or mail credentials. Connection authorization
and sender choice must be rechecked before deployment. No Graph Mail.Send grant
is added or required by this API connection preparation.

Connector acceptance is not delivery confirmation, Sent Items reconciliation,
recipient receipt or analyst opening. The final mail points to protected job
receipts; per object incident comments come from the existing copy workflow.
There is no final aggregate incident comment in this coordinator candidate.
SendEmailV2 does not return a message ID. The acceptance receipt intentionally
stores no invented ID. Any later Sent Items audit should use GetEmailsV3
`searchQuery` with this job ID and exact subject, recipient and sender checks,
not `subjectFilter`, which only considers the first 250 messages. A matching
Sent Items record proves sent evidence only. Recipient inbox evidence or message
trace remains separate. No mailbox messages were read by this implementation.

## Build and local tests

`launch-slice.json` is the input baseline, not the current deployable candidate.
Edit `Build-Coordinator.py` and the JavaScript sources, then regenerate
`azuredeploy.json`. The build embeds the sibling decoder owned by the parent.
It performs no network operations.

```powershell
python -B .\Build-Coordinator.py
python -B .\Test-Coordinator.py
node .\Test-OscarTranscript.js
node .\Test-Metadata.js
python -B .\Build-Coordinator.py --check-consumption
```

Tests check the actual generated template, deterministic admission failure
policies, action nesting, metadata contracts, and generated inline code with
synthetic workflowContext objects. These are not a Logic Apps runtime emulator.
The transcript suite includes 300 generated differential GZip fixtures.

The earlier launch slice passed ARM provider validation. That result does not
validate this expanded candidate. Expanded provider validation was not attempted after the documented static
Consumption limit failed. Runtime validation remains outstanding.
See `validation-results.json` for the precise validation scope.

## Configuration and first safe deployment gates

The generated workflow is always Disabled. Missing integration account, copy URL,
source hosts or verified mail configuration rejects admission before launch.
No Free integration account creation was approved. A linked account remains an
explicit unresolved deployment dependency.

Use the exact existing user assigned identity resource ID. Verify existing
permissions first. Any missing grant requires separate approval:

1. MDE machine read and Live Response application authorization for the selected identity.
2. Blob read and write on the private admission container only, with no deletion or account keys.
3. Existing copy workflow caller policy admission for the coordinator identity.
4. Access to the approved existing mail API connection, without changing its sender.

Pin `SourceBlobHosts` to individually verified MDE Blob hosts. An unlisted host
fails closed and requires reconciliation, not wildcard admission or an automatic
deployment. Pin `CopyWorkflowUrl` to the existing Entra protected trigger with no
SAS, and pin `CopyBlobEndpoint` and `CopyContainer` to its actual destination.
All URL and deployment parameters are privileged configuration, not caller inputs.

`CollectorArguments` is a secure deployment parameter. Review exact worker hash,
short lived package reference, case arguments, trust exceptions and deadline.
Full reserved option names are rejected, but this is not a PowerShell command
parser against a malicious deployment author using abbreviations. Never expose
these arguments to untrusted callers or store reusable package credentials.

Before any collection, validate provider acceptance of inline code dependencies,
empty integration account handling, schema gates, nested loops and mail connector
schema. Then perform bounded runtime tests with exact approvals, including
negative authentication, replay rejection, GZip metadata processing, source
host gates, copy responses, mail acceptance and delivery evidence. LR action
visibility delay and transient reads currently fail closed without automatic
recovery. HTTP redirect behavior and secured run history access also need runtime
verification. Do not infer completion from ARM validation alone.

## Connectors

Request, HTTP managed identity, inline JavaScript with linked integration account,
and existing Office 365 API connection. The existing private copy workflow owns
copy and per object incident comment operations.

## Deployment references

Publish references only. No commit or publication occurred, so remote links are
not proof that this local candidate exists on main. Do not deploy from these links.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Unattended%2Fazuredeploy.json)
[![Deploy to Azure Gov](https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/1-CONTRIBUTION-GUIDE/images/deploytoazuregov.svg)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Unattended%2Fazuredeploy.json)

The Government reference is conventional layout only. This candidate uses
commercial endpoints and the Free integration account option is not available
in Government. Government preparation and validation are separate work.

## Official grounding

1. [Run Live Response](https://learn.microsoft.com/en-us/defender-endpoint/api/run-live-response).
2. [Put Blob](https://learn.microsoft.com/en-us/rest/api/storageservices/put-blob).
3. [Inline JavaScript and integration account prerequisites](https://learn.microsoft.com/en-us/azure/logic-apps/add-run-javascript).
4. [Office 365 Outlook connector](https://learn.microsoft.com/en-us/connectors/office365/).
