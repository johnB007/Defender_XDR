# AMA Prior Authorization Mission Control

An Azure Monitor workbook that follows a synthetic prior authorization case through three phases and fourteen steps, from the faxed request to a signed human decision, and counts real log events for each security control. It accompanies the Tech Community article "Evidence is not authority. Securing healthcare AI workflows on Azure".

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FWorkbooks%2FAMA-Prior-Authorization-Mission-Control%2Fazuredeploy.json)
[![Deploy to Azure Gov](https://aka.ms/deploytoazuregovernbutton)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FWorkbooks%2FAMA-Prior-Authorization-Mission-Control%2Fazuredeploy.json)

Synthetic data only. The workbook counts events and never shows case content or patient values.

---

## What it shows

Five tabs share three time parameters at the top (Time range, Drill window and Chart resolution). Drag across any time chart to zoom the evidence tables below it.

| Tab | What it answers |
|---|---|
| **Phase 1 Intake (steps 1 to 6)** | Fax by email, mailbox Logic App, fixed Intake function, Blob quarantine, Microsoft Defender for Storage, clean file Logic App. Cases accepted, requests turned away, files released clean, malicious uploads caught, Logic App runs. |
| **Phase 2 Analyze (steps 7 to 10)** | Orchestrator, Content Understanding, hosted Evidence Assembler with FHIR and AI Search, and the Determination Drafter. Agent runs, model requests, tokens and cited evidence access. |
| **Phase 3 Decide (steps 11 to 14)** | Teams review card, clinician and director decision, outcome emails and case record, and metrics published to Azure Monitor. |
| **Mission Control** | Headline tiles (cases accepted, scanned and released, analyzed by agents, decided by humans, boundary refusals, model cost per analyzed case), the case funnel, a heartbeat table for all fourteen steps, a case journey timeline, a table of security controls with a count of live log events for each, workload sign ins by identity, Key Vault operations, cost per analyzed case, open limits, and a log coverage census. |
| **Case tracker** | One row per case from receipt to outcome email with its clock, open cases first. Only case references, channels, times and states are shown. Stages longer than 24 hours are listed separately, and expedited and standard cases are kept apart. |

---

## Screenshots

### Phase 1 Intake

![Phase 1 Intake tab with five headline tiles](images/01-phase1-intake.png)

### Mission Control headline tiles and security controls

![Mission Control headline tiles above a table of security controls with live event counts](images/02-mission-control-security-controls.png)

---

## What the controls table counts

Each row is a count of real log events in the selected range. Examples include managed identity sign ins, calls refused for a missing function key, intake rejections, Key Vault reads, refused attempts to finalize a denial, and clinician clicks in Teams. A control that shows no events is either silent or its diagnostic setting is not connected, and the workbook distinguishes the two.

---

## Prerequisites

The workbook reads one Log Analytics workspace. Each source below needs a diagnostic setting that sends its logs to that workspace.

| Source | Table |
|---|---|
| Intake Function App | `FunctionAppLogs`, `AppTraces` |
| Storage account (quarantine, clean, rejected) | `StorageBlobLogs` |
| Microsoft Defender for Storage | `StorageMalwareScanning` |
| Logic Apps | `AzureDiagnostics` (WorkflowRuntime) |
| Azure OpenAI and Foundry resources | `AzureDiagnostics` (request usage), `AzureMetrics` |
| Key Vault | `AzureDiagnostics` |
| FHIR service | `MicrosoftHealthcareApisAuditLogs` |
| Microsoft Entra managed identities | `AADManagedIdentitySignInLogs` |
| Microsoft Sentinel and Defender | `SecurityAlert`, `SentinelHealth` |
| Microsoft 365 audit (Teams card clicks) | `OfficeActivity` |
| Azure activity | `AzureActivity` |

---

## Customize before first use

This copy was published from a working lab. Every lab specific name, subscription, workspace and identity was replaced with a placeholder, so update these to match your resources. Use Edit, then Advanced Editor, and replace the values in the queries.

| Placeholder in the queries | Replace with |
|---|---|
| `your-intake-function` | Name of your intake Function App |
| `yourcasestorage` | Name of your case storage account |
| `your-intake-mailbox` | Alias of your shared intake mailbox |
| `your-logicapp-mailbox`, `your-logicapp-cleanfile`, `your-logicapp-postcard`, `your-logicapp-sendemails` | Names of your four Logic Apps |
| `your-logicapp` | A prefix shared by your Logic App names |
| `your-foundry-resource`, `your-search-service`, `your-fhir-service`, `your-key-vault`, `your-app-insights`, `your-app-service-plan` | Names of your Foundry, AI Search, FHIR, Key Vault, Application Insights and App Service plan resources |
| `your-resource-group` | Resource group of the intake Function App |
| `00000000-0000-0000-0000-000000000000` | Your subscription ID (the Deploy to Azure template fills this in) |
| `00000000-0000-0000-0000-00000000a001` | Object ID of the hosted Evidence Assembler identity |
| `00000000-0000-0000-0000-00000000a002` | Object ID of the Function identity (Orchestrator and Drafter) |
| `00000000-0000-0000-0000-00000000a003` | Object ID of the operator account used for tests |
| `AMA scanner`, `AMA storage`, `AMA intake` | Display names of your Sentinel analytic rules for the scanner, storage and intake |
| `AMA` (custom metric namespace) | The namespace your Function publishes custom metrics to |

Cost parameters (`PriceIn`, `PriceOut`, `CuPer1000`, `FixedMonthly`) hold assumptions, not billed amounts. Confirm them against the current price sheet before quoting any cost. The expedited case references in `ExpeditedCases` are synthetic.

---

## Deploy

### Deploy to Azure button

1. Select **Deploy to Azure** above.
2. Pick the resource group and enter the Log Analytics workspace name and its resource group.
3. Create the deployment, then open the workbook from **Monitor > Workbooks**.

The template replaces the placeholder subscription and workspace in the workbook with your values at deployment time.

### Import by hand

1. Open **Monitor > Workbooks > New**, then the **Advanced Editor** (`</>`).
2. Paste the contents of `AMA-Mission-Control.json`.
3. In the JSON, set `fallbackResourceIds` to your workspace resource ID, and replace the `00000000-0000-0000-0000-000000000000` subscription ID in the query scopes with your own.
4. Select **Apply**, then **Save**.

---

## Known limitations

- The queries were built and run against a lab. For this public copy, lab specific names, subscription and workspace identifiers, and scoring material were removed. The sanitized copy has not been redeployed to a second environment, so expect to adjust names as described above.
- Fixed code publishes the operational metrics. The Foundry Metrics Publisher agent is unused.
- Orchestrator and Drafter calls share the Function identity. They are separated by purpose, not by identity.
- Named clinician and director clicks on real cards were not yet recorded. Lab operator clicks are logged.
- Cost figures are assumptions. Defender for Storage and per case costs beyond tokens and pages are not measured.
- Purview labels and data loss prevention were not retested for this design.

---

## Files

| File | Purpose |
|---|---|
| `AMA-Mission-Control.json` | The workbook definition (Notebook/1.0) |
| `azuredeploy.json` | ARM template for the Deploy to Azure button |
| `images/` | Screenshots used in this README |
