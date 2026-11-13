# Pure request recognition plus a bounded CDP state machine. Dot sourced by launcher.
# No guessed proxy URL, request headers, cookies, or stored credentials are used.
function Assert-ExplorerHash([string]$Hash) {
    if ($Hash -cnotmatch '^(?:[a-f0-9]{40}|[a-f0-9]{64})$') { throw 'Explorer invalid hash.' }
}
function Get-ExplorerTemplate {
    param([hashtable]$Request, [string]$Sample, [string]$Portal, [string]$Resource)
    Assert-ExplorerHash $Sample
    $url = [string]$Request['url']
    if ($Request['method'] -ceq 'GET' -and $url -ceq "$Resource/api/files/$Sample" -and
        -not $Request['postData']) {
        return @{ method = 'GET'; url = $url; sample = $Sample; portal = $Portal; resource = $Resource; postData = '' }
    }
    if ($Request['method'] -cne 'POST') { throw 'Explorer only a supported file GET or recognized GET proxy envelope is allowed.' }
    $u = [uri]$url
    if ($u.GetLeftPart([UriPartial]::Authority) -cne $Portal -or $u.UserInfo -or $u.Query -or $u.Fragment -or
        $u.AbsolutePath -cnotmatch '^/(?:[A-Za-z][A-Za-z0-9_-]{0,47}|[0-9]{1,8})(?:/(?:[A-Za-z][A-Za-z0-9_-]{0,47}|[0-9]{1,8}))*$' -or
        $u.AbsolutePath -match 'auth|token|login|signin|logout|secret|password|credential') {
        throw 'Explorer unsafe observed proxy URL.'
    }
    $body = [string]$Request['postData']
    if ([Text.Encoding]::UTF8.GetByteCount($body) -gt 16384) { throw 'Explorer proxy body exceeds bound.' }
    # JsonDocument preserves and counts duplicate property names instead of silently
    # normalizing them. Only two explicit string fields are accepted.
    $doc = [Text.Json.JsonDocument]::Parse($body)
    try {
        if ($doc.RootElement.ValueKind -ne [Text.Json.JsonValueKind]::Object) { throw 'Explorer unknown proxy envelope.' }
        $props = @($doc.RootElement.EnumerateObject())
        $methods = @($props | Where-Object Name -CEQ 'method')
        $targets = @($props | Where-Object { $_.Name -ceq 'url' -or $_.Name -ceq 'path' })
        if ($props.Count -ne 2 -or $methods.Count -ne 1 -or $targets.Count -ne 1 -or
            $methods[0].Value.ValueKind -ne [Text.Json.JsonValueKind]::String -or
            $targets[0].Value.ValueKind -ne [Text.Json.JsonValueKind]::String -or
            $methods[0].Value.GetString() -cne 'GET' -or
            $targets[0].Value.GetString() -cnotin @("$Resource/api/files/$Sample", "/api/files/$Sample") -or
            ([regex]::Matches($body, [regex]::Escape($Sample))).Count -ne 1) {
            throw 'Explorer unknown or unsafe proxy envelope. Only explicit method GET and one exact file url or path are accepted.'
        }
    } finally { $doc.Dispose() }
    return @{ method = 'POST'; url = $url; sample = $Sample; portal = $Portal; resource = $Resource; postData = $body }
}
function New-ExplorerOverride {
    param([hashtable]$Template, [hashtable]$Paused, [string]$Hash)
    Assert-ExplorerHash $Hash
    # Do not project or consult Paused.request.headers. Only already sanitized metadata.
    if ($Paused['safe'] -ne $true -or $Paused['method'] -cne $Template['method'] -or $Paused['url'] -cne $Template['url'] -or
        $Paused['redirect'] -or $Paused['responseStage'] -or
        [string]$Paused['postData'] -cne [string]$Template['postData']) {
        throw 'Explorer paused request no longer matches the observed file request.'
    }
    $p = @{ requestId = [string]$Paused['requestId'] }
    if ($Template['method'] -ceq 'GET') {
        $p['url'] = "$($Template['resource'])/api/files/$Hash"
    } else {
        # All original whitespace, field spelling and unrelated bytes are preserved.
        $replacement = ([string]$Template['postData']).Replace([string]$Template['sample'], $Hash)
        $p['postData'] = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($replacement))
    }
    return $p
}
function Get-ExplorerRunExpression {
    return @'
(() => {
  const visible = [...document.querySelectorAll('button,[role="button"]')].filter(b =>
    b.textContent.trim().replace(/\s+/g, ' ') === 'Run query' &&
    b.getClientRects().length && getComputedStyle(b).visibility !== 'hidden' &&
    getComputedStyle(b).display !== 'none');
  if (visible.length !== 1) return 'ambiguous';
  const b = visible[0];
  if (b.disabled || b.getAttribute('aria-disabled') === 'true') return 'disabled';
  b.click(); return 'clicked';
})()
'@
}
function Assert-ExplorerActive {
    param([object]$Client)
    $s = Invoke-PageExpression $Client 'JSON.stringify(document.getElementById("mde-local-hash-validator")?.mdeLocalBridge?.state() ?? null)' |
        ConvertFrom-Json -AsHashtable
    if (-not $s -or -not $s['identityConfirmed'] -or $s['stopRequested']) {
        throw 'Explorer stopped or manual identity confirmation lost.'
    }
}
function Invoke-ExplorerExchange {
    param([object]$Client, [hashtable]$Template, [string]$Sample, [string]$Hash,
        [string]$Portal, [string]$Resource, [switch]$Capture, [switch]$ManualRunQuery,
        [ValidateRange(1, 120)][int]$TimeoutSeconds = 30)
    Assert-ExplorerHash $Sample
    Assert-ExplorerHash $Hash
    $Client.Configure($Portal, $Resource, $Sample, $Hash)
    $networkId = ''; $response = $null; $finished = $false; $rewritten = $false
    $observed = $null; $pausedId = ''
    try {
        if (-not $Capture) {
            # Exact observed URL only. No wildcard API sweep and no auth interception.
            Invoke-CdpCommand $Client 'Fetch.enable' @{ patterns = @(@{ urlPattern = $Template['url']; requestStage = 'Request' }) } | Out-Null
            Assert-ExplorerActive $Client
            if ($ManualRunQuery) {
                Write-Host 'Click the unchanged API Explorer Run query button now. Only the observed file request can be rewritten.'
            } else {
                $clickDeadline = [datetime]::UtcNow.AddSeconds(15)
                do {
                    $clicked = Invoke-PageExpression $Client (Get-ExplorerRunExpression)
                    if ($clicked -eq 'clicked') { break }
                    if ($clicked -eq 'ambiguous') { throw 'Explorer Run query button is absent or ambiguous. Use ManualRunQuery with normal portal actions.' }
                    Assert-ExplorerActive $Client
                    Start-Sleep -Milliseconds 100
                } while ([datetime]::UtcNow -lt $clickDeadline)
                if ($clicked -ne 'clicked') { throw 'Explorer Run query button stayed disabled.' }
            }
        }
        $deadline = [datetime]::UtcNow.AddSeconds($TimeoutSeconds)
        while ([datetime]::UtcNow -lt $deadline) {
            # Pump the websocket without subscribing to Runtime or unrelated page events.
            Invoke-CdpCommand $Client 'Runtime.evaluate' @{ expression = 'true'; returnByValue = $true } | Out-Null
            foreach ($raw in $Client.Drain()) {
                $e = $raw | ConvertFrom-Json -AsHashtable
                if ($e['kind'] -eq 'Fetch.requestPaused') {
                    $pausedId = [string]$e['requestId']
                    if ($e['method'] -eq 'OPTIONS' -or $e['url'] -cne $Template['url'] -or
                        $e['method'] -cne $Template['method']) {
                        Invoke-CdpCommand $Client 'Fetch.continueRequest' @{ requestId = $pausedId } | Out-Null
                        $pausedId = ''; continue
                    }
                    if ($rewritten) {
                        # Do not alter another portal request, even to the same endpoint.
                        Invoke-CdpCommand $Client 'Fetch.continueRequest' @{ requestId = $pausedId } | Out-Null
                        $pausedId = ''
                        throw 'Explorer issued multiple requests for one Run query. Stopped.'
                    }
                    $override = New-ExplorerOverride $Template $e $Hash
                    if (-not $e['networkId']) { throw 'Explorer no networkId for exact response correlation.' }
                    $networkId = [string]$e['networkId']
                    Invoke-CdpCommand $Client 'Fetch.continueRequest' $override | Out-Null
                    $pausedId = ''; $rewritten = $true
                } elseif ($e['kind'] -eq 'Network.requestWillBeSent') {
                    if ($e['redirect'] -and $e['requestId'] -eq $networkId) { throw 'Explorer redirects are not accepted.' }
                    if ($Capture -and $e['safe']) {
                        if ($networkId) { throw 'Explorer ambiguous initial file requests. Repeat a single sample query.' }
                        $observed = Get-ExplorerTemplate $e $Sample $Portal $Resource
                        $networkId = [string]$e['requestId']
                    }
                } elseif ($e['requestId'] -eq $networkId -and $networkId) {
                    if ($e['kind'] -eq 'Network.responseReceived') {
                        $response = $e
                        if ($e['status'] -in @(301, 302, 303, 307, 308)) { throw 'Explorer redirects are not accepted.' }
                        if ([string]$e['mimeType'] -match 'html') { throw 'Explorer HTML or sign in response. Stopped.' }
                    } elseif ($e['kind'] -eq 'Network.loadingFinished') {
                        if ($e['bytes'] -gt 1048576) { throw 'Explorer response exceeds one MiB.' }
                        $finished = $true
                    } elseif ($e['kind'] -eq 'Network.loadingFailed') { throw 'Explorer browser request failed.' }
                }
            }
            Assert-ExplorerActive $Client
            if ($finished -and $response) {
                $http = [int]$response['status']
                $result = @{ http = $http; body = ''; retryAfter = $response['retryAfter']; template = $observed }
                if ($http -eq 200) {
                    if ([string]$response['mimeType'] -notmatch '^(application/(?:[\w.-]+\+)?json|text/json)$') {
                        throw 'Explorer response is not recognized JSON.'
                    }
                    $body = Invoke-CdpCommand $Client 'Network.getResponseBody' @{ requestId = $networkId }
                    $text = if ($body['base64Encoded']) {
                        [Text.UTF8Encoding]::new($false, $true).GetString([Convert]::FromBase64String($body['body']))
                    } else { [string]$body['body'] }
                    if ([Text.Encoding]::UTF8.GetByteCount($text) -gt 1048576) { throw 'Explorer response exceeds one MiB.' }
                    $result['body'] = $text
                }
                return $result
            }
            Start-Sleep -Milliseconds 100
        }
        throw 'Explorer timed out waiting for the single matching file response.'
    } finally {
        if ($pausedId) {
            try { Invoke-CdpCommand $Client 'Fetch.failRequest' @{ requestId = $pausedId; errorReason = 'Aborted' } | Out-Null } catch { }
        }
        if (-not $Capture) { try { Invoke-CdpCommand $Client 'Fetch.disable' | Out-Null } catch { } }
    }
}
function Wait-ExplorerSlot {
    param([object]$Client, [hashtable]$Clock, [int]$Delay = 0)
    $waitUntil = [math]::Max($Clock['lastStart'] + 2500, $Clock['watch'].ElapsedMilliseconds + $Delay)
    while ($Clock['watch'].ElapsedMilliseconds -lt $waitUntil) {
        Assert-ExplorerActive $Client
        Start-Sleep -Milliseconds 100
    }
    Assert-ExplorerActive $Client
    $Clock['lastStart'] = $Clock['watch'].ElapsedMilliseconds
}
function Invoke-ExplorerLookup {
    param([object]$Client, [hashtable]$Template, [string]$Hash, [hashtable]$Clock,
        [switch]$ManualRunQuery)
    $delay = 0
    for ($attempt = 0; $attempt -le 3; $attempt++) {
        Wait-ExplorerSlot $Client $Clock ([int]$delay)
        try {
            $result = Invoke-ExplorerExchange -Client $Client -Template $Template -Sample $Template['sample'] -Hash $Hash `
                -Portal $Template['portal'] -Resource $Template['resource'] -ManualRunQuery:$ManualRunQuery
        } catch {
            $Clock['lastStart'] = $Clock['watch'].ElapsedMilliseconds
            if ($_.Exception.Message -ceq 'Explorer browser request failed.' -and $attempt -lt 3) {
                $delay = 2500 * [math]::Pow(2, $attempt); continue
            }
            throw
        }
        # Completion is a conservative start reference when the UI was disabled.
        $Clock['lastStart'] = $Clock['watch'].ElapsedMilliseconds
        if ($result['http'] -eq 429 -or ($result['http'] -ge 500 -and $result['http'] -le 599)) {
            if ($attempt -eq 3) { return $result }
            $delay = [math]::Min(30000, 2500 * [math]::Pow(2, $attempt))
            if ($result['retryAfter']) {
                $value = [string]$result['retryAfter']
                $seconds = 0.0; $date = [datetimeoffset]::MinValue
                if ([double]::TryParse($value, [ref]$seconds) -and $seconds -ge 0) { $delay = [math]::Max($delay, $seconds * 1000) }
                elseif ([datetimeoffset]::TryParse($value, [ref]$date)) { $delay = [math]::Max($delay, ($date - [datetimeoffset]::UtcNow).TotalMilliseconds) }
                else { throw 'Explorer invalid Retry After.' }
            }
            if ($delay -gt 120000) { throw 'Explorer Retry After exceeds two minute bound.' }
            continue
        }
        return $result
    }
}
