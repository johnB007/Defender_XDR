# Oscar Standard retrieval

Local implementation for review. Not production ready. No application, role, secret, endpoint action, evidence upload or actual email was created by this implementation.

One Logic App Standard stateful orchestration coordinates authenticated admission and polls durable Function job state. Azure Functions perform short control transitions and asynchronous streaming transfers from MDE into fixed private Blob storage. There is no external orchestration VM. Archive bytes never enter a Logic App action body.

## Boundaries that remain open

1. Collector launch is outside this package. The default capability is MDE `GetFile` for existing logs and archive parts only. There is no `RunScript`, `PutFile`, scheduled task, collector dispatch or endpoint upload implementation.
2. The previously tested worker uses an endpoint scheduled task. This package does not use or silently reproduce that launch method. It does not establish a supported replacement for endpoint process survival. Fresh collection acceptance remains unproven.
3. An approved external operator or separately authorized collector starts Live Response collection and establishes the pinned job directory and status file. This flow monitors and retrieves that job. Starting the cloud flow does not start collection.
4. Retention migration is blocked. The historical guarded queue does not move automatically when its host is removed. No destructive Blob lifecycle policy is substituted. This package never deletes evidence or releases holds.
5. Results email, Sent Items reconciliation, read only 24 hour result links and configured XDR and Sentinel comments are implemented but disabled pending authorization and live acceptance. Both independent part readbacks must pass before completion effects. Sent Items verifies submission, not recipient delivery. Archive opening remains unverified.
6. Screenshots demonstrated connector and Function capabilities, not this implementation or a reproduced Government workflow. Government endpoints are configuration profiles only. Government authentication, API behavior, large transfer and host availability are untested.

## Inventory

| Path | Purpose |
| :--- | :--- |
| `azuredeploy.json` | Standard and Function host scaffold with enforced Easy Auth settings, existing plans and storage references |
| `hosting.json` | Separate foundation for two plans, new runtime storage and a Key Vault secret. No apps, access grants or evidence changes |
| `azuredeploy.parameters.example.json` | Synthetic placeholders only. Not a deployable environment configuration |
| `standard\Oscar\workflow.json` | The single `Stateful` workflow |
| `standard\host.json` | Standard runtime bundle |
| `standard\connections.json` | Empty connector map. Only built in Request, HTTP and control actions are used |
| `standard\parameters.json` | Reviewed Function origin and token audience from app settings |
| `function\oscar.py` | Admission, manifest validation, durable state transitions, transport streaming and verification |
| `function\azure_adapter.py` | Managed identity, MDE REST, leased Blob journal and fixed evidence destination |
| `function\function_app.py` | HTTP admission and status, queue worker and recovery timer |
| `function\completion.py` | Durable results email, Sent Items reconciliation, temporary Blob links and configured case comment readback |
| `function\host.json` | Two hour Premium execution limit and queue delivery settings |
| `tests` | Synthetic transfer, recovery, identity, SDK boundary and template checks |
| `README.html` | Rendered local companion, ignored from publication |

No existing customer deployment files were changed. The new implementation adapts the trusted patterns from `oscar_azure.py`, `oscar_orchestrator.py`, `Invoke-OscarLR.ps1`, `Retrieve-OscarChunks.py` and `Recover-OscarChunks.py`. It carries forward GZip transport detection, exact original byte verification, recorded side effect intent and preservation on ambiguous outcomes. It does not copy customer identities, evidence manifests, secrets or contact lists.

## Runtime sequence

1. An analyst uses a tenant issued bearer token for the Standard app audience. Existing user and client application identities must be explicitly permitted by Easy Auth. A URL or SAS signature alone is not authorization.
2. Standard sends only `jobId`, `machineId` and `device` to the Function through managed identity. Admission validates exact fields, an approved machine map and a fixed evidence root. The first request durably pins the binding. Identical replay returns the same job. Rebinding that job to another machine or device is refused.
3. Function admission writes the durable job and enqueues its opaque key. HTTP returns `202` without waiting for any archive download. Standard also returns `202` to the caller, then continues its stateful status loop. Analysts can track the Standard run. The Function status API is intentionally restricted to the workflow identity.
4. A queue worker acquires a renewable Blob lease and saves a `GetFile` intent before posting to MDE. Acceptance saves the machine action ID. Pending actions are polled through that same ID. Initial `404` visibility delay is tolerated for 120 seconds. Neither Standard nor the Function automatically retries a `GetFile` POST.
5. The ready manifest is the existing worker `status.json`, because that file includes collection state and retrieval eligibility as well as the original archive metadata. An incomplete but valid status is polled again only after the prior status retrieval succeeded. Each read is a separately journaled effect.
6. After collection is ready, each original archive part is obtained through `GetLiveResponseResultDownloadLink(index=0)`. The Function immediately streams from an exact reviewed MDE result host into staged Blob blocks. It does not decrypt, extract or repack the archive.
7. GZip is decoded only as an MDE transport envelope. Original length and SHA256 must match at EOF before block commit. The committed Blob is then independently read in full and hashed. Only then may the completion adapter issue temporary read only Blob links, submit results mail, reconcile Sent Items and record configured case comments. `Completed` requires all configured effects to pass readback. With completion disabled, the job instead stops at `AwaitingNotificationConfiguration`; it does not claim complete workflow success.
8. Every result remains held. Failure preserves the durable binding, accepted action IDs, original endpoint evidence and any committed Blob evidence. An unfinished block upload is not accepted evidence. Azure may expire uncommitted blocks according to service behavior. No local or cloud cleanup is attempted.

The timer only redelivers due durable jobs to the queue. It is not another Logic App orchestration. Queue duplicates are serialized by the job lease. An interrupted accepted transfer can use the existing action and matching committed Blob. An unresolved POST intent becomes `Uncertain`, not a repeated POST.

## Admission and collector contract

The request contains no endpoint, Blob destination, callback, SAS, collector option or arbitrary local path.

```json
{
  "jobId": "synthetic_job",
  "machineId": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
  "device": "synthetic.example"
}
```

Job identifiers contain 1 to 64 ASCII letters, digits, underscores or hyphens, beginning with a letter or digit. Machine IDs are 40 lowercase hexadecimal characters. Device names are checked against the approved map and stored in lowercase.

The only approved root is `C:\ProgramData\OscarLR`. The external collector must already have established `C:\ProgramData\OscarLR\<jobId>\status.json` before this monitoring request. A missing status file is a retrieval failure, not permission to run a collector or repeat an uncertain action.

A ready status must have matching `jobId` and `device`, `mode` equal to `Real`, `collectionState` equal to `Collected`, integer `exitCode` equal to zero and `lrRetrievalEligible` equal to true. Exactly two artifacts are required, in `.7z.001`, `.7z.002` order with the same archive base, or the approved Oscar vendor format with a shared case, device and collection identity and distinct uppercase 40 character hexadecimal part tokens. Each artifact has `name`, `localPath`, `lengthBytes` and `sha256`. Each local path must exactly match the approved job `collected` directory. Each original part is greater than zero and at most 2,147,483,648 bytes.

The monitored intermediate states are `Requested` and `Running`, matching the existing worker. `Partial`, `Failed`, `TimedOut`, `Cancelled`, unknown states, a failure code or identity mismatch stop retrieval. This manifest contract does not authenticate the collector itself. The endpoint and its approved collection process remain part of the evidence trust boundary.

The core has a six hour job deadline, a two hour accepted action polling bound, a 90 minute download budget and an additional bounded Blob operation budget within a two hour Function invocation. Standard polls every minute with a seven hour and 400 iteration limit. These limits are failure bounds, not a guarantee of successful 2 GB MDE retrieval. Prior large GetFile failures are not solved merely by moving orchestration.

## Identity and infrastructure prerequisites

Nothing in this package creates an app registration, assigns a role, creates a secret or provisions storage, queues or plans.

1. Use existing reviewed Windows Workflow Standard WS1 or larger and Linux Elastic Premium EP1 or larger plans. Consumption is not supported. Premium is required for these long queue transfers. Review platform interruption and scale behavior before enabling.
2. Supply existing host storage through a Key Vault reference, not a literal connection string. Authorize the host identities to read only that existing secret. Review content share networking separately.
3. Precreate private `oscar-jobs` and `oscar-evidence` containers and the `oscar-work` queue. Grant the Function identity only the required scoped read and write operations. Prefer a custom evidence data role without delete permission. Journal lease and update rights are required. Queue processing also requires read, update and delete of queue messages, not deletion of evidence.
4. Function host storage requires its documented identity based host permissions and the separate `hostBlobEndpoint`, `hostQueueEndpoint` and `hostTableEndpoint` settings. Keep host storage in a separate account from evidence so its broad host permissions cannot silently override the evidence scope. Do not apply a broad subscription role to satisfy them.
5. Standard managed identity needs access only to the Function audience. It does not need MDE access, evidence access or mailbox access. Function HTTP Easy Auth allows that exact Standard principal. Application code additionally checks its object ID and tenant ID.
6. MDE calls use the Function managed identity, not an inherited analyst token. Existing analyst rights authorize admission, not service impersonation. The documented application permissions are `Machine.LiveResponse` for `runliveresponse` and `Machine.ReadWrite.All` for the result download link. The latter is broad. Treat its approval and any supported service scope restrictions as explicit blockers. The code only emits `GetFile`, but a code restriction does not reduce a tenant application grant.
7. Completion uses managed identity HTTP to Microsoft Graph. Mail requires separately approved mailbox scoped Exchange application RBAC send and mail body read access for the reviewed sender. Metadata only mail access is insufficient for the implemented body hash reconciliation. Do not replace that scope with tenant wide mail access. Temporary Blob links require separately approved user delegation key authorization. Case comments require the applicable reviewed Graph security and Sentinel permissions. No such grants are created here.
8. Disable HTTP body, token, signed URL and SDK wire logging. Do not enable Application Insights dependency URL capture or request body collection without an explicit sanitization review. This package does not enable Application Insights and stores neither MDE signed links nor bearer tokens in its journal.

The ARM template is an infrastructure scaffold, not a code deployment bundle. It intentionally leaves `Workflows.Oscar.FlowState`, `AzureWebJobs.worker.Disabled` and `AzureWebJobs.recovery.Disabled` disabled. Code packaging, dependencies, networking, private storage setup, identities and provider validation are separate approved work. A template validation result does not enable anything.

### New hosting foundation

`hosting.json` prepares a Windows WS1 plan and a Linux EP1 plan, each capped at
one worker, plus a separate runtime storage account and RBAC protected Key Vault.
The runtime connection string is computed inside ARM and saved only as a vault
secret. No key is returned in deployment outputs. Only the new runtime account
has shared key access enabled. The template does not reference or change an
existing evidence account. Standard on a Workflow Service Plan still requires
storage key access for Azure Files, even when other storage operations use
managed identity. This is not permission to enable keys on evidence storage.

The foundation creates no applications, registrations, role assignments,
containers for evidence, collector actions or notification effects. Apply only
after approval of runtime credentials, access and cost. It is not a substitute
for deploying and authenticating the two applications through `azuredeploy.json`.
Public service endpoints still enforce storage authorization and vault RBAC;
this is not a private endpoint network deployment.

East US retail rates checked November 5, 2026 estimate one WS1 at USD 0.24975
per hour and one EP1 at USD 0.21605 per hour. Together this is about USD 340.03
for 730 hours, excluding storage, Key Vault operations, traffic and any applicable
connector charges. These are public retail estimates, not the subscription
contract price or a spending cap. Plans incur charges even with workflows
disabled. An approval to stop apps does not authorize deleting their plans.

Provider validation on November 5, 2026 rejected both East US and East US 2:
`InternalSubscriptionIsOverQuotaForSku`, WS1 limit 0 and EP1 limit 0, each
requiring at least 1. No foundation resource was deployed. Capacity and
scoped runtime access approval must be resolved before deployment.

Further checks found West US 2 and West US 3 pass provider validation.
West US 2 is the proposed target. Its change preview proposed only the
five foundation resource creates, with no modifications or deletions of
existing resources. Regional availability is not deployment or runtime
acceptance. Its checked retail base compute is USD 0.43985 per hour, about
USD 321.09 for 730 hours, before storage, Key Vault operations and traffic.
Foundation credential approval and later scoped application access remain
pending; no hosting resource or runtime credential has been created.

The preceding preparation status is superseded by the approved foundation
deployment on November 5, 2026. Both plans are now Ready in West US 2 and
incur charges. Runtime storage, vault and secret metadata were read back.
Inherited governance modified the new account to disable shared key access
and public network access. The planned Standard Azure Files configuration
cannot use that account as configured. No policy was overridden and no
application, role assignment, evidence retrieval or email was activated.
The deployed foundation is not a working workflow or a completed smoke test.

For later approved packaging, `standard` is one Standard project root and `function` is a separate Python Function project root. Build dependencies from `function\requirements.txt` using the approved feed and Python 3.12. Exclude `.packages`, `.build`, tests, customer files and local settings from deployment packages. No packaging or deployment command is executed by the test suite.

## Easy Auth acceptance gate

The Python HTTP trigger uses `ANONYMOUS` at the Functions key layer deliberately. Easy Auth is the bearer token enforcement boundary, followed by the exact principal check in application code. The key layer is not a security claim. Never expose this host with Easy Auth disabled or an excluded request path.

Before any authorized runtime test, keep queue and timer processing disabled and use a synthetic job. That permits admission testing without executing LR. Verify deployed settings directly. Do not infer enforcement from the ARM file, a local mocked principal, the portal sign in state or a successful positive call.

| Runtime check | Required result |
| :--- | :--- |
| Correct analyst tenant, audience, allowed client app and allowed user | Standard request admitted, Function returns `202`, exactly one pinned journal record |
| Identical authorized replay | Same job key, no rebinding and no duplicate MDE effect |
| No token, including a callback URL containing a SAS signature | `401` or `403`, no workflow run that reaches admission |
| Wrong tenant, expired token or wrong audience | Rejected before admission |
| Correct tenant but unlisted analyst or client application | Rejected before admission |
| Direct Function call by analyst rather than Standard identity | Rejected, even if the analyst may invoke Standard |
| Spoofed `x-ms-client-principal` with no valid bearer token | Rejected by Easy Auth |
| Extra request fields, arbitrary destination or machine outside the approved map | Rejected, no new journal or queue work |
| Same job with another machine or device | Rejected, original binding unchanged |
| Unauthorized calls to SCM, alternate hostnames and any proxy route | Cannot bypass the authenticated application boundary |

Easy Auth callback invocation behavior, including the absence of a SAS authentication bypass, must be verified on the actual Standard host. No public APIM or alternate route is added here. Network restrictions and separate SCM deployment controls remain review items.

Only after these tests pass and separate LR authorization is granted may queue processing be enabled for an approved pinned job. Synthetic local tests below do not replace this runtime gate.

## Cloud configuration

All service locations are reviewed deployment settings. Callers cannot supply URLs.

| Profile | MDE API origin | Storage endpoint suffix |
| :--- | :--- | :--- |
| `AzureCloud` | `https://api.securitycenter.microsoft.com` | `core.windows.net` |
| `AzureUSGovernment` for GCC High | `https://api-gov.securitycenter.microsoft.us` | `core.usgovcloudapi.net` |
| `AzureUSGovernmentDoD` | `https://api-gov.securitycenter.microsoft.us` | `core.usgovcloudapi.net` |

GCC has a distinct documented API at `https://api-gcc.securitycenter.microsoft.us` and uses the commercial sign in authority. It is not configured by these profiles. Do not map GCC to GCC High by changing a hostname alone.

For Government, explicitly review `authorityHost`, MDE token scope, app audiences, storage token audience, all storage service endpoints, exact Function origin and exact observed MDE result hosts. Settings reject an empty result host list, other ports, redirects, credentials in URLs and destinations outside the reviewed host list. They do not prove sovereign cloud feature parity or runtime identity configuration. The example parameters are commercial and synthetic only.

## Durability and reconciliation

Completion remains disabled in the scaffold. After separately approved scope validation, configure `OSCAR_COMPLETION_ENABLED=true`, `OSCAR_MAILBOX_ID`, `OSCAR_RECIPIENTS` as a JSON address array, and optional `OSCAR_CASE_TARGETS` as an object with `alert`, `incident` and `sentinel` identifiers. When case targets are configured, `OSCAR_CASE_MACHINE_ID` must match the admitted machine. These reviewed settings are pinned into the durable job before effects; changing them mid job fails closed. They are never supplied by an endpoint callback or request.

The adapter records a mail intent before submission and reconciles the exact correlation subject, recipients and both hashes in Sent Items. An uncertain mail POST is never repeated automatically. Configured case comments run after that readback, with deterministic Sentinel IDs and exact Graph comment readback. An uncertain comment stops for operator reconciliation rather than silently reposting. Mail and comments report submission or record readback, not recipient delivery. No collection started email is emitted because this package does not dispatch collection. Existing historical mail or comments from another implementation are not automatically adopted unless their exact new correlation contract matches.

The journal is private Blob JSON, updated under a renewable 60 second lease. The accepted action ID and pinned path survive queue delivery and Function process loss. The recovery timer republishes due jobs once a minute. Read errors `429`, `500`, `502`, `503` and `504` have bounded persisted backoff. Other accepted action uncertainty stops the job. There are no automatic HTTP retries for MDE POST or per file Logic App POST.

Existing evidence is never overwritten. Matching identity, original length and hash metadata still require a fresh full Blob readback. Conflicting metadata or readback bytes fail. The `hold=true` metadata and journal flag are application holds, not an Azure legal hold or immutability policy.

For `Uncertain`, retain the journal, queue poison messages and original evidence. An approved operator must independently reconcile the exact accepted machine action, machine ID, command and pinned file path. Do not clear the effect, create another job as a retry shortcut or rerun collection. This package has no automatic uncertainty reset or repair endpoint. A signed result link may be refreshed through the same action ID without another `GetFile` POST.

This bounded version records the current durable effect and both verified receipts, not an immutable event history. Retain protected journal storage and enable any separately approved audit or version policy before operational use. The timer scans the journal container and is intended for a small reviewed job set, not unbounded fleet throughput. Poison queue monitoring, failover and restart acceptance require operational tests.

## Retention migration blocker

The historical behavior requires 90 days after verified publication, analyst hash confirmation, no hold, no unresolved job error, unchanged evidence metadata and storage policy checks. Every linked case must also have confirmation and no hold before shared evidence can be removed.

Those deletion and linked ownership controls are not migrated here. There is no confirmation API, hold release API, expiry sweep or storage lifecycle deletion. All new evidence remains held indefinitely. Do not shut down an existing retention owner or claim its queue survives host removal. A separate approved migration must reconcile every source and linked case, preserve existing holds and confirmations, and validate guarded deletion with synthetic evidence before retention can be enabled. Indefinite preservation also requires capacity and records management review.

## Local checks

The current source passes 69 synthetic checks, including streaming 2 GiB with independent readback, original Oscar part token compatibility, completion intent ordering, uncertain mail reconciliation without resubmission, machine bound case targets, the single Standard flow and separation of runtime hosting from evidence storage. No live mail, MDE or storage operations are performed by the tests.

Read only commercial inspection found no App Service plans or web apps in `SOC-Central`. The scaffold therefore has no verified existing hosting target in that resource group. Creating Workflow Standard and Elastic Premium hosting incurs cost and requires a separately approved deployment and access plan. Existing VM and Logic Apps were left unchanged.

Run from the repository root with the approved dependencies available:

```powershell
$base = Join-Path (Get-Location) 'Playbooks\Oscar-Standard'
$env:PYTHONPATH = "$base\.packages;$base\function"
python -m unittest discover -s "$base\tests" -v
```

The synthetic suite covers raw and GZip boundaries, corrupt CRC and truncated envelopes, deadlines, decompression bounds, exact original hash and length, a generated 2 GB stream with independent readback, response closure on staging failure, commit only after EOF validation, conflicting metadata, replay after committed upload, action identity and path binding, initial `404`, bounded read retries, uncertain POST outcomes, duplicate admission, authentication claims and Standard template invariants. It uses no cloud resources, LR, email or endpoint scripts.

Remote ARM template level validation against `SOC-Central` succeeded using synthetic parameters after checking the existing CLI account, tenant, subscription and cloud. It used `--validation-level Template`, so provider deployment feasibility, plan existence, secret resolution, scopes, package loading and workflow runtime schema acceptance are not validated. No account switch, role assignment or deployment occurred.

Full provider ARM validation is still required with reviewed existing resource IDs. The local JSON checks are explicit schema invariants, not a claim that the Standard runtime has loaded this project. The Standard and Function hosts were not created, so the positive and negative runtime checks above remain outstanding.

## Review links

These are conventional template entry links only. The package is local and has not been published. The template does not deploy code and requires reviewed existing resources. Neither link proves Government support or authorizes deployment.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Standard%2Fazuredeploy.json)

[![Deploy to Azure Gov](https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/1-CONTRIBUTION-GUIDE/images/deploytoazuregov.svg)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Standard%2Fazuredeploy.json)

## Official contracts

1. [Run Live Response commands](https://learn.microsoft.com/en-us/defender-endpoint/api/run-live-response).
2. [Get Live Response results](https://learn.microsoft.com/en-us/defender-endpoint/api/get-live-response-result).
3. [Get machine action](https://learn.microsoft.com/en-us/defender-endpoint/api/get-machineaction-object).
4. [Government service endpoints and feature differences](https://learn.microsoft.com/en-us/defender-endpoint/gov).
5. [Standard workflow authentication with Easy Auth](https://learn.microsoft.com/en-us/community/content/secure-integration-workflows-azure-logic-apps-api-management).
6. [App Service authorization and allowed principals](https://learn.microsoft.com/en-us/azure/app-service/configure-authentication-authorization#use-a-built-in-authorization-policy).
7. [Python queue trigger](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-storage-queue-trigger).
8. [Function hosting limits](https://learn.microsoft.com/en-us/azure/azure-functions/functions-scale#timeout).
9. [Standard project structure](https://learn.microsoft.com/en-us/azure/logic-apps/create-single-tenant-workflows-visual-studio-code#review-project-structure).
