[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [guid]$ActionId,
    [ValidateRange(0, 24)]
    [int]$CommandIndex = 0,
    [Parameter(Mandatory)]
    [ValidatePattern('^/subscriptions/[0-9a-fA-F-]+/resourceGroups/[^/]+/providers/Microsoft.Logic/workflows/[^/]+$')]
    [string]$WorkflowResourceId,
    [switch]$WaitForCompletion,
    [string]$Python = 'C:\Program Files\Microsoft SDKs\Azure\CLI2\python.exe'
)

$ErrorActionPreference = 'Stop'
function Invoke-AzureCliJson {
    param([string[]]$Arguments)
    $result = & $Python -IB -m azure.cli @Arguments --only-show-errors --output json
    if ($LASTEXITCODE -ne 0) { throw 'Azure CLI request failed. Check identity and resource access.' }
    ($result -join "`n") | ConvertFrom-Json
}

$subscription = $WorkflowResourceId.Split('/')[2]
$resourceUri = "https://management.azure.com${WorkflowResourceId}"
$workflow = Invoke-AzureCliJson @('rest', '--method', 'GET', '--url',
    "${resourceUri}?api-version=2019-05-01", '--subscription', $subscription)
if ($workflow.properties.state -ne 'Enabled') { throw 'The copy workflow is disabled.' }
$controls = $workflow.properties.accessControl.triggers
if ($controls.sasAuthenticationPolicy.state -ne 'Disabled') {
    throw 'Request SAS authentication must remain disabled.'
}
$policies = @($controls.openAuthenticationPolicies.policies.PSObject.Properties)
if ($policies.Count -ne 1 -or $policies[0].Value.type -ne 'AAD') {
    throw 'Exactly one restricted Entra policy is required.'
}
$claims = @{}
foreach ($claim in $policies[0].Value.claims) { $claims[$claim.name] = $claim.value }
if (-not $claims.oid -or -not $claims.tid -or -not $claims.aud -or -not $claims.iss) {
    throw 'Required caller restrictions are missing.'
}
$token = Invoke-AzureCliJson @('account', 'get-access-token', '--resource', $claims.aud,
    '--tenant', $claims.tid)
$callback = Invoke-AzureCliJson @('rest', '--method', 'POST', '--url',
    "${resourceUri}/triggers/manual/listCallbackUrl?api-version=2019-05-01",
    '--subscription', $subscription)
$uri = [uri]$callback.value
if ($uri.Scheme -ne 'https' -or $uri.Query -match '(?i)(?:[?&])(?:sig|sp|sv)=') {
    throw 'Expected an HTTPS callback without SAS parameters.'
}
$response = Invoke-WebRequest -Method POST -Uri $uri -Headers @{
    Authorization = 'Bearer ' + $token.accessToken
} -ContentType 'application/json' -Body (@{
    actionId = $ActionId.ToString()
    commandIndex = $CommandIndex
} | ConvertTo-Json -Compress)
$runId = $response.Headers['x-ms-workflow-run-id'] | Select-Object -First 1
if (-not $runId) { throw 'No workflow run ID was returned. Reconcile run history before retrying.' }
$status = 'Accepted'
if ($WaitForCompletion) {
    $deadline = [DateTime]::UtcNow.AddMinutes(25)
    do {
        Start-Sleep -Seconds 10
        $run = Invoke-AzureCliJson @('rest', '--method', 'GET', '--url',
            "${resourceUri}/runs/${runId}?api-version=2019-05-01", '--subscription', $subscription)
        $status = $run.properties.status
    } while ($status -in @('Running', 'Waiting') -and [DateTime]::UtcNow -lt $deadline)
    if ($status -ne 'Succeeded') {
        throw "Workflow run $runId has status $status. Inspect restricted run history; do not repeat collection."
    }
}
[ordered]@{
    runId = $runId
    status = $status
    actionId = $ActionId.ToString()
    commandIndex = $CommandIndex
    note = 'One existing MDE transport object only. No endpoint command or original archive hash verification.'
} | ConvertTo-Json
