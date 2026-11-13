# Oscar lab deployment plan

## Fresh unattended launch proof

Status: Validated.

The status above records deployment validation, not end to end proof. The
approved fresh proof remains incomplete after a terminal MDE GetFile failure.

Approved execution progress: Generic splitter published with its exact
1124759AFCC28FC43524082487FCEBEE3F448A4DFADDC9DE1EB7876D2DD5AC71
SHA256 verified through a separate library read. Oscar-Notify deployment
succeeded Enabled after correcting unsupported secureData output settings
for ParseJson and Response and removing Request concurrency incompatible
with synchronous Response. Provider validation had not caught these runtime
deployment restrictions. Independent live readback confirmed exact definition,
operator caller claims, SAS Disabled, fixed recipient and existing connector.

The approved workstation proof has now admitted exactly one fresh job:
9cb6e7877e2148928d893b3b925a5dfd. Its MDE launch was accepted as action
19633d93-c6b2-4e58-88dd-aee205d2e99d. The single admission marker and execution
lock are retained in protected session state. Live endpoint evidence confirms
collection completed with exit code zero, no partial files, and the temporary
task absent. Two original files total 2,321,804,772 bytes.

Initially, three of 18 expected transport chunks were copied to private Blob.
Independent decoded readback verified their hashes, totaling 402,653,184 bytes.
The next GetFile batch succeeded, but returned the exact source host
ssus1eastprod9.blob.core.windows.net, which is not in the pinned 17 host list.
The driver stopped before copying that batch. The three existing Blob runs
have since been independently confirmed Succeeded. No full reconstruction or
original hash verification, final incident readback, or notification send has
been verified.

The user approved adding only the exact newly observed host and continuing the
same job. The guarded update added ssus1eastprod9.blob.core.windows.net to the
existing SourceBlobHosts parameter and protected workstation config. Provider
validation passed; the deployment preview contained exactly one Modify to that
parameter and one host addition. Deployment succeeded, live readback matched,
and existing identity and roles were unchanged. Read only driver readiness
passed.

Six of 18 chunks are now independently verified in private Blob, totaling
805,306,368 bytes. The next GetFile action
947982da-86d6-4c5f-9794-73668a07a615 failed all three commands. MDE returned no
command error details and errorHResult zero. The machine is marked Active, but
its last MDE check in was 2026-11-06 06:47:44 UTC, about ten hours before the
action failure. This does not prove it was offline. The same job is stopped at
the terminal action failure. No new endpoint action has been sent since then.
Full original hashes, final incident readback and email acceptance remain
pending. No new job or collection was started.
Government remains untested.

A fresh read only check at 2026-11-06 17:03:34 UTC confirmed that 324 still had
not checked in again. Its lastSeen remained 2026-11-06 06:47:44.0819134 UTC.
No active action or newer action exists. The three failed paths are chunks
006 through 008 of part 001. The recovery helper now requires the existing action
to be terminal Failed with every GetFile command failed, confirms the exact
device check in is no older than 15 minutes, and allows one replacement action
ID only. It stops on partial failure, stale check in, uncertain writes, or a
failed replacement. This local guard has not been used against the live
endpoint. It does not complete the smoke test.

Update 2026-11-06 19:00 UTC: the guard was used once. Replacement action
14d7968b-7ee8-42fe-887f-d7e10f67e045 (chunks 006 through 008, sent 17:47 UTC)
also failed terminally at 18:22 UTC after about 34 minutes with no error
details. The allowance is consumed and the job remains NeedsReconciliation with
6 of 18 chunks verified. A read only Arc check found the chunk files intact,
Sense and WpnService running, no blocking notification policy and TCP 443
reachable. The Wi-Fi link reports 11 Mbps, so upload throughput is the leading
unproven hypothesis. No further Live Response action will be sent without a new
approved design. Job 1e63d1b99bbd49dfa1cc72d6d8082358 remains the verified
full chain evidence.

Update 2026-11-06 20:10 UTC: a single chunk test (chunk 006 alone, action
be241ad5-39b2-443e-aff3-f0d77cb4b0ef, sent 18:56 UTC) also failed terminally at
19:30 UTC, so batching is not the cause. Read only Arc probes show the Wi-Fi
adapter (the only adapter with a gateway) cannot complete a 2 MB to 5 MB upload
to a public endpoint, and the wired Surface Ethernet Adapter #2 has only a link
local address with no DHCP or internet. The cause is the device network path.
Blocked until 324 is moved to a working network. No further action will be sent
before an upload test succeeds. No device setting was changed.

Approval record: The user explicitly approved all three listed operations:
publish the generic splitter, deploy and enable Oscar-Notify using the existing
connection and fixed recipient, and perform one fresh commercial collection on
324 with automatic private transfer, incident update and email submission.
This is the separate endpoint execution exception for this one new proof job.
No new identity, permission grant, hosting plan or unrelated operation is included.
The user also approved admission of the one exact source host reported by MDE,
and the guarded update is complete. No approval is currently pending. The same
job remains stopped at the terminal GetFile failure. Ensure 324 is powered on,
awake, network connected and checking in with Defender before the next bounded
GetFile action. Keep the operator workstation awake and connected. Do not
relaunch collection or repost the failed action. Microsoft also recommends
checking that WpnService is enabled and policy permits WNS connectivity; inspect
with endpoint support and do not change settings blindly:
https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-live-response.

Current recipe: AZCLI with authored ARM JSON, existing SOC-Central and East US.
### Section 7: Validation Proof for approved Oscar-Notify

Current CLI account read matches subscription 882d9ca8-f61e-4cc8-a081-dc01aab06b8a,
tenant c21bfd6b-2e20-4eaf-b213-ebb26437a013 and approved lab operator.
Azure CLI deployment group validate returned Succeeded with WorkflowState
Enabled and no error. Deployment group what-if returned Succeeded and exactly
one nonignored Create for Oscar-Notify, no Modify or Delete. Ten Test-Notify.py
contract tests passed. Template includes only one workflow, no identity, role
or connection resource. It reuses the authenticated existing office365-1.
JSON provider validation is the build check; no Bicep or container is involved.
No deployment has occurred at this validation step.

All validation checks pass:
1. Core validation: verify CLI, authenticated tenant and principal, parse ARM
   JSON, run provider validation for Enabled Oscar-Notify, and inspect an
   incremental preview allowing only that workflow creation.
   The shared recipe helper assumes Bicep; Bicep compilation and Docker are
   not applicable to this existing authored ARM template. Do not generate
   replacement infrastructure solely to satisfy that assumption.
2. Docker build: not applicable, no container.
3. Azure Policy validation: provider validation and preview must show no
   policy error, permission failure or unapproved resource change.
4. Run ten notification contract checks and preserve no identity or grant
   resources, SAS disabled and operator caller pin.

Preparation outcome: Implement an unattended workstation proof using existing components.
The first feasibility review identified failure boundaries, not a reason
to abandon the normal successful path. No new launch has been admitted.

The expanded Consumption candidate cannot be deployed as designed.
Microsoft documents a maximum of 1,024 code characters per inline action.
The bounded decoder and three other actions exceed that limit. Creating
a Free integration account would not remove it. The candidate must remain
Disabled with admission inhibited; prior provider acceptance applied only
to the smaller admission and launch slice, not the expanded implementation.
Do not treat passing local policy tests as provider or runtime acceptance.

The Free integration account route question returned user unavailable and
did not establish a selection. No integration account or new runtime was
created. Do not silently restore the rejected VM, Standard plan or Function.
A single unattended workstation process using the existing working API and
copy helpers is a possible distinct proof route, but it would not be a
deployed cloud collection entry. Its scope and any fresh endpoint execution
must be explicit before proceeding.

Following the user's renewed instruction to implement autonomously, prepare
the workstation route rather than continue expanding the unsupported cloud
coordinator. This is a local implementation decision, not approval to run a
fresh endpoint collection. The workstation must remain awake, authenticated
and connected during the proof. Report that dependency explicitly.

Prepare a separate minimal Oscar-Notify Consumption workflow for the verified
existing Office 365 connection. It uses no inline code, new identity, role
grant, integration account or compute plan. Its Request trigger is restricted
to the approved operator, SAS authentication is disabled, recipient is fixed
by deployment parameters and state defaults to Disabled. Only bounded job
metadata enters the request. The workstation records an immutable attempt
before notification and never retries a POST automatically. Connector success
is acceptance only, not delivered mail. No deployment or send is authorized
by this preparation decision.

Oscar-Notify now passes ten local contract checks and ARM provider validation
in SOC-Central with the existing office365-1 connection and Disabled state.
The validation created no workflow, grant or connection and sent no email.
An incremental preview confirmed that only Oscar-Notify would be created;
no existing workflow, role, connection or storage resource would change.
The workstation driver is now implemented in customer Deployment as
Invoke-OscarWorkstation.py and oscar_workstation.py. All 27 deterministic
tests passed with network sockets blocked on both the default and Azure CLI
Python interpreters. Parent reran the Azure CLI interpreter suite and verified
the entry point. The path covers temporary task launch, bounded status reads,
generic staging, sequential GetFile batches of at most three chunks, exact
source host admission, private copies, independent decoded chunk and original
hash checks, final incident comment readback and notification acceptance.

The default only prepares a new local receipt. Execution requires the exact
prepared job and a separate approval reference. Every write is journaled as
Attempting before dispatch; uncertain writes stop for reconciliation and are
never automatically retried. Missing notification or an unpublished splitter
stops readiness before collection. No previous completed receipt is imported
or modified. Fresh execution remains separately gated.

Remaining prerequisites are publishing the generic splitter with library hash
readback, deploying and enabling Oscar-Notify after explicit permission,
populating protected live configuration and passing read only readiness,
then obtaining one new job bound endpoint execution exception. The deployment
question returned user unavailable, not approval. No new collection, mail,
cloud write or grant occurred.

The generic Split-OscarJobTransfer.ps1 candidate now stages a new job from
its protected manifest instead of using names and hashes from the previous
run. It requires real completed collection and temporary task absence,
verifies originals, and preserves bounded transport chunks and partial files.
Static validation and isolated PowerShell helper checks passed. It remains
local, unpublished and unexecuted. Consumption coordinator implementation
is not deployable in its current form; neither local component proves the new launch.

The local Playbooks\Oscar-Unattended template now implements restricted
admission, an immutable private Blob reservation, a single temporary task
launch, durable action receipt, bounded launch polling and a status request.
The expanded reference remains Disabled with admission explicitly inhibited.
Twenty two coordinator policy checks, 357 decoder checks and 41 metadata
checks passed locally. The earlier smaller launch slice passed ARM provider
validation; that result does not apply to the expanded overlimit reference.

Official inline JavaScript prerequisites require a linked integration account
for Consumption. Read only discovery found none in SOC-Central. A Free account
can support exploratory commercial lab work but has usage limits and no SLA.
Microsoft documents that the Free tier is unavailable in Azure Government.
Do not silently introduce a paid integration account or claim that a commercial
Free dependency is a production Government design. The decoder,
transfer orchestration, caller authorization and correlated mail path must
not be treated as deployed or accepted.

The bounded metadata decoder is now implemented locally in
Decode-OscarTranscript.js. It handles plain wrappers and binary envelopes,
strict Base64 and UTF8, stored, fixed and dynamic DEFLATE blocks, GZip
checksums, a decoded size cap and exactly one structured result line.
All 357 local checks passed, including 300 generated zlib comparison cases.
It also matched an independently parsed retained successful staging
transcript. That particular live read returned plain JSON, so it is not
proof of real GZip ingestion by Consumption. No new LR command was issued.

The generic splitter now has 43 passing isolated PowerShell checks,
including synthetic in memory ACL admission. Chunk readback uses the same
bounded streaming verifier as the original range. Static LR validation
remains READY. Neither the splitter nor decoder has a new endpoint or
Consumption runtime acceptance result.

The mail connector identity gate has advanced. ARM authenticatedUser on
the existing office365-1 connection matches the approved operator principal
and tenant, and its advertised read only connection test returned HTTP 200.
The session oscar-mail-connection-audit.json preserves the sanitized evidence.
This proves connection identity and current health, not a sent message or
fresh job delivery. No mail or permissions operation was performed.

References:
https://learn.microsoft.com/azure/logic-apps/add-run-javascript#prerequisites
https://learn.microsoft.com/azure/logic-apps/logic-apps-limits-and-config#integration-account-limits

Implementation contract: dispatch each new job at most once; stop an
uncertain POST for reconciliation instead of blindly resending. This is
an explicit safe failure state, not a promise of universal exactly once
recovery. A fresh happy path run can still demonstrate unattended success.
Independent decoded byte verification may be a separate acceptance audit
after automatic cloud collection, transfer and notification complete.
Do not label automatic copy status as original hash verification.

The user explicitly requested a fresh unattended launch after the completed
recovered run. The old queue requires its Windows host and is not an
available host free collection coordinator. The launch route question
returned user unavailable, not a selected choice. Continue safe local
preparation of alternatives consistent with the earlier cost constraints;
do not treat that unanswered question as approval
for an unreviewed deployment, new permission grant or collection execution.

The original cloud acceptance contract requires one new job identity, no
manual recovery or local runner dependency after admission, temporary endpoint task cleanup, all
chunks copied to private storage, independent original byte verification,
final incident delivery and email delivery evidence for that same job.
Older receipts do not satisfy these checks. Preserve all prior evidence.
Any required identity, mailbox or access change must be described with
its exact scope before applying it. No VM, Standard plan or Function.

The workstation alternative intentionally changes the execution owner,
not the evidence checks. It requires the workstation for the entire run and
must not be represented as meeting the original cloud availability contract.

The initial read only integration review confirmed that the current operator Graph
token lacks Mail.Send, Mail.Send.Shared and the inspected mail reading
scopes. The old Graph sender requires VM IMDS and the former host config,
which is absent here. An existing Office 365 connection is referenced by
the old Mock template. The later ARM audit above establishes its authenticated
identity, but no standalone verified completion path exists. Do not send through the Mock
workflow or widen operator Graph scopes just to report email success.
The fresh completed receipt contains incident delivery, not a mail receipt.

The integration review also identified two runtime design gates:

1. MDE launch does not expose a documented idempotency key. A persisted
   admission followed by a lost POST response must stop for reconciliation,
   not redispatch. Existing endpoint directory reservation can reject a
   partially initialized job. Do not promise automatic exactly once
   recovery from every failure. An at most once policy is a possible safe
   design, not an accepted delivery guarantee.
2. The demonstrated original byte verifier is the local streaming Python
   implementation. Consumption inline JavaScript is limited to five seconds
   and 50 MB and is not a demonstrated 128 MiB transport verifier.
   A copy status or matching transport length cannot replace decoded
   original SHA256. Verification execution ownership remains unresolved.

These are deployment design gates, not evidence that a fresh unattended
happy path is impossible. The previous commercial run remains accepted.
No new launch occurred while the route question was unanswered.

The authored Oscar-Decision.html and Deployment Oscar-Handoff.html were
updated with the actual acceptance matrix and historical host boundaries.
Local Edge checks passed for all ten report tabs, theme controls, desktop
and mobile width, print and reduced motion. The initial browser check
required selecting the existing Edge installation because the default
Playwright browser binary was absent; no browser was downloaded.

## Fresh automated collection request

Status: Fresh commercial lab collection and delivery verified.

### Final fresh run acceptance

The approved local run completed at 2026-11-05T21:38:13Z
(4:38 PM Eastern). Receipt phase is VerifiedCompleteViaChunks.
All 18 private transport chunks were copied, independently decoded and
matched to their staged lengths and SHA256 values. Both original archive
hashes matched after concatenation. The final incident comment was posted
and read back: `fe86f397-fdf2-4b15-9417-f1eb4b0ce6a0`.
The temporary endpoint task was confirmed absent after collection.

At 2026-11-06T01:17:50Z, an independent live audit rechecked all 18
successful workflow runs and all 18 private Blob objects, successful
copy status and exact stored transport lengths. The aggregate incident
comment still contained every object URI and both original names and hashes.
Workflow definition, caller controls, Enabled state, tags and identity
matched the retained baseline.

The actual analyst restore helper then downloaded all private objects and
saved both original archive parts to session files Oscar-Verified-Restore.
A separate disk read independently confirmed both lengths and SHA256:
2,294,933,062 original bytes total. Final proof is in session files
oscar-fresh-final-live-audit.json; the canonical transport manifest is
oscar-fresh-run.json. Original endpoint evidence remains preserved.

This proves collection, temporary task removal, retained chunk retrieval,
private Blob transfer, exact original byte recovery and incident delivery
for this approved commercial lab run. It does not prove Government
compatibility, decrypted archive content completeness, access by a different
analyst, or a deployed automatic cloud collection entry. The local process
recovered explicit failed attempts before completion; this is not proof
that a fresh production request runs unattended without those recoveries.
No new hosting, role grants, networking changes, commit or push occurred.

### Current source host correction

Status: Deployed. Fresh commercial transfer acceptance verified.

#### Approved continuation on November 5

The user approved continuing required actions to finish this lab test.
Three private chunks are now independently verified. The second retrieved
batch succeeded, but its first copy was rejected by the exact source host
gate in run `08584076961350292547242974497CU11`.
MDE returned ssus1westprod0.blob.core.windows.net,
ssus1westprod1.blob.core.windows.net and
ssus1westprod4.blob.core.windows.net for that batch.

Status of continuation: Completed for this commercial lab run.

The second batch host update deployed successfully. Its three exact host
additions passed provider validation, strict preview and live identity,
caller control, definition, tag and scoped role comparisons.
The failed copy admission was reconciled only after source, copy and
incident comment operations were confirmed Skipped. Three previously
verified chunks and all accepted endpoint action IDs were preserved.
Recovery now performs the validated host checks before each remaining batch.

Before copying each completed batch, the local recovery helper will inspect
only URLs returned by MDE for the pinned successful action and command paths.
It may admit exact HTTPS source hosts in the existing commercial MDE
ssus1 east or west production Blob family. It must reject credentials,
fragments, other domains and nonstandard ports. No wildcard is deployed.

Each required host update uses a workflow only incremental ARM template,
with provider validation and a preview gate allowing only exact array
additions. It preserves live tags, identity, definition, caller controls,
Enabled state and every other workflow parameter. A durable deployment
admission is recorded before execution; uncertain writes stop for
reconciliation. Identity and scoped role readback follow each deployment.
No new hosting, role grants, endpoint collection or networking changes.
Existing attempted copies still require explicit failure reconciliation.
The helper is local acceptance tooling, not a deployed cloud entry.

The first correction deployed successfully with live readback of unchanged
identity, caller controls, definition, tags and scoped roles. Part 1 chunk
zero copied successfully and its decoded bytes and SHA256 were independently
verified. The next copy failed with UnexpectedSource in run
`08584076972237898702654627759CU39`. No collection repeated.

Fresh MDE result reads before 2026-11-05T20:16Z for the same accepted batch
showed command one on ssus1westprodc.blob.core.windows.net and command two
on ssus1westprod5.blob.core.windows.net. Both URLs use HTTPS, default port
and no user information. Extend only the exact host array by these two
observed hosts using the same workflow only deployment and validation
checks below. Preserve the prior successful copy and reconcile only the
known failed attempt after confirming copy and comment actions were skipped.

Both additional exact hosts are now deployed. The incremental deployment
succeeded, with live comparison proving no changes to Enabled state,
definition, caller controls, tags, identity or the two scoped assignments.
The failed second copy was reconciled only after its source read, copy
and incident comment actions were confirmed Skipped. Its failure history
is preserved in the receipt. Recovery resumed with the first verified
private chunk retained. This is not whole collection acceptance.

The first three smaller GetFile commands completed. The existing copy
workflow rejected the first chunk with UnexpectedSource before copying
or posting a comment. Failed run:
`08584076977248744467157142911CU06`.

Within the already approved fresh test, identify only the exact HTTPS
Blob host returned by MDE for that accepted completed command. Add that
observed host to the existing SourceBlobHosts parameter if absent.
Do not use a suffix wildcard, caller supplied URL, new identity grant,
new resource, paid hosting or storage network change.
Use the existing AZCLI recipe, SOC-Central subscription and East US.
Validate and preview the incremental deployment; only the workflow
parameter allowlist may change. Read back the live caller controls,
identity, definition and exact allowlist before resuming the same
completed chunk action. The rejected run produced no successful copy;
reconcile its admission marker explicitly before another copy attempt.

MDE returned the exact HTTPS host ssus1westprod2.blob.core.windows.net
for command zero of action 32424b1e-8a4f-49ed-a40d-1b627a542262,
with no user information or nonstandard port. Added only this hostname
to the private deployment parameter file. Preserve WorkflowState Enabled.

All validation checks pass:

1. Core validation: verify CLI and existing identity, parse the existing
   ARM JSON, run deployment group validate and deployment group what-if.
   The recipe helper assumes Bicep, so its Bicep build step is not
   applicable to this existing authored ARM JSON. Do not convert IaC.
2. Docker build: not applicable to a Consumption workflow parameter change.
3. Azure Policy validation: require ARM validation and preview success.
4. Build verification: run existing structural template and verifier tests.
5. Static role verification: role definitions and assignments unchanged.
6. Require no Create or Delete and only the workflow allowlist modification.

#### Section 7: Validation Proof

Continuation validation on November 5 after 20:33Z:
`OscarSourceHosts.ensure_hosts(..., deploy=False)` completed provider
validation and strict incremental preview for the second batch. The only
change is adding the three exact MDE supplied hosts recorded above.
Ten isolated host boundary, preview, command path and uncertain admission
checks passed. The existing 15 acceptance helper tests passed.
Static role review confirms no role resources in generated templates.
Each later batch must independently pass the same provider validation,
exact preview and concurrent change checks before any deployment.

Second correction validated at 2026-11-05T20:15:57Z with
`deployment group validate` Succeeded and `deployment group what-if`
showing only the two exact host array additions on the existing workflow.
Template `oscar-host-second.template.json` SHA256:
`d77e35b892e595a9f0763efdd3dfe03dc59ca040a77cf302dcccf995c48c4037`.
Existing 13 tests passed again. The generated template contains only the
workflow, retains its live properties and tags and has no role resources.
Static role review remains unchanged. No validation errors remain.

The full existing template validates but its preview includes unresolved
reference expressions on existing role assignments. Do not redeploy roles
for this correction. A generated workflow only ARM template preserves the
live definition, parameters, caller controls, Enabled state, tags and system
identity, changing only the approved SourceBlobHosts array.

Template: session files `oscar-host-only.template.json`.
SHA256: `37f6fe5a3da4f3a907df79a71832c93e8764a67fab819c87708e763310289d90`.

1. CLI account and token checks retain the approved subscription, tenant
   and operator. No account change.
2. `deployment group validate` on the generated template: Succeeded.
3. `deployment group what-if`: exactly one Modify on Oscar-BlobCopy,
   with one array addition at properties.parameters.SourceBlobHosts.value.
   No Create, Delete or other property changes. Existing tags preserved.
4. Existing template and verifier suite: 13 tests passed.
5. Static role review: existing Blob read/write and incident comment
   read/write roles remain scoped to the container and incident.
   The correction template contains no role declarations or assignments.
6. No Docker or Bicep build applies to this authored ARM JSON workflow.
   ARM provider validation passed without policy errors.

### Current fresh collection evidence

The worker completed collection at 2026-11-05T18:59:35Z with exit code zero.
Live Response status action `c3da6ee6-7e71-4a89-b122-8a42e1a0d61f`
reports Collected and temporaryTaskPresent false. The manifest contains
two original archive parts, totaling 2,294,933,062 bytes. Original SHA256:

1. Part 1, 1,992,294,400 bytes:
   `F8A69EC688832376DD821DC221A69D1505C7E32AF75FC1542F032EB024B82B16`.
2. Part 2, 302,638,662 bytes:
   `C1275FE2588209E316F250BE2866C29F2535681742357CD2F0FBC73D15D6DC5A`.

The large GetFile action `e629c6ab-b989-42cc-9d92-272e79725005` failed.
MDE reports command start 19:03:52Z, end 19:28:52Z and no command error
details. The local wait expired before the service published its final
action status. This is not a successful fresh delivery or proof of a new
file size limit.

The same retained collection is being recovered without another collector
launch. New script Split-OscarFreshTransfer.ps1 is pinned to this job,
device, original names, lengths and hashes. It verifies each original
under a read handle that denies writers, stages at most 128 MiB per chunk,
checks chunk digests and preserves originals and partial files.
Seventeen isolated range and boundary checks passed, and the static
Live Response validator reported READY with no analyzer findings.

Staging action `f9084b3e-6cc9-4e67-bf72-ee3051800e68` completed both parts.
It returned 15 chunks for part 1 and 3 chunks for part 2, with both
original hashes verified. Recovery requests three GetFile commands per
action and uses the existing Consumption workflow separately for each
completed object. Private Blob readback must verify each decoded chunk
and both concatenated original hashes before aggregate incident delivery.
No chunk success is being presented as whole collection acceptance.

Restore-OscarFreshResults.py is a local analyst helper for this collection.
It requires the completed receipt and authorized Blob read access, refuses
redirects and overwrites, decodes transport wrapping, restores the exact
two original part names and verifies their original lengths and SHA256.
Its memory only tests passed. It has not been used to save real archives
locally. Original archive passwords are not copied into these records.

On November 5, 2026 the user approved a fresh lab run from Oscar launch
through collection, GetFile, Blob copy and analyst delivery without manual
intervention. The later Oscar request is the active task; do not make
domain controller network changes from the preceding separate message.

Read only preflight confirmed the expected CLI identity, tenant and
subscription. MDE identifies 324-UM-DEFCON30 as onboarded and Active,
with lastSeen 2026-11-05T06:44:56.6964779Z. This does not prove current
Live Response reachability. Existing Invoke-OscarLR.ps1 is in the Live
Response library. No new endpoint command or collection was issued.

The existing launcher registers a bounded SYSTEM scheduled task in
Start-OscarJob. The user initially rejected adding a scheduled task on
324, then requested a task created by Live Response and removed after
completion, followed by "run it as I need to leve for 1 hr".
The old task approval question is withdrawn, not pending.

Added an explicit TemporaryTask Start option to the local collector.
The worker removes only the exact matching job task in its finally block,
with an EndBoundary and DeleteExpiredTaskAfter scheduler fallback.
Existing tasks and evidence files are not deletion targets. Added read only
temporaryTaskPresent status reporting for jobs that opt into this mode.
The user explicitly granted the single run execution exception and requested
continuation on November 5, 2026 at 13:34 Eastern.

Published revision SHA256
`4159AA91DAE26A8885700ED857225B5A8E87BDA9E2908EF091AF2212F15A6D7B`
was independently confirmed in the MDE library before dispatch.
Fresh job: `1e63d1b99bbd49dfa1cc72d6d8082358`.
Launch action: `4f4e2b2c-d0cf-4e03-81e3-bbcb8b862a6c`.
MDE reports Succeeded and Completed; the decoded script result reports
Requested for the expected job and device. This is launch acceptance,
not proof that collection or delivery completed.

The approved acceptance helper is a bounded local process using the
verified operator identity, not an orchestration VM or deployed cloud
collection entry. It saves each attempted POST and accepted action ID
before polling. It does not repeat collection after a downstream failure.
No new paid hosting or domain controller networking changes were made.

Local validation: 20 isolated temporary task checks, 56 fixture checks,
23 package checks and 32 native synthetic checks passed. The Live Response
static validator reported READY with no analyzer findings. Collector SHA256:
`0915FF7702C384C11AA33BD5653ECF4AE5F3E73282830A33A2B87F533ED15BB3`
was the earlier local revision before status readback was added. The new
published revision passed the static validator and 20 temporary task tests.
These checks do not establish endpoint scheduler cleanup or fresh collection
acceptance.

The first launch result read stopped on an unrecognized transcript host,
not a failed endpoint launch. MDE itself returned the exact HTTPS host
automatedirstrprdcus3.blob.core.windows.net. Added only this observed host
to the acceptance helper allowlist, not the Blob workflow archive allowlist.
The transcript contains a wrapper banner before the single JSON result.
Decoded exactly one structured result and resumed the accepted job.
Do not treat the initial local reconciliation failure as a new launch.

Another alternative is collection directly within the Live Response script,
without a scheduled task, service or detached worker. This is not yet
implemented or validated. Microsoft documents a 10 minute RunScript limit
for the API, distinct from the portal run command limit of 30 minutes.
Any automated direct execution must fit inside the API budget, including
staging and output verification. The existing worker cannot simply be
called with a longer lease to avoid that limit. No alternate execution,
new collection or cloud mutation has occurred. Existing verified Blob
transfer deployment and results remain unchanged.

Reference: https://learn.microsoft.com/en-us/defender-endpoint/api/run-live-response

## Consumption direct Blob copy

Status: Deployed. Both existing archive parts copied and independently hash verified.

User approved implementation and deployment on November 5, 2026:
"lets do it and deploy i approve. lets keep this cheap".

Use the established SOC-Central lab subscription and East US location.
Reuse evidence storage dc007backup882d9ca8. Build Consumption orchestration
that obtains an MDE result URL, asks Blob Storage to copy it directly,
polls copy status, and posts the stored object location to the incident.
Do not create a hosting plan, Function, VM, storage account or Key Vault.
Do not change existing workflows, evidence retention, network rules or
endpoint files. Preserve any MDE transport wrapper explicitly.

Validate actual source URL compatibility, destination identity access,
copy status and copied object properties before announcing success.
No endpoint collection, cleanup script or destructive action is included.
Determine required identity grants from live reads before applying them.
Earlier Standard hosting validation does not validate this new scope.

The user subsequently approved the scoped identity permission question:
"I guess use whichever ti will work and is cheaper, but i approve".
This covers the new workflow identity, dedicated container Blob read and
write, and Sentinel incident comment read and write. The documented MDE
result API requires Machine.ReadWrite.All. No endpoint POST is included.

### Consumption implementation and target

Recipe: AZCLI with authored ARM JSON.
Template: Playbooks\Oscar-BlobCopy\azuredeploy.json.
Subscription: 882d9ca8-f61e-4cc8-a081-dc01aab06b8a.
Tenant: c21bfd6b-2e20-4eaf-b213-ebb26437a013.
Existing resource group: SOC-Central, East US.
Existing storage: dc007backup882d9ca8, public network enabled, anonymous
Blob access and shared keys disabled. No management lifecycle policy exists.
Do not alter network or retention settings.

Six resources: one Consumption workflow, one private container, two
custom role definitions and two narrowly scoped role assignments.
Workflow defaults Disabled until the grants are verified. No dedicated
compute, connection resource, account, vault or automatic collection.
MDE application role assignment is a separately verified Graph operation
within the approved identity scope. No credential is created.
The source host ssus1eastprodd.blob.core.windows.net was read from an
actual signed MDE result. A HEAD returned 200 and 342975919 transport bytes
for an existing completed Oscar archive GetFile. No signed URL was logged.

This deployment implements transfer of existing completed GetFile results,
not the entire collector launch. Authenticated analysts use Storage Browser.
No longer lived anonymous or SAS URL is created. Copy preserves transport,
including any GZip wrapper. Original SHA256 is not verified by workflow.
Poll budget: 60 iterations, 20 minutes, with conditional no overwrite PUT.
Only one configured incident can receive comments.

### Consumption preparation verification

All validation checks pass:
1. Core validation: verify CLI and identity, parse authored ARM JSON,
   run 9 boundary tests, validate with the provider and inspect incremental
   preview. The shared Bicep helper cannot compile authored ARM JSON.
   No Bicep compilation applies; equivalent ARM checks run directly.
2. Docker build: not applicable. No containers or application packages.
3. Policy validation: inspect effective assignments and provider validation.
4. Roles: verify least privilege custom roles and exact assignment scopes,
   MDE permission ID and absence of endpoint execution in the definition.

November 5, 2026: 9 template boundary tests passed. No dependencies added.
Existing CLI tenant, subscription and identity were independently read.
Existing storage readback permits the Consumption network path without
policy changes. The new flow uses no VM SKU quota. Nine existing Logic
Apps were observed in the group. Provider validation and incremental
preview remain required. Markdown companions were rendered.

### Section 7: Consumption validation proof

November 5, 2026 at 17:26 UTC. Earlier foundation proof is not applicable.
CLI 2.92.0 and authenticated tenant, subscription and operator were read.
`python -m unittest discover -s Playbooks\Oscar-BlobCopy\tests -q`
passed all 9 tests. No application build, container or Bicep compilation
applies to the authored ARM template.
`az deployment group validate` against the exact template and session
parameter file returned Succeeded with no error.
`az deployment group what-if` returned Succeeded, 6 Creates, 309 Ignores,
0 Modifies and 0 Deletes. No existing workflow or account is changed.
Effective policy assignments were read; provider preflight accepted
the template. The existing destination network readback permits access.
Static role review confirms container Blob read/write without delete
and incident comments read/write without general incident mutation.
The existing incident was independently read and exists.
The deploying operator has subscription Owner and User Access Administrator.
The required MDE service principal and Machine.ReadWrite.All app role were
resolved live. This does not yet verify runtime permission propagation.
SHA256: 43971AA6B3E87F210393998321ABEAE5BC158CEB42FC891714BD2BFE32466ECE.
Live copy, analyst access and Government acceptance remain unverified.

First provider creation rejected ParseJson Secure Outputs, despite ARM
validation success. Custom roles and the private container were created;
the workflow and assignments were not. Corrected ParseJson and Query to
Secure Inputs only, which also suppresses their outputs. Removed the
unnecessary secureData setting on the source host condition. No signed
URL is returned by those actions. Revalidated with 9 passing tests and
provider validation. Container readback has the normal account encryption
scope and no override restriction; these defaults are now explicit to
avoid a spurious preview removal. Retry remains inside the approved scope.
The next provider creation rejected Request concurrency with synchronous
Response actions. Added the required Asynchronous option to both responses.
This also avoids making an operator wait on a long copy HTTP request.

### Consumption deployment and live acceptance

Deployment oscar-blobcopy-20261105-r3 succeeded. The workflow identity is
ec43d5ea-30dd-4d54-8428-1aa2addeeaa5. Independent role reads confirmed
Blob read/write only on oscar-direct-copy and comment read/write only on
the configured existing incident. Graph app role readback confirmed
Machine.ReadWrite.All on the resolved WindowsDefenderATP service principal.
No new credential was created. Enabled only after checking these grants.

Different MDE results use different storage accounts. Source allowlist now
contains only three hosts observed directly from actual MDE result URLs:
ssus1eastprodd.blob.core.windows.net,
ssus1eastprod4.blob.core.windows.net,
ssus1eastprod8.blob.core.windows.net.
Small and large source host rejection runs caused no copy or comment.
Applied the exact observed hosts, not an arbitrary suffix wildcard.

Latest source SHA256:
0FF69AA48D5DAD26D0FEAB0E961D9EFC2C23D95F9B22B1A75FD9AB50CE1DA906.
Provider validation and 13 local tests pass. Deployed definition exactly
matches local JSON. Runtime state is Enabled, Request SAS remains Disabled,
and tenant, audience and operator restrictions were read back.
Missing bearer and wrong audience both returned HTTP 401. Extra input
property failed ParseJson before Get_action or Transfer could execute.

Small result copied 962 bytes. Existing original Oscar archive parts copied
1992902148 and 342975919 transport bytes. Both workflow runs succeeded:
08584077067244258579517371249CU11 and
08584077065665455432259226766CU14. Copies were through Blob service,
not the workflow byte path. Independently read the resulting incident
comments and matched the two stored byte counts and private object URIs.
The source is original successful collection 5b04b8a450fd4467b32a9ab47b780c74,
not fresh collection 42415c77b3eb4815aa7b92a96f85f46f.
No endpoint execution or cleanup was performed.

Actual ARM container readback shows publicAccess None. Rejected Oscar
hosting plans remain absent. Existing storage settings and workflows were
not modified. No new retention rule or analyst permission was granted.

Independent full original hash readback is blocked. The operator's Blob
list returned an explicit data permission failure on the new container.
Owner does not imply Blob data access. Asked for Storage Blob Data Reader
only on this container for the current lab operator; response unavailable.
Do not grant it without user approval, switch to keys, impersonate another
identity, or call the workflow complete as an analyst delivery path.
Verify-OscarCopy.py and its bounded raw/GZip tests are available locally
for the approved readback. Original manifest records 1992294400 bytes,
SHA256 8489A7C528324DFC2D86C217800EEC4FBF0E4F6CD3D33BF5413822BE3B121FC0,
and 342871311 bytes,
SHA256 D0143A39C0DFA98C8165EBDF7C21A65DBB6B9747AD429D53D91F14CAA9E82390.
No full size readback was performed under an unauthorized identity.

### Approved operator readback completed

The user explicitly approved the pending container read access request.
Reverified CLI tenant, subscription, user principal and object ID before
applying Storage Blob Data Reader only on oscar-direct-copy for the lab
operator 22d7d883-ddef-4de6-a250-767979b61954. The assignment ID is
547b8286-7ed5-4ce0-998b-2b32cd1e14d6 and its exact scope was independently
read back. No write, delete, public access or other analyst permission
was added. Earlier blocked statements above describe the prior state.

After initial HTTP 403 during propagation, bounded HEAD checks returned
HTTP 200. Verify-OscarCopy.py read both entire private Blob objects using
the approved operator's storage token. Both are GZip transports.
Decoded original lengths and SHA256 matched the manifest above:
1992294400 bytes for part one and 342871311 bytes for part two.
Transport SHA256 values are
4ddb72148085b07128a3fcaef48d313d68e8e4530c620f713d2be9953f567814 and
b7a6de5ba15a9234d4270fe282ff1086254090c9aeab0422b43b781aeee2bf88.
Readback stored no archive files or tokens locally. Persistent receipts
are in Playbooks\Oscar-BlobCopy\validation-results.json.

Transfer deployment and existing result acceptance are complete.
Fresh collection integration, other analyst identities, Government and
retention migration remain separate scopes. The Logic App itself still
does not perform original archive hash validation.

## Current Standard hosting preparation

Status: Both unused compute plans deleted at user request. Runtime storage and Key Vault retained.

### Compute cleanup

On November 5, 2026 the user explicitly requested deletion of
oscar-transfer-plan and oscar-standard-plan. Immediately before deletion,
the tenant and subscription were verified and both plans had zero sites.
Both scoped plan deletion commands succeeded. An independent plan list
returned neither target. No storage, vault, secret, evidence, existing
Logic App or resource group was deleted. Historical running and monthly
compute cost statements below no longer describe the current resources.
Previously accrued usage remains billable; retained storage and vault
operations may still incur charges.

Scope: hosting foundation only, using the AZCLI recipe and
Playbooks\Oscar-Standard\hosting.json with location=westus2.
User approved on November 5, 2026 after the exact five resources, runtime
shared key credential, Key Vault storage and estimated cost were presented.
This approval does not cover application registrations, role assignments,
MDE actions, evidence access or email. Later runtime access approval remains
separate. Prior pending foundation approval statements below are historical.

### Foundation execution checklist

All validation checks pass:
1. Core validation: verify CLI identity, parse authored ARM JSON, run the
   hosting regression checks, provider validation and incremental preview.
   Bicep compilation does not apply to this authored ARM JSON template.
2. Docker build: not applicable. Foundation contains no container or code.
3. Azure policy: inspect effective assignments and provider validation.
4. Roles: foundation creates no managed identities or role assignments.
   Vault uses RBAC with no access policies. App access is a separate scope.
5. Record validation proof and foundation only status before deployment.

### Section 7: Foundation validation proof

Validated by azure-validate on November 5, 2026 at 16:45 UTC.
`az account show` confirmed the pinned subscription, tenant and administrator.
`python -m unittest discover -s Playbooks\Oscar-Standard\tests -p test_templates.py -q`
passed all 8 source and boundary tests. Prior full suite passed 69 tests.
`az deployment group validate` against hosting.json with location=westus2
returned Succeeded. `az deployment group what-if` returned Succeeded with
exactly five Creates and no Modify or Delete. Effective policy assignments
were read and provider validation found no rejection. Foundation creates no
identities or role assignments. No Bicep, Docker or application build applies.
Source SHA256:
0C48B836905028A5F647B1F087BE4CF73E77F682883A235BAEB2F0713170B14C.
Validation covers hosting foundation only, not application or live acceptance.

### Foundation deployment readback

Deployment oscar-hosting-westus2-20261105 returned Succeeded on November 5,
2026. Independent ARM reads confirmed both plans Ready and Running, capacity 1
and maximumElasticWorkerCount 1; WS1 reserved=false, EP1 reserved=true.
The new storage and vault report Succeeded. Vault RBAC and purge protection
are enabled, and host-storage secret metadata reports enabled. No secret value
was read back or exposed. No vault scoped role assignments were present.

Actual storage does not match the requested runtime requirements:
allowSharedKeyAccess=false and publicNetworkAccess=Disabled. Activity records
confirm inherited MCAPSGovDeployPolicies modify actions, including
StorageAccount_DisableLocalAuth_Modify and StorageAccount_PublicNetwork_Modify.
Do not override policy, create exemptions or assume the stored key is usable.
Preflight success did not establish runtime feasibility. Existing evidence
storage remains unchanged with shared keys and anonymous Blob access disabled.

Both plans now incur charges. Applications and network integration are not
deployed; there are no runtime identities, grants, endpoints or smoke results.
Foundation credentials approval was used only for the exact five resources.
Further work requires a supported governance compliant runtime and network path.
Any policy exception, alternate costly hosting or cleanup requires separate
approval. No quota increase was needed or requested.

### Supported alternative assessment

Official documentation checked after deployment distinguishes the two runtimes.
Azure Functions Premium supports removing Azure Files, using a private Blob
deployment package accessed by managed identity, and identity based host
storage. That is a supported direction for the Function, subject to private
network connectivity, scoped grants, packaging and actual acceptance.
It does not establish support for the Standard workflow on WS1.

The Standard creation guide explicitly states that storage key access cannot
be disabled for Workflow Service Plan hosting, including WS1. Its documented
identity based alternative with keys disabled uses App Service Environment v3.
Private endpoints solve network reachability, not this separate authentication
restriction. Adding private endpoints alone would not unblock WS1.

References:
1. https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations#create-an-app-without-azure-files
2. https://learn.microsoft.com/en-us/azure/logic-apps/create-single-tenant-workflows-azure-portal#set-up-managed-identity-access-to-your-storage-account
3. https://learn.microsoft.com/en-us/azure/logic-apps/deploy-single-tenant-logic-apps-private-storage-account

Do not silently replace Standard with Consumption, provision an ASE, or retry
shared key enablement against governance. The remaining decision is whether
to pursue governance review for the required Standard hosting, price an ASE
alternative, or remove the newly created unused foundation after approval.
The Function only alternative is not the requested single Standard workflow.

On November 5, 2026 the user requested hosting deployment for the replacement
Oscar workflow. Prepare new commercial hosting for SOC-Central in the existing
subscription. Verify live tenant, region, resource availability and cost before
provisioning. Historical Validated and Deployed sections below do not validate
this replacement.

The existing Standard package requires a Windows WS1 plan, Linux EP1 plan,
separate host storage, authenticated application audiences and private evidence
storage. The current scaffold does not create these prerequisites.

Use the Azure CLI recipe for the existing ARM package. Preserve the old working
workflow, evidence, holds, retention owner and all unrelated resources.
Keep the new workflow, queue worker, timer and completion disabled until their
individual acceptance gates pass. Hosting deployment approval is not approval
for MDE actions, mailbox access, case comments, deletion or a collector rerun.

### Replacement hosting preflight proof

November 5, 2026: Azure CLI verified the expected administrator, tenant,
commercial subscription and existing East US resource group. Both WS1 and
Linux EP1 are offered in East US. No existing plan was found in SOC-Central.
Public retail base compute is USD 0.4658 per hour, about USD 340.03 for
730 hours, excluding storage, Key Vault operations and traffic.

The quota CLI returned MissingRegistrationForResourceProvider for
Microsoft.Quota. No provider registration was changed. The Microsoft.Web
regional usage response did not expose a reliable WS1 or EP1 limit.
Actual provider validation of Playbooks\Oscar-Standard\hosting.json then
returned InvalidTemplateDeployment and InternalSubscriptionIsOverQuotaForSku
for both plans: WS1 limit 0, usage 0, required 1; EP1 limit 0, usage 0,
required 1. This is a capacity failure, not a successful deployment or
template only validation.

The local source passed 69 synthetic checks. hosting.json contains only two
plans, a new runtime account, a new RBAC protected vault and its runtime
connection secret. Existing evidence storage was read back with shared
key access and anonymous Blob access disabled. Nothing changed in Azure.

Requests for scoped runtime identity and access approval, and for quota
increase approval, both returned user unavailable. Neither is consent.
No registration, grant, quota request or deployment was submitted.
Do not mark this replacement Validated until quota and access are resolved
and provider validation and a bounded change preview pass.

The user then selected another eastern US region. Provider validation with
location=eastus2 also returned InternalSubscriptionIsOverQuotaForSku for
both plans: WS1 limit 0, usage 0, required 1; EP1 limit 0, usage 0, required 1.
East US 2 does not currently remove the quota blocker. No resource group
location was changed and no resources were deployed.

### Additional US region checks

The user authorized East US 2 quota requests and then requested continued
regional checks until deployable hosting was found. Central US, North Central
US and South Central US each failed WS1 and EP1 preflight with zero limits.
West US failed with a zero Total VMs limit. West US 2 and West US 3 both
passed full provider validation. West US 2 is the proposed target; no change
to the existing resource group location or evidence account is necessary.

West US 2 incremental change preview succeeded and returned exactly five
Create operations: oscar-standard-plan, oscar-transfer-plan,
stoscarrt34yixvodh6ncq, kvoscarrt34yixvodh6ncq and its host-storage secret.
All existing resources were Ignore. No Modify or Delete was proposed.

West US 2 public retail base compute is USD 0.43985 per hour, about
USD 321.09 for 730 hours, excluding storage, Key Vault operations, traffic
and connector charges. No subscription price or budget guarantee is claimed.
The foundation approval question explicitly described the separate runtime
account shared key credential and vault storage. It returned user unavailable,
so no credential, hosting resource, application identity or access was created.

No quota request was submitted. Regional validation found a feasible target
without requiring an increase. Historical statements that all regions are
blocked do not apply to West US 2 or West US 3.

## Current Oscar playbook bridge deployment

Status: Validated.

User approval on November 3, 2026 covers three new disabled Consumption
playbooks for incident, alert, and device entry; private oscar-requests
container; workflow and host Blob Data Contributor on that container only;
host Graph SecurityIncident.ReadWrite.All and SecurityAlert.ReadWrite.All;
and host Microsoft Sentinel Responder on the SOC-Central workspace.
Tenant c21bfd6b-2e20-4eaf-b213-ebb26437a013, subscription
882d9ca8-f61e-4cc8-a081-dc01aab06b8a, existing SOC-Central group and East US.
Recipe: AZCLI and Consumption ARM. New Oscar scoped managed identity
Sentinel connections if required. Preserve all unrelated resources and grants.
Parent owns host bridge and manual LR adoption. This worker will not enable
or invoke workflows, collect, notify, comment, or delete.

Prepare: research documented connector schemas and fail closed 324 targeting,
generate parameterized secure Blob enqueue actions, and validate before deploy.
No new compute, network, or mail permissions. Source location will be the
existing Oscar customer Deployment/Playbook folder plus sanitized publish layout.

### Playbook bridge validation proof

Pending. Historical validation below does not validate this new scope.
Prepared three disabled workflows and three Oscar scoped managed identity
Sentinel connections in Playbooks/Oscar-Collection/azuredeploy.json, mirrored
to customer Deployment/Playbook. Private parameters remain outside repository.
Documented native triggers use /incident-creation, /subscribe and
/entity/Host. Exactly one host must match the pinned device before enqueue.
No dispatch, notification, comment, or trigger enablement is part of deployment.
Workflow Sentinel Reader is required but NOT approved and will not be granted.
Prepared public source hash is recorded in the session build receipt.

All validation checks pass only after:
1. Core validation: verify CLI account, parse ARM JSON and static guards,
   ARM group validate and bounded incremental what-if. Bicep compilation is
   not applicable to authored ARM JSON. The Bicep-specific helper cannot
   compile ARM JSON; run its applicable CLI checks against the actual template.
2. Docker build: not applicable, Consumption managed service with no image.
3. Azure policy: read effective assignments and confirm ARM validation reports
   no policy rejection. No network changes or policy exemptions are approved.
4. Roles: verify exact host principal and Graph app role definitions, narrow
   Blob container scope and Sentinel workspace Responder role before assignments.
5. Source: no secrets or signed URLs, three Disabled states, secure IO, pinned
   host guards, immutable Blob PUT, no dispatch or mail actions.

### Section 7: Playbook bridge validation proof

November 4, 2026 at 01:19 UTC: Azure CLI 2.92.0 and exact tenant,
subscription and administrator verified. Authored ARM JSON parses and
70 static workflow checks passed. ARM group validate against SOC-Central
returned Succeeded with no error. Incremental what-if returned Succeeded:
exactly three new Oscar workflows and three new scoped Sentinel connections,
no modifications or deletes. Effective policy assignments were read and
ARM reported no policy rejection. Docker and Bicep compilation do not apply
to this Consumption ARM JSON package. Preflight of Deploy-OscarPlaybooks.py
verified exact host managed identity, enabled Graph application role IDs,
Blob Contributor and Sentinel Responder definitions and approved scopes.
No live grant or deployment has occurred in this validation phase.
Receipts: oscar-playbook-static-validation.json, oscar-playbook-whatif.json,
oscar-playbook-permission-preflight.json in the coordinating session files.
Source SHA256: 2b7239dbf5b2de7800125bf4e4cb7d37f73b61a2f9bf5000aaffbd7a6790ab8c.
Validation covers disabled deployment only. Sentinel Reader for workflow
identities is deliberately absent pending separate approval; activation and
end to end smoke are not validated.

### Provider correction before bounded retry

The first deployment applied approved host grants and created the private
request container, but workflow creation failed InvalidSecureDataConfiguration:
Compose accepts Secure Inputs only; that setting also hides its outputs.
Corrected per Microsoft Learn security documentation. The revised ARM
hash is 4742eaf1e09b34388e2758662d41b9bcb6edcc6fd11b7efd40ce0177253dc264.
76 static checks passed, ARM validate returned Succeeded, and the second
what-if remained limited to three workflow creates plus three existing
Oscar connection redeploys. No enablement or invocation occurred.
Validation status remains Validated for the corrected disabled deployment.

Final safety refinement: only Microsoft XDR or Microsoft 365 Defender
provider incidents may populate xdr.incidentId; other providers preserve
only the Sentinel ARM origin. Final source SHA256 is
9c4bc38faf2889e6df0cacc82a2709c7c4add2577739f49fbc33b93a7e389272.
77 static checks and final ARM validate passed. Final what-if returned
Succeeded with only six existing Oscar scoped resources marked Deploy.
No new scope, role or runtime action was added.

### Playbook bridge deployed result

Deployment oscar-scoped-entrypoints-20261103 succeeded. Independent ARM
reads confirmed Oscar-Collection-Incident, Oscar-Collection-Alert and
Oscar-Collection-Device remain Disabled, SmokeMode false, each with a
system identity. Their scoped Sentinel connections report Ready and use
managed identity bindings. Data plane creation and properties read verified
private oscar-requests; host and three workflow Blob Contributor assignments
were read back at that container only. Host Graph SecurityIncident.ReadWrite.All,
SecurityAlert.ReadWrite.All and workspace Microsoft Sentinel Responder were
read back. No unrelated assignments were removed or modified.
Safe live IDs, grant IDs and source hashes are in oscar-playbook-deployment.json.
No native trigger, Blob enqueue, host adoption, comment or notification smoke
was run by this worker. Workflow Sentinel Reader is approval gated and absent.
Parent owns bridge readiness, manual LR adoption and subsequent approved smoke.

### Approved native smoke preparation

November 4, 2026 at 01:38 UTC: user separately approved Microsoft Sentinel
Reader for the three exact workflow identities on the SOC-Central workspace.
All three assignments were created and independently read back. No broader
scope was granted. Live workflows remain Disabled, now configured
SmokeMode true and existing evidence job 5b04b8a450fd4467b32a9ab47b780c74.
Source defaults remain SmokeMode false and empty evidence ID.

Fixed optional ID contract: non XDR incident origins omit incidentId rather
than emit an empty value. Exact smoke origin guards reject other incidents
or alerts even if they contain 324. Device smoke also requires exposed MDE ID.
86 static checks and ARM validate passed; provider accepted updated disabled
definitions. Final current source hash is
665cc3b144fa25a5e5a46224aa867097ad1de1ea1c622b6cbdfbe196385b26fa.
Read only native incident association APIs confirmed exactly one Host entity,
133af250-ace2-7118-9556-e4da2b337239, hostname 324-UM-Defcon30 and exact
MdatpDeviceId. Sentinel provider alert ID lacks the MDE da prefix, an explicit
mapping difference to preserve and resolve, not assume away.
No native trigger was enabled or invoked. Waiting for parent HOST READY.
Receipts: oscar-native-smoke-preparation.json, oscar-native-linked-targets.json.

### Real alert namespace guard and launcher readiness

Real alert launch now fails AlertNamespaceUnresolved before enqueue rather
than treating Sentinel ProviderAlertId as a Graph alerts_v2 identifier.
No provider prefix inference is used for real requests. Exact approved
native alert adoption smoke remains selectable, subject to host Graph target
verification. An authoritative host resolver with an explicitly extended
contract is required for real alert launches, or use the incident entry point.
87 static checks and ARM validation passed. Updated definitions were installed
Disabled with live smoke adoption parameters preserved. Current source hash:
53361cc5d8b1885ddc5d0e8446a5e5aebd1c9606aab35414283756cf38589cd2.

Read only verified preexisting Azure Security Insights service principal
3d9b0f91-4017-4346-8cd0-b671581265f3 already has Microsoft Sentinel
Automation Contributor at SOC-Central RG. No additional launcher grant
was created. Incident and entity native runPlaybook APIs are documented.
Standalone alert launch REST API is not established; portal native alert
action is documented and must not be replaced by a fabricated Request.
Host Graph token propagation remains blocked per parent. No enablement,
invocation, collection, mail or comments by this worker.

### Actual native incident smoke and entity blocker

After HOST READY receipt at 2026-11-04T01:41:43Z, enabled only Incident
and Device with SmokeMode true and existing evidence adoption. The native
incident runPlaybook request was accepted and workflow run
08584078502947318528926094958CU64 Succeeded. Put_Request_Blob returned
Created and Queued_Not_Completed succeeded. This proves native incident
enqueue, not host processing or notifications. Blob name:
requests/08584078502947318528926094958CU64.json.
Derived monitoring candidate 2b6227f0092afd5d112756fcefa0903a requires host
verification against the actual envelope; administrator Blob GET returned
403 AuthorizationPermissionMismatch. No access grant was added to bypass it.

Native Host entity runPlaybook returned 404 NotFound, including one bounded
corrected lowercase entities route attempt. No entity workflow run appeared.
Alert remained Disabled and was not invoked. Incident and Device were returned
to Disabled after the bounded smoke, preserving live adoption settings.
No new collection or direct mail/comment/deletion action occurred.
Safe run/action receipt: oscar-native-smoke-invocation.json.

### Extended real alert resolver envelope

Parent supplied authoritative host resolver contract. Real alert envelope now
includes top level nonempty providerAlertId and sentinelWorkspaceArmId, while
xdr remains empty until host resolution. Trigger full workspace ARM must match
PinnedWorkspaceArmId; absent value or GUID uses the explicit pinned ARM.
New PinnedWorkspaceArmId is parameterized and live pinned to SOC-Central.
Smoke envelope is unchanged and does not include these additional fields.
No prefix conversion or Graph target inference occurs in the workflow.
89 static checks passed, ARM validate Succeeded, and all three disabled
workflow updates succeeded. Source hash:
3de8db83e62f435d245c90c44da7ee771b28596a40c89009d167ffee2b03f921.
Real alert resolver host deployment and native alert test remain pending.

## Live acceptance result

The approved scheduled existing job resume completed. Both original result
parts, totaling 2,335,165,711 bytes, passed full Blob readback and exact hashes.
Existing blobs were reused, not overwritten. Collection and results messages
were submitted at 22:35 and 22:37 UTC. Sent Items verified both, and Exchange
trace confirmed both Delivered to two expanded mailboxes. Replay left journal
effects and message IDs unchanged. The task is enabled and Ready. The queue
request is completed. Execution and sender gates are true, resumeExisting is
true and the evidence hold remains true. No new collection, analyst
confirmation or evidence deletion occurred.

The extra full endpoint retrieval check found immediate GET 404 after POST
201. Initial action visibility reads now retry at 15 second intervals for up
to two minutes inside the existing deadline, without replaying POST or
hiding other failures. All 38 local and host synthetic checks passed. The
idle host update pinned prior and replacement hashes, preserved the protected
configuration and completed queue, and restored the enabled task. Recovery
identified the two already accepted first part GetFile actions as Succeeded
and reuses the latest verified matching action rather than resubmitting it.
Full endpoint download verification passed at 23:05 UTC. Both original parts
matched the exact manifest sizes and hashes, totaling 2,335,165,711 bytes.
The second part exercised POST 201 followed by initial GET 404, successful
bounded polling and full original byte verification without repeating POST.

The download check also established a GZip transport wrapper without the HTTP
Content-Encoding header. Bounded streaming decoding now verifies the original
bytes and preserves original archive content. Corrupt transport, oversized
decoded data and HTTP stream release are covered by regression checks. At
22:56 UTC the actual managed identity also uploaded a fresh 59 byte synthetic
text blob without overwrite and verified its full content using an ETag
condition. The synthetic blob remains retained; no forensic data was copied
into it and no evidence deletion was performed.

The earlier sections below are historical preparation and validation records.
Their disabled task and pending grant statements are superseded by this result.

## Current approved live smoke

Status: Validated. Scope is existing job resume and notifications, not a new collection.

The user explicitly approved activation, execution and smoke testing on
November 3, 2026 at 22:25 UTC. Resume the existing collected 324 job only.
No new collection or evidence deletion is part of this acceptance run.
Use the approved AVD identity, private containers and SOC Operations sender.
Enable the protected runner and sender gates only after actual access passes.
Run one stable queued job, verify its journal, exact part readback, SAS range
checks and actual mail records, then test a repeated run without duplicate
side effects. Produce a simple self contained HTML handoff and source ZIP.

The MDE 403 root cause was reproduced: the trailing slash audience returned
a cached pregrant token with no roles. The canonical no trailing slash
securitycenter audience returned both approved roles and device HTTP 200.
The adapter now selects that exact MDE audience while preserving Graph and
Storage token behavior. Add a synthetic regression check before installing
the update. No extra role, identity or administrator fallback is needed.

All validation checks pass only when these steps complete:

1. Core validation: compile Python, parse guarded update and activation
   PowerShell, run 29 synthetic checks, verify actual host APIs.
2. Docker and ARM workloads: not applicable, existing Windows guest only.
3. Authorization: verify exact identity, private containers, mailbox positive
   and negative access, MDE device identity and existing approved roles.
4. Safety: empty queue, protected ACLs, exact pinned application hashes,
   resumeExisting true, immutable stable job configuration, hold preserved.
5. Evidence: save receipts without access tokens, signed URLs or mail bodies.

### Section 7: Live smoke activation validation proof

November 3, 2026: 29 synthetic checks passed including canonical MDE
audience and unchanged Graph audience regression. Guarded application
update, activation and status PowerShell scripts passed parser validation.
The installed baseline hashes are pinned before update. Live MDE diagnostic
from the exact host returned HTTP 200 with both approved roles using the
canonical audience. Prior same host checks establish private Blob access,
delegation key identity, sender HTTP 200 and unrelated mailbox HTTP 403.
No new workload, package dependency or role is needed for activation.
The activation script tests actual full preflight before committing gates,
requires an empty protected queue, and pins resumeExisting true and the
already collected job ID. It cannot queue cleanup or a new collection.
All applicable preactivation validation checks pass. Live stage completion
and recipient delivery remain acceptance results to capture after execution.

## Current scoped access configuration

Status: Validated. Scope is storage and mailbox authorization only.

### Latest approved MDE grants

November 3, 2026 at 22:24:03 UTC: the user explicitly approved granting
Machine.LiveResponse and Machine.ReadWrite.All to the AVD identity.
The exact managed identity and enabled MDE application role definitions
were verified before both assignments were created. An independent Graph
read confirmed both assignments on AVDLAB-ADMIN01. Earlier pending approval
statements below are historical and superseded by this receipt.
The runner remains disabled. No collection or evidence deletion occurred.
Permission propagation and live workflow acceptance are not established by
the assignment readback. Receipt:
`files\oscar-review\oscar-mde-role-verification.json`.

The user approved scoped execution identity permissions and notification
mailbox configuration, then requested autonomous continuation. Reuse the
verified AVD system identity and existing SOC Operations shared mailbox.
Recipe: AZCLI and Exchange Online PowerShell, existing resources only.
Subscription, tenant, storage account and host remain the approved lab targets.
No new region, compute resource, identity, account or mailbox is required.

Scope: results container Blob Data Contributor, package container Blob Data
Reader, and storage account Blob Delegator. Exchange application RBAC grants
Mail.Send and Mail.ReadBasic for SOC Operations only. Do not grant unscoped
Graph mail or directory permissions. Verify positive mailbox access and
negative administrator mailbox access. Keep the task disabled and execution
approval false. No collection, email submission or evidence deletion is
included in this configuration step.

MDE application permissions are tenant device permissions, not container or
single device permissions. Explicit approval of that broader scope is pending.
Do not grant Machine.LiveResponse or Machine.Read.All under this scoped step.
Full live acceptance and incident integration remain incomplete.

Current Microsoft Learn documentation for GetLiveResponseResultDownloadLink
requires Machine.ReadWrite.All for application identities. Machine.Read.All
alone is insufficient for this runner. The remaining grant decision is
Machine.LiveResponse plus Machine.ReadWrite.All. Neither has been granted.
Reference:
https://learn.microsoft.com/en-us/defender-endpoint/api/get-live-response-result

Preparation includes replacing the runner's directory user lookup with a
mailbox scoped Sent Items check, synthetic checks for that behavior, and
reviewed idempotent access configuration. Validation must complete before
applying any access changes. Retain the prior installation proof below as
historical evidence, not validation of these new grants.

### Scoped access preparation proof

November 3, 2026 at 22:12:58 UTC: read only preflight passed against the
existing storage account, three built in role definitions, exact shared
mailbox object, filter matching one mailbox, Exchange application role
definitions and verified cached administrator authentication. No grants
were applied during this preflight. All 28 synthetic runner checks passed,
including the three new mailbox scoped preflight checks. The PowerShell
parser accepted the access script. The changes create no ARM workload,
network endpoint, billable compute or storage data, so ARM deployment
validation and resource what if are not applicable to this AZCLI and
Exchange authorization step. The three storage targets and exact mailbox
scope are explicit in `Set-OscarScopedAccess.ps1`.

All validation checks pass:

1. Core Validation: CLI, authentication, build, validate and what if.
   CLI and authenticated tenant verified. Syntax and 28 synthetic checks
   passed. Read only access preflight passed. No Bicep or ARM workload is
   being deployed, so ARM validate and what if are not applicable.
2. Docker Build: not applicable, existing Windows guest Python runtime.
3. Azure Policy Validation: no workload, SKU, region, endpoint or network
   changes. Container and mailbox access remain narrowly scoped. Existing
   permission grants are preserved. No tenant device grants included.
4. Verify caller role management permission and exact authorization targets
   before executing the guarded access script.

### Section 7: Validation Proof for scoped access

November 3, 2026 at 22:12 UTC: isolated Python harness ran exactly 28 tests,
all passed. Six Python files compiled without bytecode writes. PowerShell
Parser.ParseFile accepted Set-OscarScopedAccess.ps1. Its read only mode
returned applied false after verifying exact tenant, subscription, caller,
storage account, built in roles and existing shared mailbox. The mailbox
recipient filter matched exactly one object. Both Exchange application
roles exist. Azure role assignment list confirmed the caller has Owner at
the subscription and User Access Administrator inherited from root.

Static review confirms results data access is container scoped, package data
access is read only and container scoped, while delegation permission is
storage account scoped as required for user delegation SAS. The Exchange
role scope matches only the existing SOC Operations mailbox. The script
preserves unrelated assignments and refuses conflicting named objects.
It does not grant Graph application permissions, MDE permissions, provision
a workload, enable a runner, send mail or delete evidence.

The guarded host patch compiles and its generated PowerShell passes parser
validation. It accepts only the recorded original or updated application
hashes, requires the existing empty queue and disabled task and gates,
preserves the prior files and configuration, pins the verified mailbox ID,
and runs exactly 28 synthetic checks before reporting installation success.
Its read only capability probe does not run the collector, submit mail,
write evidence or delete data. MDE access failure remains a live blocker.

### Applied scoped access receipt

November 3, 2026 at 22:17:53 UTC: all three exact storage grants are visible.
Exchange application RBAC grants Mail.Send and Mail.ReadBasic for the
SOC Operations mailbox only. Positive authorization returned True for that
mailbox and False for the administrator mailbox. Exchange serializes those
values as strings, so the script checks their exact values rather than
PowerShell string truthiness. Idempotent verification passed after that
check was corrected. No unscoped Graph mail or directory role was granted.
Receipt: `files\oscar-review\oscar-scoped-access-verification.json`.

November 3, 2026 at 22:21:02 UTC: independent host verification confirmed
updated file hashes and protected ACLs. All 28 synthetic checks passed on
the host. Actual managed identity calls returned HTTP 200 for SOC Operations
Sent Items and HTTP 403 for administrator Sent Items. Both Oscar containers
are private and accessible, and user delegation key acquisition succeeded
for the expected principal. The MDE device read returned HTTP 403. The
live access probe correctly exits 1 and reports liveReady false rather
than hiding that failure. Task disabled, execution and sender gates false,
queue empty. No collection, email submission or deletion occurred.
Receipt: `files\oscar-review\oscar-host-live-access-verification.json`.

## Current approved host configuration

Status: Validated. Scope is disabled guest bootstrap only.

Host installation completed at 22:04:38 UTC on November 3, 2026.
Independent verification at 22:05:50 UTC confirmed eight exact file hashes,
protected ACLs for SYSTEM and local administrators only, zero queued jobs,
and the OscarOrchestrator task registered as SYSTEM in Disabled state.
The installed host ran all 25 synthetic tests with zero failures or errors.
Both execution and sender configuration gates are false. No dependencies
were installed, no permission grants occurred, no new collection started
and no evidence was deleted. Receipt:
`files\oscar-review\oscar-host-install-verification.json`.

The user approved using the existing AVDLAB-ADMIN01 VM as the single
orchestration host on November 3, 2026 at 21:59 UTC. Recipe: AZCLI existing
VM guest configuration through Run Command. Reuse the existing Windows VM
in West US 2 and its existing identity. No VM, identity, network or role
creation is included in this approval.

Scope: inspect installed Python and dependencies, prepare a protected
application and journal directory, copy the reviewed runner and tests,
run synthetic smoke tests on the host, and register an inert scheduled
entry point. Keep live execution disabled until separately approved
permissions and a populated configuration are verified. No new collection,
email submission, evidence deletion or permission grant is authorized.
The host has a system assigned identity; the current adapter assumes a
user assigned client selector and must support the existing identity
explicitly before configuration can pass.

The adapter now supports the verified system assigned identity without
a client selector while retaining tenant and principal checks. Guest
inspection found the installed Azure CLI Python 3.14.7 with requests,
azure.core and azure.storage.blob. No package installation is needed.
Free disk is 74,904,715,264 bytes. The target directory and task do not
already exist. Host verification code asserts the exact VM ID through IMDS.

### Host validation proof

November 3, 2026: Azure caller, subscription and exact existing VM ID
verified through CLI. The guest prerequisite Run Command returned the
expected computer name and installed runtime. All 25 new tests passed
under the same local isolated Azure CLI Python interpreter. Bootstrap
PowerShell parser passed. Eight reviewed files are pinned in
`files\oscar-review\oscar-host-bundle-manifest.json`.

The reviewed bootstrap creates only the protected guest application
directory, state, queue and receipts; installs a disabled config and
disabled scheduled task; runs exactly 25 synthetic guest checks; and
requires the disabled queue to exit without dispatch. SYSTEM and local
administrators are the only directory principals. A preexisting directory
or task causes refusal rather than overwrite. No Azure resource or RBAC
declaration is changed, so ARM validate, what if, Docker and resource
provisioning policy checks are not applicable to this guest only change.
No new resource groups, regions or AZD environment are required.

All applicable validation checks pass: syntax, isolated build and imports,
25 tests, existing guest prerequisites, identity target and static least
privilege review. No errors remain for disabled installation. Operational
activation is outside this validation proof and remains blocked on scoped
permissions, dedicated mailbox configuration and live acceptance.

Validation steps: verify VM ID and Azure caller, inspect guest runtime,
review bootstrap syntax and exact file hashes, rerun runner tests, check
that task defaults cannot dispatch or delete, verify least privilege ACLs,
then verify the installed files and synthetic guest smoke receipt.
Do not treat prior Logic App ARM validation as proof for this host change.

## Notification delivery failed despite successful submission

The user supplied the collection complete message NDR:
`550 5.1.8 Access denied, bad outbound sender AS(42004)`.
This overrides any inference of delivery from Sent Items. Collection complete
delivery failed. Results ready delivery is not confirmed and the same sender
restriction may apply. Notification acceptance is failed, not complete.
Blob upload and hash verification remain valid independent evidence.
No retry, alternate sender, restriction removal or mail policy change was
performed. Microsoft documents this error as a restricted outbound sender;
review Restricted entities and investigate account safety before unblocking.

## Scoped role, verified results upload and ready email completed

User approved the container scoped role and continued testing.
Granted Storage Blob Data Contributor to the existing admin on `oscar-results`
only, assignment `bf7dcbc7-f910-43c2-a70d-1bef01593005`.
Initial Blob writes returned AuthorizationPermissionMismatch; a bounded retry
succeeded after role propagation. Both original archive parts were uploaded
under job `5b04b8a450fd4467b32a9ab47b780c74`. Complete independent Blob
readback matched all 2,335,165,711 bytes and both endpoint SHA256 values.
Complete signed downloads also matched, and the emailed links passed range
read tests. Links are read only, HTTPS only, exact blob scoped and expire at
20:31:18 UTC on November 4, 2026. No account keys were retrieved.

The CLI Graph token lacked Mail.Send and its send returned HTTP 403.
No mail permissions were changed. The existing identity verified LAB Graph
connection successfully sent the results ready HTML email. Sent Items
confirmed the exact subject, approved DL recipient and 20:32:52 UTC send time.
The earlier collection complete email was sent at 20:23:43 UTC.
Inbox receipt is not established. These were manual pilot notifications.
The automatic workflow remains undeployed, archive opening unresolved and
Government acceptance untested. No evidence cleanup or retention was applied.
Current receipts: `files\oscar-review\324-blob-results-verification.json`
and `files\oscar-review\324-results-delivery-status.json`.

## Approved manual collection notification sent

User explicitly approved the private results container, two verified archive
uploads and both HTML emails with download links valid for 24 hours.
The collection complete HTML email was sent through Microsoft Graph to the
approved CyberTeam DL at 20:23:43 UTC on November 3, 2026. A subsequent
Sent Items query confirmed the subject, recipient and sent time.
Recipient delivery and automatic workflow behavior are not established.

Created the private `oscar-results` container with public access None.
Azure then denied data access. Existing package container permissions do not
authorize the new container. Requested approval for Storage Blob Data
Contributor only on this results container; the approval tool returned user
unavailable, not approval. No role was granted, no shared key was retrieved,
no evidence upload or signed URL was issued and no results ready email was sent.
Evidence: `files\oscar-review\324-results-delivery-status.json`.
Historical unsent notification statements below are superseded by this entry.

## Actual archive downloads verified

Separate GetFile actions recovered both completed Oscar archive parts.
Part 002 action `b45481fc-5281-436c-b0f4-edbfdc801efb` passed local length
and SHA256 verification at 20:11:10 UTC on November 3, 2026.
Part 001 action `9653987f-478b-4038-bd9d-9feee99433b8` passed at
20:16:57 UTC. The combined set is 2,335,165,711 bytes. Both local files
were checked again against the endpoint completion manifest.
Evidence: `files\oscar-review\324-archive-download-verification.json`.
Collection and actual retrieval integrity now pass in the commercial lab.
Archive opening, decryption, analyst results URL, actual HTML email and
Government cloud acceptance remain incomplete.

## Actual local notification draft

Added a local receipt verification bridge in the contract deployment folder:
`Build-VerifiedOscarNotification.py` and `Test-VerifiedOscarNotification.py`.
It verifies every receipt against the completed manifest, checks current local
lengths and SHA256 values and renders the existing HTML email template.
The actual two part collection produced a model, HTML and unsent EML under
`files\oscar-review\ActualNotification`. The draft has no recipient, performs
no network calls and clearly states that no analyst download URL exists.
Seven synthetic tests cover proof gates, changed bytes, path isolation,
missing or duplicate parts and safe draft generation.
Upload and mail approval was requested but not granted because the user was
unavailable. No cloud changes or mail sends were performed. The parent
workflow still requires status transport and results delivery integration.

## Historical retrieval failure and scoped recovery

Grouped archive action `85af515f-f964-4b75-8dee-1c378b9484be` failed.
Part 001 reported Completed and part 002 Failed at 19:34:11 UTC.
The overall action was marked Failed at 19:40:26 UTC with no error detail.
MDE refused a completed part 001 download link with HTTP 400.
Neither archive has a verified local download from this grouped request.
Collection remains complete and the original evidence is not deleted.
Individual part 002 retry `b45481fc-5281-436c-b0f4-edbfdc801efb` succeeded.
The bounded downloader now supports individual successful actions and writes
per part verification receipts without claiming the entire set passed.
No automatic collection retry, protection change or email send was performed.

## Normal collection completed on 324

Read only action `122bec40-4bac-4c34-bd74-c52a9c445d01` confirmed at
19:03:18 UTC that job `5b04b8a450fd4467b32a9ab47b780c74` reported Collected,
scheduled task Ready and task result zero. The exact staged Oscar process
was no longer present. Two final vendor files were stable across both samples:

1. `irrtOscarUpload_DISA-324001_324-UM-DEFCON30_2_FD54DBE8E49DDBF0B46A15F2F183CB21B44FD95B.7z.001`, 1,992,294,400 bytes.
2. `irrtOscarUpload_DISA-324001_324-UM-DEFCON30_2_FA7691A495B1B0D9B52F89731A7DF5B4A1F980A4.7z.002`, 342,871,311 bytes.

Total final output is 2,335,165,711 bytes. Final names replaced the temporary
DO_NOT_COPY names. Blob acquisition, verified staging and unattended no RAM
collection are now demonstrated in the commercial lab. Completion status
manifest retrieval succeeded as `52b7bba0-7e5a-45d9-829d-22075fb325bd`.
Downloaded artifact hash comparison subsequently passed through separate
retrievals. Archive opening, email, incident comments and Government cloud
acceptance remain incomplete.

The actual completion manifest has now been retrieved and validated. It reports
completion at 18:59:20 UTC, root process exit zero, empty contained job, stable
parts, archive header/extent checks and endpoint SHA256 hashes. The manifest
marks LR retrieval eligible. Grouped retrieval
`85af515f-f964-4b75-8dee-1c378b9484be` failed. Separate retrievals then
passed exact local length and SHA256 checks against the retained manifest.

The existing Office 365 connection `office365-1` reports Connected.
The existing disabled workflow candidate passed fresh ARM validation with
Succeeded and no ARM error. Neither result is evidence of sent email.
No new workflow deployment, identity, permission grant, email or incident
comment has been performed. Known status transport integration and operational
workflow acceptance remain unresolved.

## Normal collection progress, November 3

Normal job `5b04b8a450fd4467b32a9ab47b780c74` started at
18:39:55 UTC with a 30 minute deadline at 19:09:54 UTC. The accepted package
and executable hashes match the pinned values. No startup diagnostic timeout
was enabled.

Read only progress snapshot at 18:53:25 UTC found the scheduled task and exact
staged Oscar process still Running in session 0 with `--nogui --noram`.
Oscar had approximately 9.87 GB read and 6.73 GB written. Its autorunsc child
had exited. The collected folder contained `7z.dll` and
`oscar_tmp_DO_NOT_COPY.7z.001` at 55,574,560 bytes. This is active output
generation evidence, not completed collection or a validated archive.
Read only snapshot action `f861fa81-5653-4524-800e-eb6f7ead989c` succeeded.
The first progress sample at 18:43:21 UTC had shown the process running with
autorunsc active and no archive file yet.

The final progress action is queued; wait for its terminal status before
retrieving result files. Do not copy the temporary archive while Oscar is
running. Do not restart the collection.

## Parser correction verified at runtime

Job `777d083194cb4aa7b53c3abe95af0833`, worker
`3D390C7930435802C0EA915A57D24506DBC02BD16A9F9EBDF51487424AD42C48`,
produced 1,748 bytes of stdout after the vendor argument correction.
Validated receipt action `accb7ee6-638b-4626-b2b9-c8a2e35472f5` returned
empty script errors and the exact device/job identity. Runtime evidence is
`324-parser-fix-receipt-runtime.json` in session evidence.

Oscar printed its v3.26 CLI banner and started collection threads for system,
network, log, application, user, filesystem, process, embedded and device data.
System, network, user, application, process and device threads printed Done.
The live snapshot contained 14 threads, one Running and none reporting Suspended.
This confirms the previous silent GUI fallback was corrected and collection
activity began. It does not establish completion or absence of other issues.

The intentionally short startup watchdog stopped Oscar at 17:52:39.572 UTC.
Final status is TimedOut with StartupDiagnosticDeadlineExceeded, forced exit 1,
no artifacts and no partial files. This is not evidence that the now active
collection stalled. Stderr was empty. Startup acceptance passed; full collection
and actual archive retrieval remain unverified. Do not repeat the short startup
test. The next operator run should use normal bounded collection without
StartupDiagnostic or StartupThreadMetadata and retain the existing no RAM,
identity, containment and package integrity controls.

## Latest verified synchronized diagnostic

Job `176fa041480343e09b1bd8cee676493f` used worker
`9B2B9E42291BFC0BC291E56146462C77B65C2EBE47F75A2F67CDBDB05A9C95F1`.
Receipt action `a04f528c-536c-41e0-a5c7-8f66c7317f09` succeeded with empty
script errors and validated job/device identity. The runtime response is saved
as `324-synchronized-receipt-runtime.json` in session evidence.

The synchronized metadata capture succeeded at 17:32:22.725 UTC for owned
Oscar PID 21880 with matching kernel creation FILETIME 134382007348708357.
It observed 18 threads: 11 reported Suspended, five EventPairLow and two
UserRequest. Every thread reported Wait state and no metadata field errors.
This is a non atomic snapshot. The metadata reader did not suspend threads,
attach a debugger, perform WCT, read process memory or capture stacks.
Suspended wait reasons do not establish who suspended a thread, whether this
is expected vendor behavior, or the cause of the collection stall.

Oscar again produced zero stdout/stderr and no artifacts or partial files.
The startup watchdog ended it at 17:33:16.222 UTC without a natural exit;
status is TimedOut with `StartupDiagnosticDeadlineExceeded`.
Forced exit 1 is not a natural vendor error code.
Blob delivery and launch remain verified; collection acceptance remains failed.
Do not repeat the same diagnostic or resume vendor threads based on this
snapshot. The next investigation should correlate vendor thread creation and
resume logic and existing security telemetry, without assuming EDR interference
or changing protection settings.

## Approved thread inspection test

### Retrieved result for the approved test

The operator started job `cf64b4049329458387f9017bb633cf28` at
17:11:35.180 UTC. Oscar PID 10628 launched at 17:12:07.295 UTC.
The startup watchdog ended it at 17:13:17.115 UTC, with no natural exit,
zero captured stdout/stderr and no artifacts. Status became TimedOut at
17:13:17.164 UTC with `StartupDiagnosticDeadlineExceeded`.
The thread inspection reported `ExactStagedProcessNotUnique` at
17:13:17.587 UTC, approximately 0.47 seconds after the diagnostic ended.
The lookup therefore missed the live diagnostic window. It did not capture
thread states and provides no additional vendor stall diagnosis.
The generic error alone does not distinguish absent from multiple matches;
the independently retrieved termination receipt establishes the timing here.

Read only receipt action `0a199570-ec34-46cd-89e0-b6e070fa9742` succeeded.
Its script errors were empty and job/device identity was validated.
Evidence is saved as `324-thread-test-receipt-runtime.json` in session evidence.
Do not repeat Start for this job. A future inspection needs synchronization
with the live process rather than another manual delayed command.
The assistant's separate command timing was unreliable; do not extend the
vendor execution deadline merely to hide that coordination failure.

The operator explicitly approved a bounded Oscar test and read only thread
inspection on 324 at 12:10 Eastern on November 3.
The current worker and `Get-OscarThreadWait.ps1` were uploaded to the LR library
with verified source hashes. Worker SHA256 is
`7C9EB03A33568CC3FC8BFD53092347E06366FD1692B7D2D425DC22A1C5BE4731`;
diagnostic SHA256 is
`8A888A98C7BFC266DCC5BCEC7B51933CFABCD7FA749D24E315B2F52AC777FEDE`.
Prepared job is `cf64b4049329458387f9017bb633cf28`. The package credential expires
at 17:40:36 UTC and is not retained in this document or the preparation receipt.
The operator must launch the collector in a fresh LR session, then inspect
threads during the startup window. No assistant collector execution occurred.
This diagnostic does not suspend threads, attach a debugger, collect RAM,
or change endpoint network or persistent policy settings. Runtime results
remain pending. Prior unpublished statements below are historical.

Status: Blob hosting verified; 324 download check submitted; real Oscar remains unverified

## Blob and LR test progress, November 3

The approved storage policy exemption is scoped to the existing package account
and only its public endpoint policy rule. Public network access is enabled.
Anonymous Blob access remains disabled and `oscar-packages` remains private.
No endpoint network settings were changed.

The existing administrator received Storage Blob Data Contributor at the package
container and Storage Blob Delegator at the account. No new identity was created.
The approved ZIP was uploaded and downloaded from the authoring host at
15:38:14 UTC. Its 40,785,605 bytes and SHA256 matched the approved source.
The verification receipt is `blob-package-verification.json` in session evidence.
This result does not establish access from 324.

Actual MDE API attempts rejected raw SAS script arguments with HTTP 400 because
the parameter contains ampersands. A separate read only diagnostic now receives
the credential as Base64 transport encoding. Encoding is not encryption and does
not prevent exposure through LR history. Credentials are short lived and omitted
from local receipts and documentation.

Read only action `f9c82d85-e3e2-4373-bb05-6bd56046e580` was submitted on 324.
It streamed the exact ZIP through SHA256 in memory, rejected redirects, bounded
length and duration, and neither saved nor executed Oscar.
The retrieved receipt confirms exit code zero on `324-UM-DEFCON30` at
15:45:00.098 UTC, 40,785,605 bytes, and the expected SHA256
`3696BCB81B1C86D9676FDFA6A4D874550CE2C93B1BE9ED79DC20BEB4F438C83E`.
The transfer took 4.19 seconds. Receipt flags confirm no settings changes,
no disk save, and no Oscar execution. Actual 324 Blob download and integrity
verification passed. Integrated worker acquisition and collection remain untested.

The worker now accepts an encoded package URI under its existing validation
controls. Ninety isolated tests passed. The exact worker was uploaded to the LR
library at 15:45:13 UTC, without execution. Its current SHA256 is
`985102CDE0ABFAD7A47A4E1A6F8057E45A19D04E5CF3128D79C0512A798CECD1`.
Use the canonical Deployment README for operator instructions.
All older hashes and results below are historical.

Remaining acceptance gates are integrated worker acquisition, operator launch
of the bounded startup diagnostic, successful unattended Oscar collection,
retrieval and verification of every output part, and operational workflow tests.
The assistant must not launch the collector script containing Remediate.

### Startup receipt retrieval and archive compatibility

Grouped GetFile action `b5b3ac15-41b3-4507-97f6-7d22f6fcb1ff` failed.
Status, diagnostic and stdout transfers reported no detailed error. The stderr
command reported an empty file, which GetFile does not support. None of those
outcomes establish collector success or a missing job. A validated read only
receipt script was submitted as `f79c8b44-27cc-4c5f-a19b-4daee15e557f` to retrieve
bounded content, including empty streams, through script output instead.

The vendor filename compatibility bug is fixed locally. Vendor parts can have
different hash tokens; the worker previously required a shared filename base.
The correction normalizes only the exact vendor shape, sorts numeric part
suffixes, and retains rejection of gaps, duplicates and mixed identities.
Independent content hashes and containment remain required.
Ninety five isolated tests passed. This is synthetic compatibility evidence,
not archive extraction or vendor collection acceptance.
The revised local worker SHA256 is
`7C9EB03A33568CC3FC8BFD53092347E06366FD1692B7D2D425DC22A1C5BE4731`.
It is not yet uploaded. The prepared operator command still uses the previously
published hash. Do not mix the local revision with that command or redispatch
the current job.

Read only receipt action `f79c8b44-27cc-4c5f-a19b-4daee15e557f` completed at
15:54:56 UTC. Its script error explicitly reports that job directory
`C:\ProgramData\OscarLR\e21c239249a34ce7abed832d20d6b21c` does not exist.
No status, startup diagnostic or collector output was obtained.
The MDE wrapper reported script exit code zero despite the captured script
error. Wrapper exit zero alone must never establish success; require empty
script errors and a validated receipt with the exact job and device.
The prepared job has not demonstrated Start or package staging.
An operator must run the issued Start command before further result retrieval.
Do not submit duplicate retrieval actions against this absent job.

The operator then successfully submitted the complete encoded URI Start command.
The earlier truncated paste was not a proven console length limit; the complete
command was accepted without a new access file or transport redesign.
Job `e21c239249a34ce7abed832d20d6b21c` reported Requested at
15:58:40.059 UTC, deadline 16:03:39.548 UTC, with the expected ZIP and executable
hashes. This establishes integrated Start reached status creation, not successful
collector completion. The separately entered trailing switches failed as an
unknown command and did not undo Start. Do not run Start again.
Read only receipt action `b84ca4bf-9264-4818-98b1-0b31a328c38b` is queued for
this now existing job. Its result supersedes the earlier missing directory
observation when available.

### Actual integrated startup outcome

Receipt action `b84ca4bf-9264-4818-98b1-0b31a328c38b` succeeded with empty
script errors and validated job/device identity. Blob package acquisition,
verified extraction and staging, scheduled worker launch and actual Oscar launch
are now demonstrated. The exact package and executable pins matched.

Oscar PID 18528 started at 15:59:11.874 UTC with NUL input and explicit inherited
standard handles. It did not exit naturally or emit any stdout/stderr bytes.
Both stream readers stopped without read errors. The diagnostic watchdog
terminated the process; termination error was zero and assignment to containment
preceded resume. The diagnostic ended at 16:00:19.306 UTC.
Final status is TimedOut, failure `StartupDiagnosticDeadlineExceeded`, exit 1,
zero artifacts and zero partial files. Exit 1 is the forced termination outcome,
not evidence of a natural vendor error. Retrieval eligibility remains false.

The explicit stream capture did not resolve the unattended vendor stall.
No completed forensic collection or archive retrieval is claimed.
Do not repeat the same diagnostic or a silent thirty minute run.
This result used published worker `985102CDE0ABFAD7A47A4E1A6F8057E45A19D04E5CF3128D79C0512A798CECD1`,
not the newer local archive compatibility revision.

Actual Oscar attempt terminated TimedOut at 2026-11-03 14:32:31.674 UTC,
failureCode JobDeadlineExceeded, wrapper exitCode 1, zero artifacts.
Post deadline read only action `b8dff758-1f82-4776-b919-7350bbede256`
confirmed at 14:34:59 UTC that the staged Oscar process was absent, the task
was Ready and the output snapshots were empty. This verifies the observed
deadline outcome, not successful forensic collection or full containment semantics.
The complete workflow acceptance test remains failed and incomplete.

Operator LR evidence confirms job `09a723b3b93c4a49a661e2e946ff2671` automatically
completed at 2026-11-03 13:30:25 UTC, approximately 11 seconds after Start, with
Collected and exit code zero. Both expected synthetic parts and hashes were reported.
The new job downloads have not been independently verified. Oscar was not executed.

The operator subsequently approved the process scoped 324 exception. The worker now
requires explicit `ApproveLabWorkerProcessBypass` together with unsigned approval,
the exact device and worker hash. Only the scheduled process receives Bypass.
Persistent policy is unchanged. Current SHA256:
`81431085B026A4CD62D75397850584C492570C3A1DEEEC6C58C94DF8AAF3EFE6`.
All 42 isolated worker checks and the LR validator passed without analyzer findings.
Operator Mock job `09a723b3b93c4a49a661e2e946ff2671` passed scheduled launch.
The assistant has not executed the collector. Historical hashes below remain historical.

Actual small status GetFile action `20e6a741-1bf3-4a43-afff-5f88263d65e2`
succeeded. Its response was 658 bytes of GZip without Content-Encoding, decoding
to 1,251 bytes of valid completed Mock status JSON. The existing base64 only
workflow decoder is incompatible. Transport observation is verified; operational
workflow status decoding is not. Keep deployment disabled.

The corrected read only scheduler diagnostic actually ran through MDE API action
b78abf9c-64fb-4bca-bfbf-a24ce521fd8e with exit code zero at 2026-11-03 13:12:49 UTC.
The task fired at 08:03:10 local time, with zero missed runs and result 0x00000001.
LR Process execution policy was Bypass; all persistent scopes were Undefined.
Fresh scheduler process policy remains unverified. Read only follow up action
08f844eb-9e76-47f5-a979-715fde01cd70 inspects a fresh PowerShell process policy
without launching the worker or changing settings. Exit code one alone does not
establish the original PowerShell failure cause.

The policy diagnostic was further corrected to remove `PSExecutionPolicyPreference`
only from its inspection child environment, preventing inherited LR policy from
masquerading as a separate scheduler policy. Parent and persistent policy are unchanged.
Three Windows PowerShell 5.1 scheduler regression cases and the LR validator passed.
The corrected library SHA256 is
`F56F1A6A54122E47FE2C848E5E56187CA9E04591DAF0F1834764A263C8523F95`.
The prior action completed with an older library snapshot and reported inherited Bypass
without the isolation marker. That result is not accepted as scheduler policy evidence.
Corrected read only action `09b1b7ce-6ff6-41ea-9cec-a3edccfde560` was submitted after
the prior action completed. Require `childProcessPolicyOverrideRemoved: true`.

The corrected action succeeded at 2026-11-03 13:22:51 UTC, exit zero, with isolation
marker true. Its fresh PowerShell policy is Restricted; LR Process policy is Bypass.
Restricted blocks the current scheduled script command. Original task stderr was not
captured, so the exact historical error text remains unknown. No relaxation has been
applied. A process scoped exception for the pinned 324 lab worker needs explicit approval.

Latest operator evidence: the direct unsigned LR Mock worker completed on 324 at
2026-11-03T13:05:46.4107774Z with Collected, exit code zero and the expected 65,536 and
32,768 byte synthetic artifacts. The scheduled launch did not update Requested before
the operator directly invoked Worker; scheduler acceptance is not established.
Both downloaded synthetic files were independently verified in analyst Downloads on
2026-11-03 with exact manifest lengths and SHA256. Direct Mock collection and LR retrieval
passed. Actual Oscar and the full playbook remain unverified. A separate
read only Get-OscarTaskStatus.ps1 diagnostic passed static LR validation and is ready
for operator use. No policy change or scheduler root cause is asserted without its result.

Generated: 2026-11-02

Validation applies only to the disabled mock bootstrap candidate, not real Oscar collection or operational readiness.

The first actual disabled deployment failed with InvalidSecureDataConfiguration on the Compose action Parse_status. ARM validation and what if had accepted this revision, but the Logic Apps service rejected its explicit secure outputs setting. ResourceNotFound was independently confirmed afterward: no Oscar workflow or new workflow identity exists yet, and no parent permission grants were made. Correct action specific secure input/output semantics and revalidate the changed hash before retrying.

The generated action security settings have now been corrected according to Microsoft's supported operation table. Compose, Parse JSON and Response secure inputs also hide their own outputs; their unsupported explicit secure outputs flags are removed, not their protection. Supported downstream actions remain explicitly secured. The corrected revision passed the core Azure validation helper, 31 static checks and 29 model/host checks. Formal validation remains incomplete. No second deployment was attempted.

The customer's acceptance scope changed to on premises workstations and servers. The disabled mock candidate now accepts only the exact 324 workstation name and MDE ID; the old AVD target is rejected. Static template checks cover the exact target and absence of endpoint cloud identity requirements; the synthetic email/host model rejects the previous AVD. These are local checks, not completed Azure validation or real collection. Prefer physical 324 over DC007, a domain controller whose hypervisor host location remains unverified. The target change invalidates earlier exact template hash validation evidence.

The latest pilot instruction supersedes ZIP transfer: use the existing oscar_x64.exe in 324 Downloads as an already delivered local executable. No endpoint Azure identity, Arc storage grant or ZIP is required for this acquisition simulation. Require a protected snapshot, the pinned 76,663,808 byte executable and SHA256 verification before any future execution. Do not launch from writable Downloads or treat this simulation as proof of Government library upload compatibility.

Native MDE GetFile action 310965f2-567a-42df-9eae-363e74706681 completed on 324 at 2026-11-03 01:01:10 UTC. The 40,557,130 byte GZip transport decoded under a strict size bound to exactly 76,663,808 bytes with the approved executable SHA256. A local receipt independently records the match. Client download took 3.34 seconds; this is not a benchmark for multi gigabyte evidence retrieval. No worker or Oscar was executed and protected endpoint staging remains unverified. The source can change after capture; reverify the staging snapshot before execution.

The retained XDR Architect completed the local EXE implementation. On 2026-11-03 the user superseded the signed copy handoff and requested relaxation for the lab test. The worker now supports explicit ApproveLabUnsignedWorker with WorkerScriptSha256 for the exact 324 device. It accepts only NotSigned with no signer under that alternative; changed hashes, missing approval/hash, another target, invalid signatures and signer downgrade reject. Default signed trust remains intact. The protected copied worker and persisted job approval are checked again before launch.

The revised worker SHA256 is B94705E594771A27B149DA4D66756BC4D8C06AB23A7F161D9474281CCBA0D6F1. All 39 isolated synthetic tests and static LR validation passed. A direct comparison of the original ZIP entry and the captured 324 EXE confirmed identical length and SHA256. These checks do not prove actual 3.26 CLI, SYSTEM scheduling, native process containment, deadlines, disk or notification acceptance.

Deployment\README.md now contains a direct operator Mock Start and Status command, using synthetic output only and no Azure workflow, identity, Blob or case inputs. The worker is below the 5 MB Government library default. The assistant must not execute a script with Remediate under the saved LR author rules; actual endpoint launch remains with the operator. Tenant unsigned LR admission is a separate supported setting whose current state has not been verified or changed. No execution policy bypass, protection exclusion, trust installation or new identity is authorized or applied. A Government tenant that prohibits unsigned LR cannot use that route without its own policy approval.

The actual GetFile response revealed a status transport release gate: GZip binary is served as application/octet-stream without Content-Encoding. The current workflow only converts base64 to text and parses JSON; it cannot decompress this observed format. The EXE retrieval does not establish the small status file format. Do not enable the candidate as operational until that transport is tested and any required bounded decoding implemented. No additional decoder service, integration account or identity has been authorized.

## 1. Project overview

Prepare a minimal cost Oscar proof of concept in the existing SOC-Central lab. Use an incident playbook for dispatch, completion comments and approved email. Host the intact tool ZIP in private Blob. Run without RAM on one confirmed lab device, retrieve results through MDE Live Response first, and offer direct Blob upload of the completed parts as an explicit alternative.

The requested outcome is a demonstrated workflow, not merely a deployed template. Do not mark the report fully tested until real collection, all part transfers, integrity verification, incident comments and approved email delivery have evidence.

## 2. Requirements

| Attribute | Value |
|---|---|
| Classification | Lab proof of concept |
| Scale | One authorized device initially |
| Budget | Minimize incremental Azure resources and executed actions |
| Target | Existing SOC-Central resource group and workspace in East US |
| Subscription | Previously verified lab subscription, reverified by read only preflight on 2026-11-02 |
| Endpoint scope | On premises workstations and servers. Prefer physical 324 for acceptance. Earlier AVD prerequisite testing does not meet that requirement. |
| Results | Local LR retrieval first; optional Blob evidence upload and local analyst download |
| Retention | User approved a 30 day deletion policy restricted to Oscar results, excluding the package and existing backups; preserve evidence holds and account protections |
| Publication | Local files only; no commit or push |

## 3. Components detected

The Oscar folder contains the original package, supplied evidence, decision HTML, architecture exports and a local mock deployment candidate. The candidate contains a disabled Consumption workflow, bounded PS5.1 mock worker, optional existing file uploader, admin helper and integrated notification. Real collection remains deliberately blocked.

Existing lab resources include private Blob accounts and Consumption incident playbook patterns. Preflight found connected Sentinel and mail connectors. No MDE or Blob connection was found in the target resource group.

## 4. Recipe selection

Recipe: AZCLI. The actual deployment uses the reviewed ARM JSON for one Consumption workflow and its approved workspace scoped Sentinel role. Keep solution files in the supplied Oscar folder. This repository plan exists for Azure workflow bookkeeping only.

The shared validation helper requires Bicep compilation. A local validation only `validate.bicep` module wrapper references the exact ARM JSON and lab parameter file. It does not replace the actual deployment template or select additional runtime infrastructure.

The earlier Standard hosting, dedicated Functions broker/verifier and Table job store are not selected additions. The existing AVD identity and subnet supported a prerequisite probe only. They are not the selected on premises endpoint authentication path. Do not remove required security controls to reduce cost.

## 5. Architecture and blockers

1. Preferred control plane is one manually invoked Consumption incident playbook. Reuse an existing connection only after confirming its authorization and owner.
2. The package remains intact in private Blob. Do not substitute the commercial Defender portal library size for the Government requirement.
3. Use a reviewed small tenant library script and an approved bounded local worker. Verify the current CLI before executing Oscar.
4. Local results and collection status are separate from retrieval status. Each actual part must fit LR limits and complete transfer successfully.
5. Optional Blob upload reuses the already collected parts and requires authenticated endpoint transfer and verified destination receipt.
6. Email and incident comments carry approved identifiers and actual retrieval location, not archive payloads or credential bearing links.

### Verified blocking evidence

Read only preflight on 2026-11-02 found that all three inspected existing storage accounts disable public network access, anonymous Blob access and shared keys. This workstation resolves their Blob names to public addresses and authenticated container listing was rejected by storage network rules.

Read only network inspection identified AVDLAB-ADMIN01 on the same subnet as the approved dc007backup882d9ca8 Blob endpoint. Private DNS is linked, and no custom DNS or route table was reported. This supports a guest test without new networking but does not prove successful guest DNS, HTTPS or data authorization. The user explicitly approved this AVD and storage reuse.

Current MDE Live Response execution permission, a test incident, free disk space, current Oscar CLI and archive opening behavior remain unverified. A Defender library metadata request succeeded; it is not proof of write or execution permission.

Read only target verification found 324-um-defcon30 Active and Onboarded in MDE, with connected Arc metadata identifying Surface Book 2 hardware. Its existing Arc principal is 7d467c3e-0d17-4f3d-bba9-278683032c8d. Arc uses protected local HIMDS at localhost:40342, not Azure VM IMDS. No package container assignment was found for that principal, and private Blob access from 324 is not proven. Do not transfer the prior AVD role approval to this principal.

The user selected administrator prestaging and explicitly approved an authorized administrator copying the unchanged Oscar_3.26_05_2026.zip to C:\ProgramData\Oscar\Staging on 324 and verifying both package and executable hashes. This staging approval does not authorize execution, protection exclusions, optional Blob upload or new cloud permissions. It removes endpoint Blob download as a pilot prerequisite; it does not demonstrate automated Blob acquisition for the customer.

The original source ZIP was reverified at 40,785,605 bytes with its pinned SHA256. This execution host is OSINT-NODE-01, not 324, and is not elevated. A bounded transfer preflight found that 324-um-defcon30 does not resolve in DNS here. No file was copied, no local substitute directory was created and no credential or network setting was changed. That earlier ZIP transfer blocker does not apply to the latest existing EXE simulation. The user reports the executable already exists at C:\Users\ElliottAlderson\Downloads\oscar_x64.exe; live verification remains pending.

The user approved a dedicated Cyber Team distribution group containing only Elliott and admin. It was created through authenticated Exchange Online PowerShell in the verified lab tenant on 2026-11-02. Exact member verification succeeded. The group requires authenticated senders. No test message has been sent.

### Policy constraints

Do not enable public networking, change shared key settings or alter existing workflow behavior implicitly. The user approved container scoped storage permissions.

On 2026-11-02 the user explicitly approved granting the new Oscar playbook managed identity the Defender application role Machine.LiveResponse in the lab tenant. The underlying permission can run Live Response across the tenant; the workflow restricts requests to AVDLAB-ADMIN01 but that restriction does not narrow the application permission. The role has not been assigned. No additional Defender application roles are implicitly approved.

The user separately approved Machine.ReadWrite.All for that same identity after Microsoft documentation confirmed it is required for automated machine action status and LR result link retrieval. Its broad lab tenant device information scope was explained. Neither role has been assigned.

The user also explicitly approved Microsoft Sentinel Responder for that same identity at the SOC-Central workspace only. The generated role provisioning and static checks are being updated before final validation. No subscription scoped grant is approved.

Subscription policy assignments were read on 2026-11-02. The returned assignments cover Defender provisioning, data protection and Guest Configuration. ARM validation and what if must still detect applicable deployment restrictions; this is not a claim that no restrictions exist.

## 6. Provisioning inventory and limits

The approved inventory is one Consumption workflow with a managed identity and only the required connection/role configuration, plus two new Oscar containers in existing storage. Reuse existing approved Sentinel and mail connections if their authentication verifies. No new storage account, VM, premium hosting, private endpoint or dedicated monitor is selected.

| Resource | Approved addition | Capacity evidence |
|---|---|---|
| Microsoft.Logic/workflows | 1 Consumption workflow | Four existing East US workflows in the lab subscription; total after deployment is five. Official documented limit is 1,000. The quota CLI returned BadRequest for Microsoft.Logic, so documented limits and actual resource count were used. |
| Microsoft.Storage/storageAccounts | 0 | Existing approved account only |
| Blob containers | 2 | Separate oscar-packages and oscar-results, without replacing existing containers |
| Microsoft.Web/connections | Reuse preferred | Exact connector resources and role scopes will be recorded by generated template validation |
| VM, private endpoint and dedicated compute | 0 | Existing AVD and private endpoint reused |

### Simple deployment and SOC operation

The user requires easy deployment and daily operation for SOC analysts with limited IT experience. Separate administrator setup from analyst use.

Create exactly one new system assigned managed identity, attached to the new Consumption playbook. Reuse approved Sentinel and mail connections. For 324, its existing Arc identity is an acquisition candidate, not an already authorized data reader. Administrator prestaging remains an alternative for non Arc endpoints. Do not introduce new app registrations, separate user assigned identities or service accounts for analysts. This does not merge the endpoint and playbook trust boundaries or share credentials between them.

An administrator handles initial API consent, scoped storage roles, package staging, signing prerequisites and connection authorization through the deployment package. These are not daily analyst tasks. Setup must identify unresolved prerequisites instead of claiming a completely automatic deployment.

The analyst guide must use the real supported Sentinel incident playbook entry point, with collection without RAM as the pilot default. Explain device selection from the actual incident host data; reject absent or ambiguous targets rather than silently choosing a device. Show where to see status, how to retrieve every original archive part and how to request the optional existing file Blob transfer.

Reusing the AVD identity makes the Azure lab simpler. An arbitrary Government or on premises endpoint does not automatically have that identity or private route. Its authenticated Blob acquisition path remains a separate prerequisite; never copy the playbook credential onto the endpoint or weaken access controls to claim universal simplicity.

### Initial cost evidence

Public East US retail rates were fetched from prices.azure.com on 2026-11-02. Consumption builtin actions cost USD 0.000025 each after any applicable free tier; standard connector actions cost USD 0.000125 each. Actual bill depends on executed actions, retries, polling and retained run history. No fixed Standard hosting plan is selected.

General Block Blob v2 Hot LRS tier zero data capacity was USD 0.0208 per reported GB per month. Retaining the observed roughly 2.92 GB archive for a month is approximately six cents in capacity alone under that SKU. This is an illustrative rate, not a total deployment quote or verification of the selected account SKU. Transactions, download egress, Defender for Storage, soft deletion, versions and existing VM/network charges remain separate.

Blob lifecycle policies themselves have no policy fee. Deletion eligibility after 30 days is not an exact deletion time; background processing and retained soft deleted data or versions can extend billed retention. Preserve existing protections rather than disabling them to meet an estimate.

## 7. Execution checklist

1. Completed: read only lab identity, workspace, existing workflow pattern and workstation storage preflight.
2. Completed: identify AVDLAB-ADMIN01 and inspect its existing identity and private endpoint subnet.
3. In progress: guest package/results access and test incident. Approved Cyber Team mail group was created and verified.
4. Completed: user approved AVD, existing storage, scoped permissions and results only 30 day retention. Workflow count, provider quota fallback and initial public unit prices recorded. Machine.LiveResponse approval recorded after explaining its tenant wide scope; assignment is pending.
5. Completed for the disabled mock candidate: one workflow template, standalone PS5.1 LR script, admin helper, synthetic fixtures and integrated polished notification. Real collection remains explicitly blocked.
6. Partially complete for the corrected AVD mock only: core Azure helper, 31 static checks and 29 model/host checks passed. Formal validation and the revised on premises contract remain pending.
7. Blocked: select and prove authenticated package acquisition for 324, revise its device contract, complete fresh validation, then deploy through azure-deploy with only approved permissions.
8. Pending: perform a synthetic device smoke test before the authorized Oscar test.
9. Pending: collect without RAM, retrieve every part, compare hashes and measure actual duration.
10. Pending: test optional existing file Blob upload, approved email, incident comments and failure handling.
11. Pending: update the decision report and presentation with measured results and remaining limitations.

## 7. Validation proof

The corrected disabled mock passed the core Azure validation helper. Formal validation is incomplete, and the AVD target does not satisfy the revised acceptance scope. Status is not Validated.

## 8. Files to generate

Implementation artifacts live under the user supplied OscarForensicTool folder. The disabled mock deployment template, gated worker, synthetic fixtures, manifest contract, validation evidence and operating instructions exist. Real collection and the on premises package path remain unverified.

This plan has a rendered sibling HTML companion. No generated HTML is to be staged or committed.

## 9. Next step

Select and prove the on premises acquisition path for 324 before revising and validating the target contract. Keep the fixed AVD mock paused. Real Oscar collection remains blocked and cannot be enabled by changing a parameter.

## Validation scope and local evidence

Validation checklist, not a declaration of completed formal validation:

1. Core AZCLI validation: CLI and authenticated lab context, build the validation wrapper, validate the exact candidate against SOC-Central, and inspect what if for unapproved modifications or deletion.
2. Container build: not applicable; this candidate deploys no container or application image.
3. Azure Policy validation: review applicable policy and Azure validation results without relaxing existing controls.
4. Role verification: cross check the one new workflow identity and the approved workspace scoped Sentinel role, plus the explicit post deployment Defender application role contract. Endpoint and notification execution stay disabled until runtime permissions are verified.
5. Record the exact validated template hash and scope. Disabled mock validation does not prove real collection or Government support.

The current validation scope is a disabled mock lab workflow only. It is not approval or validation of real Oscar execution, customer deployment or Government support.

Artifact folder: `C:\Users\jobarbar\OneDrive - Microsoft\Documents\Contracts\_DoDIG\OscarForensicTool\Deployment`.

Static package inspection confirmed the original ZIP and executable hashes match the recorded bytes. The executable reports NotSigned and has no signer thumbprint. This work did not execute it; the temporary extracted inspection copy was removed. The user approved the exact pinned package for commercial lab testing only. Customer trust and licensing approval remain separate. No script signing or execution protection was weakened.

Current template SHA256: `2C587A567656551EDE8C30CABBDB06EE1C8CF90D653C984114E34842FBFF0A03`. This revision includes the approved workspace scoped Sentinel role and corrected action specific secure settings. Earlier validation proof below belongs to the failed B861 revision until the fresh validation completes.

Local evidence: the parent reran 10 PS5.1 fixture checks, 21 static template checks, 29 synthetic model/host gate checks and the read only admin preflight successfully against this final revision. LR parser, analyzer and interactive call scan passed without executing the script. Parent email checks passed eight expression/content cases and 18 Edge viewport/state cases. These are local mocked tests, not endpoint or connector proof.

## Role Assignment Verification

Status: Verified for the disabled bootstrap code only.

Exactly one workflow system assigned identity is created. Its Sentinel Responder role references the actual workflow principal and is scoped to the exact SOC-Central workspace. There are no additional app registrations, user assigned identities or analyst accounts.

Machine.LiveResponse and Machine.ReadWrite.All are separately approved post deployment application role grants to that same identity. The bootstrap keeps dispatch and notifications off until those grants and runtime prerequisites verify. Existing AVD Blob roles are approved at the separate Oscar container scopes and remain unapplied.

## 7. Validation Proof

Commands completed on 2026-11-02:

```powershell
$candidate = 'C:\Users\jobarbar\OneDrive - Microsoft\Documents\Contracts\_DoDIG\OscarForensicTool\Deployment'
& 'C:\Users\jobarbar\.agents\skills\azure-validate\references\recipes\scripts\validate-deployment.ps1' -Scope group -ResourceGroup SOC-Central -Subscription '882d9ca8-f61e-4cc8-a081-dc01aab06b8a' -Template (Join-Path $candidate 'validate.bicep')
python (Join-Path $candidate 'Test-Template.py')
python (Join-Path $candidate 'Test-EmailModel.py')
powershell.exe -NoProfile -File (Join-Path $candidate 'Test-OscarLocal.ps1')
powershell.exe -NoProfile -File (Join-Path $candidate 'Invoke-OscarAdminSetup.ps1')
```

Results: core helper OVERALL PASS; static template 21 passed; model/host gate 29 passed; local fixture 10 passed; admin preflight passed without changes.

The shared AZCLI helper passed CLI availability, authenticated subscription, Bicep wrapper build, ARM validation and what if. The wrapper previews three creates because it adds a validation module deployment record. The actual ARM JSON preview was separately inspected: exactly two creates, the workflow and its workspace scoped role, zero modifications and zero deletions. The 297 other resource entries are ignored or unchanged. The actual deployment will use ARM JSON, not the wrapper.

The scoped candidate validation returned no Azure Policy rejection. Previously read subscription assignments and this prospective result do not prove unrelated resources or future Government deployment compliant.

An authorized read only prerequisite probe ran on AVDLAB-ADMIN01 through Azure VM Run Command, not MDE LR. Guest metadata matched the approved VM; Blob DNS resolved to 192.168.0.8; an IMDS storage token was obtained in memory without logging it. Available disk bytes were C: 74935590912, D: 158360727552 and F: 137314795520. The Oscar package container request returned HTTP 403. This proves neither container authorization nor package staging; Oscar roles and containers remain unapplied. No Oscar execution or evidence read occurred.

Release blockers remain: real collector implementation and current version CLI/completion/process containment verification, package trust and licensing verification, guest private storage access, actual LR transfers, actual email/incident updates and customer endpoint authentication outside Azure. Do not transfer disabled mock acceptance to those untested paths.

## Observed Oscar alerts and customer tuning review

On 2 November 2026, SOC-Central telemetry confirmed the user's exact supplied Oscar executable running on 324 at 14:12 UTC. A process identity anchored traversal observed five executable names and eight process instances: Oscar, autorunsc, openfiles, conhost and Edge. No further child remained beyond the checked depth in the available telemetry. This is a user GUI run, not a smoke test of the new LR worker or no RAM command.

Four EDR alerts reference the exact Oscar hash: credential hive access, browser sensitive information in two alerts, and compression of sensitive data. Windows antivirus exclusions do not suppress EDR alerts. No antivirus exclusion, allow indicator, ASR exception, controlled folder access exception or alert tuning rule was applied.

The customer report now contains a review matrix and `Deployment\Oscar-MDE-Review.csv` with observed executable hashes and sanitized location categories. Only narrowly scoped EDR tuning is a review candidate for the authorized Oscar run. The other observed processes remain protected. Hundreds of copied or deleted evidence binaries are not additional executed helpers or an exclusion list.

DeviceEvents also returned 62 AsrAbusedSystemToolAudited records, all IsAudit=true for rule c0033c00-d16d-4114-a5a0-dc9b3a7d2ceb, Block use of copied or impersonated system tools. The referenced paths are in Oscar's autoruns evidence directory. `Deployment\Oscar-ASR-Review.csv` preserves all 62 sanitized referenced file rows and their hashes. They are not proof of 62 process launches, blocking or a need for global exclusions. Validate the customer's actual enforcement mode; any rule specific path exception requires separate legitimate block evidence and approval.

Five AntivirusReport records identify the Oscar hash with WasExecutingWhileDetected=false, but the returned fields do not establish a threat verdict or remediation outcome. A SmartScreenAppWarning was also observed. Protection history and tool trust remain separate review gates. No warning bypass or protection change is part of this work.

Any future tuning requires actual supported hash and device conditions, the selected alert type, an approved run window, a named owner and rollback. Do not accept the tuning wizard's separate file allow list step implicitly. Reinventory the eventual SYSTEM run, inspect prevention events, test nonmatching activity visibility and verify Government portal support separately.
