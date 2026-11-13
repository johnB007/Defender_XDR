#Requires -Version 7.0
# Synthetic protocol fixtures. No Edge launch, cloud request or credentials.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
function Assert-True([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
. (Join-Path $PSScriptRoot 'ApiExplorer.Transport.ps1')
Add-Type -Path (Join-Path $PSScriptRoot 'ExplorerCdp.cs')
$a = 'a' * 64; $b = 'b' * 64
$portal = 'https://security.apps.mil'; $resource = 'https://api-gov.securitycenter.microsoft.us'
$url = "$resource/api/files/$a"
$direct = Get-ExplorerTemplate @{method='GET';url=$url} $a $portal $resource
$override = New-ExplorerOverride $direct @{requestId='pause';networkId='net';url=$url;method='GET';safe=$true} $b
Assert-True ($override.Count -eq 2 -and $override['url'] -ceq "$resource/api/files/$b") 'GET did not replace only the URL hash.'
Assert-True (-not $override.ContainsKey('headers') -and -not $override.ContainsKey('method')) 'Headers or method were overridden.'
$body = '{ "method" : "GET", "url" : "' + $url + '" }'
$post = Get-ExplorerTemplate @{method='POST';url="$portal/synthetic/proxy";postData=$body} $a $portal $resource
$override = New-ExplorerOverride $post @{requestId='pause';url=$post['url'];method='POST';postData=$body;safe=$true} $b
$rewritten = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($override['postData']))
Assert-True ($rewritten -ceq $body.Replace($a,$b) -and $override.Count -eq 2) 'POST bytes other than hash were changed.'
$unsafeBodies = @(
    ('{"method":"DELETE","url":"' + $url + '"}'),
    ('{"method":"GET","url":"' + $url + '","Authorization":"synthetic"}'),
    ('{"method":"GET","path":"/api/files/' + $a + '","token":"synthetic"}'),
    ('{"method":"GET","url":"' + $url + '?token=synthetic"}'),
    ('{"method":"GET","method":"GET","url":"' + $url + '"}'),
    ('{"method":"GET","url":"https://other.invalid/api/files/' + $a + '"}'),
    ('{"method":"GET","url":"/api/indicators/' + $a + '"}'),
    ('{"method":"GET","url":"' + $url + '","body":{}}')
)
Assert-True ($unsafeBodies.Count -eq 8) 'Unsafe fixture count is incorrect.'
foreach ($unsafe in $unsafeBodies) {
    $rejected = $false
    try { Get-ExplorerTemplate @{method='POST';url="$portal/synthetic/proxy";postData=$unsafe} $a $portal $resource | Out-Null }
    catch { $rejected = $true }
    Assert-True $rejected 'An unsafe or unknown POST envelope was accepted.'
}
# The production projector receives protocol events but never accesses request
# headers or returns them. Only exact safe file metadata and matched IDs survive.
$projector = [MdeHashExplorer.CdpClient]::new()
$projector.Configure($portal,$resource,$a,$b)
$raw = @{
    method='Network.requestWillBeSent'
    params=@{requestId='net';request=@{url=$url;method='GET';headers=@{Authorization='synthetic-auth-sentinel';Cookie='synthetic-cookie-sentinel'}}}
} | ConvertTo-Json -Depth 10 -Compress
$projector.Observe($raw)
$projector.Observe((@{method='Network.responseReceived';params=@{requestId='unrelated';response=@{url='https://other.invalid';status=200;mimeType='text/html'}}} | ConvertTo-Json -Depth 8 -Compress))
$projected = @($projector.Drain())
Assert-True ($projected.Count -eq 1) 'Unrelated response was retained.'
Assert-True ($projected[0] -notmatch 'sentinel|Authorization|Cookie|headers') 'Request credential fields were retained.'
$projector.Configure($portal,$resource,$a,$b)
$projector.Observe((@{method='Network.requestWillBeSent';params=@{requestId='unsafe';request=@{url="$portal/synthetic/proxy";method='POST';postData='{"method":"GET","token":"synthetic"}'}}} | ConvertTo-Json -Depth 8 -Compress))
Assert-True (@($projector.Drain()).Count -eq 0) 'Unsafe proxy data was retained.'
$projector.Dispose()

# Scripted CDP peer: the portal UI emits a request, Fetch rewrites the hash,
# and Network returns only that networkId. Response URL intentionally remains A.
function New-Fixture([string]$Mode = 'GET', [int]$Http = 200) {
    $c = [pscustomobject]@{
        Queue=[Collections.Generic.Queue[string]]::new()
        Calls=[Collections.Generic.List[hashtable]]::new()
        ClickTimes=[Collections.Generic.List[long]]::new()
        Intercepting=$false; Seeded=$false; Mode=$Mode; Http=$Http; Target=$a; Body=$body
        Stopped=$false; Mime='application/json'; Bytes=200
        Statuses=[Collections.Generic.Queue[int]]::new(); RetryAfter=''; LoadingFailures=0
    }
    $c | Add-Member ScriptMethod Configure {
        param($p,$r,$s,$t)
        $this.Queue.Clear(); $this.Seeded=$false; $this.Intercepting=$false; $this.Target=$t
    }
    $c | Add-Member ScriptMethod Drain { $out=$this.Queue.ToArray();$this.Queue.Clear();return ,$out }
    return $c
}
function Push-Event($Client, [hashtable]$Event) { $Client.Queue.Enqueue(($Event | ConvertTo-Json -Depth 10 -Compress)) }
function Push-Response($Client) {
    if ($Client.LoadingFailures -gt 0) {
        $Client.LoadingFailures--
        Push-Event $Client @{kind='Network.loadingFailed';requestId='network42';failed=$true}
        return
    }
    $http=if($Client.Statuses.Count){$Client.Statuses.Dequeue()}else{$Client.Http}
    Push-Event $Client @{kind='Network.responseReceived';requestId='network42';url=$url;status=$http;mimeType=$Client.Mime;retryAfter=$Client.RetryAfter}
    Push-Event $Client @{kind='Network.loadingFinished';requestId='network42';bytes=$Client.Bytes}
}
function Invoke-PageExpression($Client,[string]$Expression) {
    if ($Expression -like '*mdeLocalBridge*state()*') {
        if ($Client.Stopped) { return '{"identityConfirmed":true,"stopRequested":true}' }
        return '{"identityConfirmed":true,"stopRequested":false}'
    }
    if ($Expression -ceq (Get-ExplorerRunExpression)) {
        $Client.ClickTimes.Add([Environment]::TickCount64)
        Push-Event $Client @{kind='Fetch.requestPaused';requestId='preflight';networkId='pre';url=$url;method='OPTIONS'}
        $request = @{kind='Fetch.requestPaused';requestId='paused42';networkId='network42';url=$url;method='GET';safe=$true}
        if ($Client.Mode -eq 'POST') { $request['url']="$portal/synthetic/proxy";$request['method']='POST';$request['postData']=$body }
        Push-Event $Client $request
        return 'clicked'
    }
    throw 'Unexpected synthetic DOM expression.'
}
function Invoke-CdpCommand($Client,[string]$Method,[hashtable]$Parameters=@{}) {
    $Client.Calls.Add(@{method=$Method;params=$Parameters})
    switch ($Method) {
        'Fetch.enable' { $Client.Intercepting=$true }
        'Runtime.evaluate' {
            if (-not $Client.Intercepting -and -not $Client.Seeded) {
                $Client.Seeded=$true
                $event=@{kind='Network.requestWillBeSent';requestId='network42';url=$url;method='GET';safe=$true}
                if ($Client.Mode -eq 'POST') { $event['url']="$portal/synthetic/proxy";$event['method']='POST';$event['postData']=$body }
                Push-Event $Client $event
                Push-Response $Client
            }
        }
        'Fetch.continueRequest' {
            if ($Parameters['requestId'] -eq 'paused42') {
                if ($Parameters['url']) { $Client.Target=([uri]$Parameters['url']).Segments[-1] }
                elseif ($Parameters['postData']) {
                    $decoded=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Parameters['postData'])) | ConvertFrom-Json
                    $Client.Target=([uri]$decoded.url).Segments[-1]
                }
                Push-Response $Client
            }
        }
        'Network.getResponseBody' {
            Assert-True ($Parameters['requestId'] -ceq 'network42') 'Body was requested for an unrelated ID.'
            return @{base64Encoded=$false;body=(@{sha256=$Client.Target;determinationType='Malware';determinationValue='Synthetic only';size=1;isValidCertificate=$false}|ConvertTo-Json -Compress)}
        }
    }
    return @{}
}
$capturePeer=New-Fixture
$capture=Invoke-ExplorerExchange -Client $capturePeer -Sample $a -Hash $a -Portal $portal -Resource $resource -Capture -TimeoutSeconds 2
Assert-True ($capture['http'] -eq 200 -and $capture['template']['url'] -ceq $url) 'Initial single sample capture failed.'
$capturePeer=New-Fixture 'POST'
$capture=Invoke-ExplorerExchange -Client $capturePeer -Sample $a -Hash $a -Portal $portal -Resource $resource -Capture -TimeoutSeconds 2
Assert-True ($capture['template']['postData'] -ceq $body) 'Initial observed POST envelope capture failed.'
foreach ($mode in @('GET','POST')) {
    $peer=New-Fixture $mode
    $template=if($mode -eq 'GET'){$direct}else{$post}
    $response=Invoke-ExplorerExchange -Client $peer -Template $template -Sample $a -Hash $b -Portal $portal -Resource $resource -TimeoutSeconds 2
    Assert-True (($response['body']|ConvertFrom-Json).sha256 -ceq $b) 'Matched response did not contain rewritten hash.'
    $continuations=@($peer.Calls|Where-Object method -EQ 'Fetch.continueRequest')
    Assert-True ($continuations.Count -eq 2) 'Expected preflight pass through and one rewritten request.'
    Assert-True ($continuations[0]['params'].Count -eq 1) 'Preflight was modified.'
    Assert-True ($continuations[1]['params'].Count -eq 2 -and -not $continuations[1]['params'].ContainsKey('headers')) 'Request headers were overridden.'
    Assert-True (@($peer.Calls|Where-Object method -EQ 'Fetch.disable').Count -eq 1) 'Interception was not torn down.'
}
$peer=New-Fixture 'GET' 401
$response=Invoke-ExplorerExchange -Client $peer -Template $direct -Sample $a -Hash $a -Portal $portal -Resource $resource -TimeoutSeconds 2
Assert-True ($response['http'] -eq 401 -and @($peer.Calls|Where-Object method -EQ 'Network.getResponseBody').Count -eq 0) 'Unauthorized body was collected.'
foreach ($fault in @('Stop','HTML','Redirect','Size')) {
    $peer=New-Fixture
    switch ($fault) {
        Stop {$peer.Stopped=$true}
        HTML {$peer.Mime='text/html'}
        Redirect {$peer.Http=302}
        Size {$peer.Bytes=1048577}
    }
    $rejected=$false
    try { Invoke-ExplorerExchange -Client $peer -Template $direct -Sample $a -Hash $a -Portal $portal -Resource $resource -TimeoutSeconds 2 | Out-Null }
    catch { $rejected=$true }
    Assert-True $rejected "Failure fixture $fault did not stop."
    Assert-True (@($peer.Calls|Where-Object method -EQ 'Fetch.disable').Count -eq 1) "Failure fixture $fault did not tear down interception."
    Assert-True (@($peer.Calls|Where-Object method -EQ 'Network.getResponseBody').Count -eq 0) "Failure fixture $fault read an unsafe body."
}
$peer=New-Fixture
$clock=@{watch=[Diagnostics.Stopwatch]::StartNew();lastStart=-2500}
Invoke-ExplorerLookup -Client $peer -Template $direct -Hash $a -Clock $clock | Out-Null
Invoke-ExplorerLookup -Client $peer -Template $direct -Hash $b -Clock $clock | Out-Null
Assert-True ($peer.ClickTimes.Count -eq 2 -and ($peer.ClickTimes[1]-$peer.ClickTimes[0]) -ge 2500) 'API Explorer request starts were not spaced by at least 2500 ms.'
function New-VirtualClock {
    $watch=[pscustomobject]@{ticks=0L}
    $watch | Add-Member ScriptProperty ElapsedMilliseconds { $this.ticks+=100000L;return $this.ticks }
    return @{watch=$watch;lastStart=-2500}
}
$peer=New-Fixture 'GET' 429
$response=Invoke-ExplorerLookup -Client $peer -Template $direct -Hash $a -Clock (New-VirtualClock)
Assert-True ($response['http'] -eq 429 -and $peer.ClickTimes.Count -eq 4) '429 retry limit was not four total attempts.'
$peer=New-Fixture
foreach($status in @(429,503,200)){$peer.Statuses.Enqueue($status)}
$response=Invoke-ExplorerLookup -Client $peer -Template $direct -Hash $b -Clock (New-VirtualClock)
Assert-True ($response['http'] -eq 200 -and $peer.ClickTimes.Count -eq 3) '429 and 5xx recovery failed.'
$peer=New-Fixture
$peer.LoadingFailures=2
$response=Invoke-ExplorerLookup -Client $peer -Template $direct -Hash $b -Clock (New-VirtualClock)
Assert-True ($response['http'] -eq 200 -and $peer.ClickTimes.Count -eq 3) 'Confirmed loading failure recovery failed.'
$peer=New-Fixture 'GET' 429
$peer.RetryAfter='121'
$rejected=$false
try { Invoke-ExplorerLookup -Client $peer -Template $direct -Hash $a -Clock (New-VirtualClock) | Out-Null }
catch { $rejected=$true }
Assert-True ($rejected -and $peer.ClickTimes.Count -eq 1) 'Excess Retry After did not stop before another request.'
Write-Host 'synthetic API Explorer: passed, GET and POST capture and hash substitutions only, auth fields excluded, exact networkId correlation, preflight unchanged, stop and error teardown, real clock minimum 2500 ms, bounded retries verified'
