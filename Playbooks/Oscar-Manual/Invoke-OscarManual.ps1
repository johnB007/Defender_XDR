[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^/subscriptions/[0-9a-fA-F-]+/resourceGroups/[^/]+/providers/Microsoft.Logic/workflows/[^/]+$')]
    [string]$WorkflowResourceId,
    [Parameter(Mandatory)]
    [guid]$RequestId,
    [string]$Python = 'C:\Program Files\Microsoft SDKs\Azure\CLI2\python.exe'
)
$ErrorActionPreference = 'Stop'
function Invoke-AzureCliJson {
    param([string[]]$Arguments)
    $result = & $Python -IB -m azure.cli @Arguments --only-show-errors --output json
    if ($LASTEXITCODE -ne 0) { throw 'Azure CLI operation failed. Confirm the selected account and resource access.' }
    ($result -join "`n") | ConvertFrom-Json
}
$subscription = $WorkflowResourceId.Split('/')[2]
$workflow = Invoke-AzureCliJson -Arguments @(
    'rest', '--method', 'get', '--url',
    "https://management.azure.com${WorkflowResourceId}?api-version=2019-05-01",
    '--subscription', $subscription
)
if ($workflow.properties.state -ne 'Enabled') { throw 'The workflow is disabled. Do not enable it outside the approved operating scope.' }
$controls = $workflow.properties.accessControl.triggers
if ($controls.sasAuthenticationPolicy.state -ne 'Disabled') { throw 'SAS authentication must remain disabled.' }
$policies = @($controls.openAuthenticationPolicies.policies.PSObject.Properties)
if ($policies.Count -ne 1 -or $policies[0].Value.type -ne 'AAD') { throw 'Expected exactly one restricted Entra policy.' }
$claims = @{}
foreach ($claim in $policies[0].Value.claims) { $claims[$claim.name] = $claim.value }
if (-not $claims.oid -or -not $claims.tid -or -not $claims.aud -or -not $claims.iss) {
    throw 'Required caller restrictions are missing.'
}
$token = Invoke-AzureCliJson -Arguments @(
    'account', 'get-access-token', '--resource', $claims.aud, '--tenant', $claims.tid
)
$callback = Invoke-AzureCliJson -Arguments @(
    'rest', '--method', 'post', '--url',
    "https://management.azure.com${WorkflowResourceId}/triggers/Manual/listCallbackUrl?api-version=2019-05-01",
    '--subscription', $subscription
)
$uri = [uri]$callback.value
if ($uri.Scheme -ne 'https' -or $uri.Query -match '(?i)(?:[?&])(?:sig|sp|sv)=') {
    throw 'Expected an HTTPS endpoint without SAS parameters.'
}
$body = @{ requestId = $RequestId.ToString() } | ConvertTo-Json -Compress
$response = Invoke-RestMethod -Method Post -Uri $uri -Headers @{
    Authorization = 'Bearer ' + $token.accessToken
} -ContentType 'application/json' -Body $body
if ($response.state -ne 'QueuedNotCompleted') { throw 'Request admission was not confirmed. Preserve the request ID before reconciliation.' }
[ordered]@{
    state = $response.state
    requestId = $response.requestId
    source = $response.source
    collectionDispatched = $response.collectionDispatched
    note = 'Admission only. Check the protected host receipt for processing completion. Reuse this request ID when reconciling; do not generate another.'
} | ConvertTo-Json
