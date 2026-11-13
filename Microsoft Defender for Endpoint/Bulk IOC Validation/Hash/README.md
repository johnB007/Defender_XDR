# Hash IOC Validation

PowerShell script that checks file hash IOCs exported from Microsoft Defender for Endpoint (MDE) against VirusTotal (VT). Output is an Excel file that flags the ones MDAV already detects so you can remove them from MDE.

## What it does

For every SHA256, SHA1, or MD5 in your input the script:

1. Calls `https://www.virustotal.com/api/v3/files/{hash}`.
2. Reads the aggregate verdict (`malicious`, `suspicious`, `harmless`, `undetected`, `reputation`, `last_analysis_date`).
3. Reads the Microsoft engine entry from `last_analysis_results.Microsoft`.
4. Writes an `.xlsx` with three sheets: `Summary`, `Already Covered by MDAV/VT`, `All Hashes`.

The `OverallVerdict` column tells you what to do:

| Verdict | Meaning |
|---|---|
| `MDAV-Malicious` or `MDAV-Suspicious` | Microsoft engine on VT flags it. Remove from MDE, MDAV will catch it. |
| `VT-Malicious(n)` or `VT-Suspicious(n)` | Other AVs flag it but Microsoft does not. Keep in MDE. |
| `Clean` | No vendor flags it. Decide whether the indicator is still needed. |
| `Unknown` | VT has no record. Keep in MDE. |

## Known limitation

VirusTotal does not return Microsoft's Security Intelligence signature version. To check the actual signature version on an endpoint:

- `Get-MpComputerStatus | Select-Object AntivirusSignatureVersion, AntivirusSignatureLastUpdated`
- Advanced Hunting: `DeviceEvents | where ActionType == "AntivirusDetection" | extend SigVer = tostring(parse_json(AdditionalFields).SecurityIntelligenceVersion)`
- <https://www.microsoft.com/wdsi/definitions>

## Prerequisites

- PowerShell 7. Windows PowerShell 5.1 is not supported and will not work.
- A VirusTotal API key. Free tier is fine, use `-VtDelayMs 15000` to stay under 4 req/min.
- `ImportExcel` module. Install it once before the first run, see the parent [Bulk IOC Validation README](../README.md#install-importexcel-once-before-you-run-anything).

## How to run

1. Export your file hash indicators from MDE: Settings, Endpoints, Indicators, File hashes, Export.
2. Drop the `.csv` or `.xlsx` into this folder next to `Validate-HashIOCs.ps1`.
3. Run PowerShell in this folder:

   ```powershell
   .\Validate-HashIOCs.ps1
   ```

   You will be prompted for your VT API key (input is hidden). The script picks the newest non `Validated` CSV or XLSX in the folder.

4. When it finishes, `Hash_Validated_<timestamp>.xlsx` opens.

### Optional parameters

| Parameter | Purpose |
|---|---|
| `-InputPath` | Path to the input file |
| `-OutputPath` | Path for the output `.xlsx` |
| `-VtApiKey` | Pass the key instead of being prompted (also reads `$env:VT_API_KEY`) |
| `-VtDelayMs` | Milliseconds to sleep between VT calls (use `15000` for free tier) |

Example:

```powershell
.\Validate-HashIOCs.ps1 -InputPath .\Hash.csv -VtDelayMs 15000
```

## Input format

Native MDE indicator export schema. Recognized column names (case insensitive):

- `Indicator Value` (or `IndicatorValue`, `Hash`, `Sha256`, `Sha1`, `Md5`)
- `Indicator Type` (optional, auto detected from the hash length)

`Hash.sample.csv` is included.

## DoD MDE API alternative

Use `Validate-HashIOCs-MDE.ps1` when the approved workflow must not call VirusTotal.
This is a separate workstation script, not a Live Response script. The existing
VT script is unchanged. No Excel installation or ImportExcel module is required.

The script sends authenticated GET requests only to
`https://api-gov.securitycenter.microsoft.us/api/files/{hash}`. It does not submit
samples, modify indicators, or call the commercial MDE endpoint. Microsoft identity
authentication still requires the approved government identity endpoints.

Prerequisites:

1. PowerShell 7 and the `Az.Accounts` module version 3 or later.
2. Approved `File.Read.All` access for MDE in the DoD tenant, plus the required
   user role permissions. Azure subscription access alone does not grant MDE access.
3. An approved DoD execution host and storage location for the input and report.
4. A CSV containing `Indicator Value`, with optional `Indicator Type`. SHA1 and
   SHA256 are supported. MD5 and invalid rows are recorded without a request.

Install `Az.Accounts` only from a repository approved for the execution host.
Do not copy the corporate laptop package proxy configuration into the DoD host.
The script never installs modules or changes authentication contexts.

In the same PowerShell window, authenticate explicitly to the approved tenant:

```powershell
Import-Module Az.Accounts
$tenantId = Read-Host 'Enter the approved DoD tenant ID'
Connect-AzAccount -Environment AzureUSGovernment -Tenant $tenantId -Scope Process -SkipContextPopulation
```

Then run from the folder containing the script and CSV:

```powershell
.\Validate-HashIOCs-MDE.ps1 -InputPath '.\CustomTiIndicators.20261104.csv' -TenantId $tenantId
```

The script verifies the existing context matches both `AzureUSGovernment` and
the supplied tenant before requests. It refreshes access tokens during the run
and does not export them. The authentication library retains its own configured
cache behavior. A permission failure stops the run. Do not grant
new permissions just to bypass an error; use the approved access process.

The output defaults to `<input name>.MDE-Validated.csv` beside the input.
An optional `-OutputPath` selects another approved local path. Existing output is
never overwritten. Each completed row is appended immediately. To resume:

```powershell
.\Validate-HashIOCs-MDE.ps1 -InputPath '.\CustomTiIndicators.20261104.csv' -TenantId $tenantId -Resume
```

Resume requires the same input file bytes, tenant, and output schema. It skips
all recorded rows, including failed rows. To retry failures, create a separate
input CSV using the affected hash values and a fresh output path. An interrupted
or edited report must be checked before reuse; a malformed report is rejected.
Do not run two processes against the same report. A CSV export does not prove
compliance with an IL5 boundary; the execution host, storage, identity, network,
and applicable service agreement remain part of the approval.

Requests, including retries, are spaced by at least 2.5 seconds, giving at most
about 1,440 requests per hour. This leaves some headroom under the documented
100 calls per minute and 1,500 calls per hour limits. Other callers can share
the service allowance. HTTP 429 and server errors receive up to five retries,
respecting `Retry-After`. For 5,716 valid rows, allow about four hours plus retries.

| Output | Meaning |
|---|---|
| `LookupStatus = Found` | A file record was returned, not necessarily a malware verdict. |
| `DeterminationType`, `ThreatName` | Microsoft's file determination and detection name, when supplied. |
| `LookupStatus = NotFound` | HTTP 404. Unknown, not clean or safe to remove. |
| `Unsupported`, `InvalidInput` | No API request was sent for that row. |
| Other lookup statuses | A request failed. Review `HttpStatus` and `Error`. |
| `InputRow`, `InputFileSha256`, `TenantId`, `ApiBaseUri`, `QueriedAtUtc` | Input identity, target, and audit fields for resume and review. |

Other fields include prevalence, observation times, file size, PE status, signer,
and certificate validity. Missing fields remain empty, not negative verdicts.
Text beginning with a spreadsheet formula marker is prefixed with an apostrophe
in the CSV report. The report does not contain the VT ratio or vendor results.

Neither a Microsoft file determination nor a VT verdict proves that every
endpoint will block a file after its custom indicator is removed. Do not remove
active investigation indicators based solely on either report.

References: [Get file information API](https://learn.microsoft.com/defender-endpoint/api/get-file-information),
[government API endpoints](https://learn.microsoft.com/defender-endpoint/gov#api).

Local synthetic checks require no modules, authentication, or network access:

```powershell
.\Tests\Test-ValidateHashIOCsMDE.ps1
```

## Output columns

| Column | Source |
|---|---|
| `IndicatorValue`, `IndicatorType` | Input |
| `VtStatus` | `Found`, `NotFound`, or error |
| `VtMalicious`, `VtSuspicious`, `VtHarmless`, `VtUndetected` | `last_analysis_stats` |
| `VtReputation`, `VtLastAnalysis` | `attributes` |
| `MdavCategory`, `MdavSignature`, `MdavEngineName`, `MdavEngineVersion`, `MdavEngineUpdateDate`, `MdavMethod` | `last_analysis_results.Microsoft` |
| `VtLink` | Direct VT GUI URL |
| `OverallVerdict` | See table above |

## Screenshots

<img width="988" height="231" alt="image" src="https://github.com/user-attachments/assets/bdcacf97-7a34-4c89-b628-85760bcd370b" />

<img width="2277" height="201" alt="image" src="https://github.com/user-attachments/assets/5192b9ad-0cf5-4093-bdb6-7b4e2a6eccd7" />

<img width="2284" height="250" alt="image" src="https://github.com/user-attachments/assets/a50def35-4d96-43dc-af2e-ff389135c52f" />
