#Requires -Version 7.0
<#
.SYNOPSIS
Open an isolated Edge session and enrich a separate hash CSV through a probed portal GET.
.DESCRIPTION
Reads a portal CSV locally. Opens a new Edge profile with loopback DevTools.
Defaults to DoD IL5 with the security.apps.mil portal and Government file API.
Requires manual account and tenant confirmation. Default API Explorer mode then
uses one Start validation action to prepare the full URL GET, capture and prove
a replay, process the CSV and save results. Unrecognized controls fail closed.
DirectGet remains an explicitly selected manual mode.
Never acquires tokens or changes indicators.
The source CSV is never overwritten. Only this run's new output CSV is updated.
.PARAMETER UserPrincipalName
Requests this account using login_hint and prompt=login on top-level Microsoft
authorization GET requests for the selected cloud. A fresh normal profile is
process isolation, not identity verification or a way to disable Windows SSO.
Complete sign in and MFA normally. Organizational policy still applies.
The account and tenant shown inside Defender must be confirmed before lookups.
.PARAMETER Cloud
Defaults to DoD IL5. Commercial endpoints require an explicit -Cloud Commercial.
.PARAMETER ManualRunQuery
Requires a manual Run query click for replay and later lookups. Initial API
Explorer setup still requires the recognized form and performs its own click.
Not a workaround for an unrecognized or ambiguous initial form.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputPath,
    [Parameter(Mandatory)][guid]$TenantId,
    [Parameter(Mandatory)][ValidatePattern('^[^@\s]+@[^@\s]+$')][string]$UserPrincipalName,
    [ValidateSet('DoD', 'Commercial')][string]$Cloud = 'DoD',
    [ValidateSet('ApiExplorer', 'DirectGet')][string]$Transport = 'ApiExplorer',
    [switch]$ManualRunQuery,
    [ValidateRange(60, 1800)][int]$LoginTimeoutSeconds = 600,
    [ValidateRange(1, 24)][int]$SessionHours = 8
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:DiagnosticStage = 'Startup'
$script:ExplorerCaptureTrigger = $null

function New-LauncherException {
    param([string]$Code, [Exception]$InnerException = $null)
    $exception = [InvalidOperationException]::new('Local launcher operation failed.', $InnerException)
    $exception.Data['MdeDiagnosticCode'] = $Code
    return $exception
}
function New-ExplorerHttpException {
    param([ValidateRange(100, 599)][int]$HttpStatus)
    $code = switch ($HttpStatus) {
        401 { 'ExplorerUnauthorized' }
        403 { 'ExplorerForbidden' }
        404 { 'ExplorerFileNotFound' }
        429 { 'ExplorerRateLimited' }
        default { if ($HttpStatus -ge 500) { 'ExplorerServiceFailure' } else { 'ExplorerHttpFailure' } }
    }
    $exception = New-LauncherException $code
    $exception.Data['MdeHttpStatus'] = $HttpStatus
    return $exception
}
function Get-SafeLauncherDiagnostic {
    param([Management.Automation.ErrorRecord]$Record, [string]$Stage)
    # Never emit exception messages, ErrorDetails, parameters, paths, URLs,
    # script source lines, protocol payloads, response bodies, or stack traces.
    $tips = @{
        Environment='Use PowerShell 7 on Windows.'
        DependencyCheck='Keep ApiExplorer.Transport.ps1, ExplorerCdp.cs and hash-validator.js beside the launcher. Check that they are files, not saved web pages.'
        DependencyLoad='Check the syntax and approved execution policy for the adjacent transport helper. Do not bypass policy.'
        InputInspect='Check InputPath exists, is readable, and identifies a CSV file.'
        OutputValidation='Use OutputPath for a new separate .csv in an existing writable directory.'
        ReadEngine='Check the adjacent hash-validator.js exists and is readable.'
        ReadCsv='Check the input file is readable and has a supported text encoding. Keep the original unchanged.'
        ResolveEdge='Check Microsoft Edge is installed in its normal approved location.'
        CompileCdp='Use an approved PowerShell 7 runtime and the matching complete ExplorerCdp.cs. Check the compiler codes below.'
        ReserveOutput='Choose a new OutputPath. Check directory write access, file locks and Controlled Folder Access policy.'
        CreateProfile='Check access to the current process temporary directory and available disk space.'
        BindLoopback='Check local loopback socket permission and endpoint security policy. No cloud connection was attempted by this step.'
        LaunchEdge='Check Edge installation and application control policy. No policy bypass is attempted.'
        DiscoverDevTools='Check whether the isolated Edge window opened and whether approved policy permits loopback remote debugging.'
        ConnectDevTools='Check whether approved local policy permits the Edge loopback WebSocket. Do not change cloud authentication.'
        AccountSelection='Use the matching launcher and ExplorerCdp.cs. Account selection requires approved CDP support for top-level authorization GET requests in the selected cloud.'
        EndAccountSelection='Account selection teardown failed. No identity approval or lookup is allowed. Retain the matching runtime files.'
        NavigatePortal='Check the isolated browser and the selected cloud. No token fallback is attempted.'
        AwaitPortal='Complete normal sign in in the isolated window. Check that the selected portal is accessible under approved policy.'
        ConfirmIdentity='Verify the exact current account and tenant ID manually inside Defender, or cancel.'
        InjectEngine='Check that the matching JavaScript file is intact and that the selected portal permits this local workflow.'
        LoadCsv='Check CSV headers, quoting and column counts. Do not share source rows or file intelligence.'
        ExplorerSetup='Check the reflected browser identity and whether the CSV has a valid SHA1 or SHA256 row. No hash pasting is required.'
        ExplorerCapture='The automatic sample request failed before batch validation. Retain the checkpoint and report the sanitized category and HTTP status. Pending rows are not lookup results.'
        ExplorerValidate='The sample response must be JSON with matching hash identity and recognized root file intelligence.'
        ExplorerReplay='Check the unchanged Explorer sample query and the single visible Run query button. Unsupported response or proxy schemas stop the run.'
        ExplorerApprove='Check manual identity confirmation and the visible panel.'
        ProcessCsv='Check the visible panel, unchanged Explorer query and read access. Retain the last checkpoint.'
        Checkpoint='Check output disk space, access and file locks. Earlier checkpoints may remain.'
        QuitInput='This host may not provide console key input. Use the visible Stop control in an interactive host.'
        FinalCheckpoint='Final checkpoint could not be saved. Retain earlier checkpoints and any browser download.'
        CloseBrowser='Close only this invocation isolated Edge window if it remains open.'
        ProfileCleanup='Close this invocation isolated browser. Its temporary profile may need approved local cleanup.'
        DisposeOutput='Check the saved output file. A final flush or close failed.'
        Startup='Check the complete matching local bundle and supported PowerShell runtime.'
    }
    if (-not $tips.ContainsKey($Stage)) { $Stage = 'Startup' }
    $known = @{
        MissingDependency='Keep all three support files beside this launcher. Nothing was launched.'
        MissingInput='Input file does not exist. Correct InputPath to the actual existing CSV. Nothing was launched and no report was created.'
        DependencySyntax='The adjacent PowerShell transport helper has syntax errors. Replace it with the matching reviewed file.'
        CdpCompilation='The local C# transport did not compile. Use the compiler codes and approved PowerShell version to identify the missing or incompatible reference.'
        ProtocolJson='Edge returned invalid JSON protocol data. Check local debugging, proxy interception and the matching runtime files.'
        ProtocolShape='Edge returned an unexpected protocol structure. Check Edge compatibility and the matching runtime files.'
        ProtocolRejected='Edge rejected a CDP command. Check the numeric protocol code and approved Edge debugging support.'
        BrowserScriptRejected='The browser rejected the local expression. Use the stage to identify script loading, CSV parsing or file schema validation. No raw browser exception is printed.'
        OutputSameAsInput='OutputPath must be a separate new file. The source CSV was not changed.'
        OutputExists='OutputPath already exists. Choose a new file. Nothing was overwritten.'
        InputInvalid='Input must be a CSV file no larger than five MiB.'
        OutputInvalid='OutputPath must end in .csv in an existing directory.'
        EdgeMissing='Microsoft Edge was not found in the normal approved locations.'
        DevToolsUnavailable='Edge did not expose a usable local blank page. Check whether it opened and whether remote debugging is permitted by approved policy.'
        PortalUnavailable='The selected portal did not become ready. Complete normal sign in or check approved portal access.'
        AccountSelectionNotObserved='No supported top-level authorization GET was targeted. A ready portal or fresh profile does not prove the requested identity. No hash lookup or output was created. Do not change SSO or device policy to force this workflow.'
        AccountSelectionFailed='Interactive account selection failed. No identity approval or lookup is allowed. No credentials or policy fallback is attempted.'
        AccountMismatch='The manually confirmed Defender account did not match. No hash lookup was attempted. No output CSV created by this invocation.'
        TenantMismatch='The manually confirmed Defender tenant ID did not match. No hash lookup was attempted. No output CSV created by this invocation.'
        NoEligibleHashes='The CSV contains no eligible SHA1 or SHA256 rows after hash and indicator type validation. No API query was issued. Retain the source unchanged and review the local report.'
        IdentityNotConfirmed='The browser identity state is missing, unconfirmed or stopped. The controller reflects successful console account and tenant verification; standalone browser use still requires its identity checkbox.'
        ExplorerControlsUnavailable='API Explorer request controls are absent, ambiguous or changed. No sample query was clicked. This portal version requires a reviewed form adapter; no manual setup fallback is attempted.'
        ExplorerStartRefused='Validation did not start or was stopped. No further lookup is allowed. Retain the saved checkpoint; pending rows are not lookup results.'
        ExplorerUnauthorized='The file API returned HTTP 401. The portal session was not authorized for this request. Check approved session access; no token or credential fallback is attempted.'
        ExplorerForbidden='The file API returned HTTP 403. Check the confirmed account file API read permissions and RBAC through approved administration. No permission or account change is attempted.'
        ExplorerFileNotFound='Setup or replay returned HTTP 404 without matching file intelligence. This is not a clean verdict. Batch requires a matching HTTP 200 sample and replay; pending rows remain unprocessed.'
        ExplorerRateLimited='The file API returned HTTP 429. Retain the checkpoint and retry later under approved service limits. Do not repeatedly restart requests.'
        ExplorerServiceFailure='The file API returned a server error. Retain the checkpoint and retry after service recovery. Pending rows were not evaluated.'
        ExplorerHttpFailure='The file API returned an unsuccessful HTTP status before batch validation. Retain the checkpoint and report the numeric status; do not share response bodies or credentials.'
    }
    $exact = @{
        'This entry point requires Windows and Microsoft Edge.'='Environment'
        'Input must be a CSV file no larger than five MiB.'='InputInvalid'
        'OutputPath must be a separate new CSV file, not the input.'='OutputSameAsInput'
        'OutputPath must end in .csv in an existing directory.'='OutputInvalid'
        'OutputPath already exists. Choose a new file. Nothing was overwritten.'='OutputExists'
        'Microsoft Edge was not found. No browser or API request was started.'='EdgeMissing'
        'Edge did not expose a local blank page. Debugging may be blocked by policy.'='DevToolsUnavailable'
        'Timed out waiting for the selected portal. No hash lookup was attempted.'='PortalUnavailable'
        'The manually confirmed account did not match. No hash lookup was attempted.'='AccountMismatch'
        'The manually confirmed tenant did not match. No hash lookup was attempted.'='TenantMismatch'
        'Explorer stopped or manual identity confirmation lost.'='IdentityNotConfirmed'
    }
    $chain = [Collections.Generic.List[Exception]]::new()
    $ex = $Record.Exception
    while ($ex -and $chain.Count -lt 8) { $chain.Add($ex); $ex = $ex.InnerException }
    $code = 'RuntimeFailure'; $native = ''; $socket = ''; $protocol = ''; $compiler = ''; $httpStatus = ''
    foreach ($item in $chain) {
        $tag = [string]$item.Data['MdeDiagnosticCode']
        if ($known.ContainsKey($tag)) { $code = $tag; break }
    }
    if ($code -eq 'RuntimeFailure' -and $exact.ContainsKey($Record.Exception.Message)) { $code = $exact[$Record.Exception.Message] }
    $names = @($chain | ForEach-Object { $_.GetType().Name })
    if ($code -eq 'RuntimeFailure') {
        $code = if ($names -match 'PSSecurityException|SecurityException|UnauthorizedAccessException') { 'AccessDenied' }
            elseif ($names -match 'DecoderFallbackException') { 'InputEncoding' }
            elseif ($names -match 'FileNotFoundException|DirectoryNotFoundException|ItemNotFoundException') { 'MissingFile' }
            elseif ($Stage -eq 'CompileCdp') { 'CdpCompilation' }
            elseif ($names -match 'WebSocketException') { 'DevToolsWebSocket' }
            elseif ($names -match 'SocketException') { 'LoopbackSocket' }
            elseif ($names -match 'Win32Exception') { 'ProcessStart' }
            elseif ($names -match 'JsonException|JsonReaderException') { 'InvalidJson' }
            elseif ($names -match 'TaskCanceledException|OperationCanceledException|TimeoutException') { 'TimeoutOrCancelled' }
            elseif ($Record.FullyQualifiedErrorId -match 'PropertyNotFound|MethodNotFound|VariableIsUndefined') { 'ScriptCompatibility' }
            elseif ($names -match 'IOException') { 'FileIo' }
            elseif ($names -match 'ArgumentException|ArgumentNullException|NotSupportedException') { 'InvalidArgument' }
            else { 'RuntimeFailure' }
    }
    if ($code -eq 'MissingFile' -and $Stage -eq 'InputInspect') { $code = 'MissingInput' }
    foreach ($item in $chain) {
        if ($item -is [ComponentModel.Win32Exception]) { $native = [string]$item.NativeErrorCode }
        if ($item -is [Net.Sockets.SocketException]) { $socket = [string]$item.SocketErrorCode }
        if ($item.Data.Contains('MdeProtocolCode') -and $item.Data['MdeProtocolCode'] -is [int]) { $protocol = [string]$item.Data['MdeProtocolCode'] }
        if ($item.Data.Contains('MdeHttpStatus') -and $item.Data['MdeHttpStatus'] -is [int] -and
            $item.Data['MdeHttpStatus'] -ge 100 -and $item.Data['MdeHttpStatus'] -le 599) {
            $httpStatus = [string]$item.Data['MdeHttpStatus']
        }
    }
    if ($Stage -eq 'CompileCdp') {
        # Compiler output may include file paths and source excerpts. Extract codes only.
        $text = ($chain | ForEach-Object Message) -join "`n"
        if ($Record.ErrorDetails) { $text += "`n" + $Record.ErrorDetails.Message }
        $compiler = (([regex]::Matches($text, '\bCS\d{4}\b') | ForEach-Object Value | Select-Object -Unique -First 8) -join ',')
    }
    $tip = if ($known.ContainsKey($code)) { $known[$code] } else { $tips[$Stage] }
    if ($code -eq 'InputEncoding') { $tip = 'The input is not decodable with the selected strict text reader. Export a separate UTF8 CSV copy through an approved editor. Do not overwrite the source.' }
    if ($code -eq 'ScriptCompatibility') { $tip = 'A required property, variable or method was missing. Report this stage and line with the PowerShell version; do not send raw error text.' }
    $typeName = if ($names.Count -and $names[-1] -match '^[A-Za-z][A-Za-z0-9]{0,63}$') { $names[-1] } else { 'Exception' }
    $line = 0
    $scriptName = 'PowerShell'
    if ($Record.InvocationInfo) {
        $line = [int]$Record.InvocationInfo.ScriptLineNumber
        $leaf = [IO.Path]::GetFileName([string]$Record.InvocationInfo.ScriptName)
        if ($leaf -in @('Invoke-EdgeHashValidation.ps1','ApiExplorer.Transport.ps1')) { $scriptName = $leaf }
    }
    [pscustomobject]@{
        Stage=$Stage; Category=$code; Script=$scriptName; Line=$line; Type=$typeName
        HResult=('0x{0:X8}' -f $Record.Exception.HResult)
        NativeCode=$native; SocketCode=$socket; ProtocolCode=$protocol; CompilerCodes=$compiler; HttpStatus=$httpStatus
        PowerShell=$PSVersionTable.PSVersion.ToString(); Action=$tip
    }
}
function Write-SafeLauncherWarning {
    param([Management.Automation.ErrorRecord]$Record, [string]$Stage)
    $d = Get-SafeLauncherDiagnostic $Record $Stage
    $extra = ''
    foreach ($key in @('NativeCode','SocketCode','ProtocolCode','CompilerCodes','HttpStatus')) {
        if ($d.$key -ne '') { $extra += " $key=$($d.$key)." }
    }
    Write-Warning "Stage=$($d.Stage). Category=$($d.Category). Line=$($d.Line). Type=$($d.Type). HResult=$($d.HResult). PowerShell=$($d.PowerShell).$extra Action: $($d.Action)"
    Write-Verbose "Script=$($d.Script). Stage=$($d.Stage). ErrorCategory=$($d.Category). ExceptionType=$($d.Type). Line=$($d.Line).$extra"
}

# Edge executable discovery, loopback port selection, isolated launch and CDP
# command framing are adapted from Get-CustomDetections.ps1. This PS7 transport
# projects only matching file metadata and never accesses request auth headers.
function Resolve-EdgeExecutable {
    foreach ($root in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA)) {
        if ($root) {
            $candidate = Join-Path $root 'Microsoft\Edge\Application\msedge.exe'
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        }
    }
    throw 'Microsoft Edge was not found. No browser or API request was started.'
}
function Get-AvailableTcpPort {
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    try { $listener.Start(); return $listener.LocalEndpoint.Port }
    finally { $listener.Stop() }
}
function Initialize-CdpType {
    if ('MdeHashExplorer.CdpClient' -as [type]) { return }
    Add-Type -Path (Join-Path $PSScriptRoot 'ExplorerCdp.cs') -WarningAction SilentlyContinue
}
function Initialize-AccountSelectionType {
    if ('MdeHashAccountSelection.SignInClient' -as [type]) { return }
    # Kept in this PS file so account selection needs ONE runtime replacement.
    # A short lived CDP connection handles only interactive sign in. After
    # Fetch.disable it disconnects, then the unchanged file transport attaches.
    Add-Type -WarningAction SilentlyContinue -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading;
namespace MdeHashAccountSelection {
    public sealed class SignInClient : IDisposable {
        private readonly ClientWebSocket socket = new ClientWebSocket();
        private string authUser = "", authHost = "", authFrame = "";
        private DateTime authenticationDeadline;
        private int id;
        public int TargetedAuthorizationRequests { get; private set; }
        public bool AuthenticationFailed { get; private set; }
        public void Connect(string url) {
            using (var limit = new CancellationTokenSource(30000))
                socket.ConnectAsync(new Uri(url), limit.Token).GetAwaiter().GetResult();
        }
        public void BeginAuthentication(string user, string host, string frame) {
            BeginAuthentication(user, host, frame, 600);
        }
        public void BeginAuthentication(string user, string host, string frame, int timeoutSeconds) {
            if (!Regex.IsMatch(user ?? "", @"^[^@\s]+@[^@\s]+$") ||
                (host != "login.microsoftonline.us" && host != "login.microsoftonline.com") ||
                String.IsNullOrEmpty(frame) || timeoutSeconds < 1 || timeoutSeconds > 1800)
                throw new InvalidOperationException("Invalid account selection context.");
            authUser = user; authHost = host; authFrame = frame;
            authenticationDeadline = DateTime.UtcNow.AddSeconds(timeoutSeconds);
            TargetedAuthorizationRequests = 0; AuthenticationFailed = false;
        }
        public void EndAuthentication() { authUser = ""; authHost = ""; authFrame = ""; }
        private static string Text(JsonElement obj, string key) {
            JsonElement value;
            return obj.TryGetProperty(key, out value) && value.ValueKind == JsonValueKind.String ? value.GetString() : "";
        }
        // Same hints as the proven TargetUser exporter. Preserve all unrelated
        // query pairs, including state, nonce, redirect_uri and PKCE.
        public static string TargetAuthorizationUrl(string url, string user, string host) {
            Uri u;
            if ((host != "login.microsoftonline.us" && host != "login.microsoftonline.com") ||
                !Uri.TryCreate(url, UriKind.Absolute, out u) || u.Scheme != "https" ||
                !u.IsDefaultPort || u.Host != host || u.UserInfo != "" || u.Fragment != "" ||
                !Regex.IsMatch(u.AbsolutePath, "^/[^/]+/oauth2/(v2\\.0/)?authorize/?$"))
                return null;
            if (!Regex.IsMatch(user ?? "", @"^[^@\s]+@[^@\s]+$"))
                throw new InvalidOperationException("Invalid requested account.");
            var pairs = new List<string>();
            foreach (string pair in u.Query.TrimStart('?').Split('&')) {
                if (pair == "") continue;
                string key = Uri.UnescapeDataString(pair.Split('=')[0].Replace("+", " "));
                if (!Regex.IsMatch(key, "^(login_hint|domain_hint|prompt|sid)$", RegexOptions.IgnoreCase))
                    pairs.Add(pair);
            }
            pairs.Add("prompt=login");
            pairs.Add("login_hint=" + Uri.EscapeDataString(user));
            var builder = new UriBuilder(u); builder.Query = String.Join("&", pairs);
            return builder.Uri.AbsoluteUri;
        }
        // Public for synthetic fixtures. No auth event queue, header/body
        // inspection, token capture, URL logging or credential reuse.
        public string AuthenticationContinuation(string message) {
            if (authUser == "") return null;
            using (var json = JsonDocument.Parse(message)) {
                var root = json.RootElement;
                JsonElement p, request;
                if (Text(root, "method") != "Fetch.requestPaused" ||
                    !root.TryGetProperty("params", out p)) return null;
                string requestId = Text(p, "requestId");
                if (requestId == "") throw new IOException("Missing authentication request ID.");
                var result = new Dictionary<string, object> { ["requestId"] = requestId };
                if (Text(p, "frameId") == authFrame && Text(p, "resourceType") == "Document" &&
                    p.TryGetProperty("request", out request)) {
                    string url = TargetAuthorizationUrl(Text(request, "url"), authUser, authHost);
                    if (url != null) {
                        if (Text(request, "method") != "GET" || p.TryGetProperty("responseStatusCode", out _) ||
                            p.TryGetProperty("responseErrorReason", out _))
                            throw new IOException("Unsupported authorization request stage or method.");
                        if (++TargetedAuthorizationRequests > 32)
                            throw new IOException("Account selection redirect bound exceeded.");
                        result["url"] = url;
                    }
                }
                return JsonSerializer.Serialize(result);
            }
        }
        private void Send(int current, string method, string parameters, CancellationToken token) {
            byte[] bytes = Encoding.UTF8.GetBytes("{\"id\":" + current + ",\"method\":" +
                JsonSerializer.Serialize(method) + ",\"params\":" + parameters + "}");
            socket.SendAsync(new ArraySegment<byte>(bytes), WebSocketMessageType.Text, true,
                token).GetAwaiter().GetResult();
        }
        public string Call(string method, string parameters) {
            if (AuthenticationFailed && method != "Fetch.disable" && method != "Browser.close")
                throw new IOException("Account selection previously failed.");
            try {
                var remaining = authUser == "" ? TimeSpan.FromSeconds(30) :
                    authenticationDeadline - DateTime.UtcNow;
                if (remaining <= TimeSpan.Zero) throw new TimeoutException("Interactive sign in timed out.");
                using (var limit = new CancellationTokenSource(remaining)) {
                    int current = ++id;
                    Send(current, method, parameters, limit.Token);
                    var pending = new HashSet<int>();
                    string response = null;
                    byte[] buffer = new byte[65536];
                    while (true) {
                        using (var stream = new MemoryStream()) {
                            WebSocketReceiveResult result;
                            do {
                                result = socket.ReceiveAsync(new ArraySegment<byte>(buffer), limit.Token).GetAwaiter().GetResult();
                                if (result.MessageType == WebSocketMessageType.Close) throw new IOException("Browser closed.");
                                if (stream.Length + result.Count > 1048576) throw new IOException("Sign in protocol message exceeds bound.");
                                stream.Write(buffer, 0, result.Count);
                            } while (!result.EndOfMessage);
                            string message = Encoding.UTF8.GetString(stream.ToArray());
                            using (var json = JsonDocument.Parse(message)) {
                                JsonElement value;
                                if (json.RootElement.TryGetProperty("id", out value)) {
                                    int received = value.GetInt32();
                                    if (received == current) response = message;
                                    else if (pending.Remove(received)) {
                                        if (json.RootElement.TryGetProperty("error", out _) ||
                                            !json.RootElement.TryGetProperty("result", out _))
                                            throw new IOException("Account selection continuation rejected.");
                                    }
                                    if (response != null && pending.Count == 0) return response;
                                    continue;
                                }
                            }
                            string continuation = AuthenticationContinuation(message);
                            if (continuation != null) {
                                if (pending.Count >= 16) throw new IOException("Account selection pending bound exceeded.");
                                int next = ++id; pending.Add(next);
                                // Send only, never recursively Call from an event.
                                // Both original and continuation responses stay correlated.
                                Send(next, "Fetch.continueRequest", continuation, limit.Token);
                            }
                        }
                    }
                }
            } catch {
                if (authUser != "") AuthenticationFailed = true;
                throw;
            }
        }
        public void Dispose() { socket.Abort(); socket.Dispose(); EndAuthentication(); }
    }
}
'@
}
function Invoke-CdpCommand {
    param([object]$Client, [string]$Method, [hashtable]$Parameters = @{})
    try {
        $pendingTrigger = Get-Variable -Name ExplorerCaptureTrigger -Scope Script -ValueOnly -ErrorAction SilentlyContinue
        $captureTrigger = $Method -ceq 'Runtime.evaluate' -and $Parameters['expression'] -ceq 'true' -and
            $null -ne $pendingTrigger
        if ($captureTrigger) {
            # The unchanged Capture helper has now called Configure and armed
            # its queue. Trigger ONLY on its first pump, never before Configure.
            $Parameters = @{ expression = $pendingTrigger; returnByValue = $true }
            $script:ExplorerCaptureTrigger = $null
        }
        $raw = $Client.Call($Method, ($Parameters | ConvertTo-Json -Depth 20 -Compress))
        try { $response = $raw | ConvertFrom-Json -AsHashtable }
        catch { throw (New-LauncherException 'ProtocolJson' $_.Exception) }
        if ($response -isnot [hashtable]) { throw (New-LauncherException 'ProtocolShape') }
        if ($response.ContainsKey('error')) {
            $failure = New-LauncherException 'ProtocolRejected'
            if ($response['error'] -is [hashtable] -and
                ($response['error']['code'] -is [int] -or $response['error']['code'] -is [long]) -and
                $response['error']['code'] -ge [int]::MinValue -and $response['error']['code'] -le [int]::MaxValue) {
                $failure.Data['MdeProtocolCode'] = [int]$response['error']['code']
            }
            throw $failure
        }
        if (-not $response.ContainsKey('result')) { throw (New-LauncherException 'ProtocolShape') }
        if ($captureTrigger -and $response['result']['result']['value'] -cne 'clicked') {
            throw (New-LauncherException 'ExplorerControlsUnavailable')
        }
        return $response['result']
    } finally { $raw = $null }
}
function Invoke-PageExpression {
    param([object]$Client, [string]$Expression)
    $result = Invoke-CdpCommand $Client 'Runtime.evaluate' @{
        expression = $Expression; returnByValue = $true; awaitPromise = $true
    }
    if ($result -isnot [hashtable]) { throw (New-LauncherException 'ProtocolShape') }
    if ($result.ContainsKey('exceptionDetails')) { throw (New-LauncherException 'BrowserScriptRejected') }
    if ($result['result'] -isnot [hashtable] -or -not $result['result'].ContainsKey('value')) { throw (New-LauncherException 'ProtocolShape') }
    return $result['result']['value']
}
function Write-ReportCheckpoint {
    param([IO.FileStream]$Stream, [string]$Csv)
    if (-not $Csv.StartsWith([string][char]0xFEFF)) { throw 'The browser did not return the expected CSV report.' }
    $bytes = [Text.UTF8Encoding]::new($false).GetBytes($Csv)
    $Stream.Position = 0
    $Stream.Write($bytes, 0, $bytes.Length)
    $Stream.SetLength($bytes.Length)
    $Stream.Flush($true)
}
function Get-ControllerInstallExpression {
    param([int]$Rows)
    if ($Rows -lt 1 -or $Rows -gt 10000) { throw (New-LauncherException 'ExplorerStartRefused') }
    return @'
(() => {
  const host = document.getElementById('mde-local-hash-validator');
  const root = host?.shadowRoot, bridge = host?.mdeLocalBridge;
  if (!root || !bridge?.state().identityConfirmed || host.mdeController) throw Error('Controller is not ready.');
  const engineRun = root.getElementById('run'), engineStatus = root.getElementById('status');
  if (!engineRun || !engineStatus) throw Error('Controller controls changed.');
  engineStatus.hidden = true;
  // Keep the existing engine and its safety state. Only the controller view
  // replaces irrelevant standalone upload, probe and download controls.
  for (const label of root.querySelectorAll('label')) label.hidden = true;
  for (const id of ['probe','run','stop','download','destroy']) {
    const node = root.getElementById(id); if (node) node.hidden = true;
  }
  for (const br of root.querySelectorAll('br')) br.hidden = true;
  root.querySelector('h2').textContent = 'Hash validation';
  const oldIntro = root.querySelector('h2 + p');
  if (oldIntro) oldIntro.hidden = true;
  host.style.cssText = 'position:fixed;right:16px;top:16px;width:380px;max-width:calc(100vw - 32px);max-height:calc(100vh - 32px);overflow:auto;z-index:2147483647;background:white;color:#182338;border:1px solid #245ca6;padding:20px;box-sizing:border-box;font:14px/1.5 system-ui';
  const style = document.createElement('style');
  style.textContent = 'button{font:inherit;padding:8px 12px;min-height:40px;border:1px solid #526174;border-radius:4px;background:white;color:#182338;cursor:pointer}button:focus-visible{outline:2px solid #245ca6;outline-offset:3px}button:hover:not(:disabled){background:#edf3fa}button:disabled{opacity:.55;cursor:default}#controller-start{background:#245ca6;color:white;border-color:#245ca6}#controller-start:hover:not(:disabled){background:#17447d}progress{width:100%;accent-color:#245ca6}#controller-counts{font-variant-numeric:tabular-nums}p{overflow-wrap:anywhere}';
  root.appendChild(style);
  const add = (tag,id,text) => {const e=document.createElement(tag);e.id=id;e.textContent=text;root.appendChild(e);return e;};
  add('p','controller-loaded','CSV loaded: __ROWS__ rows. Account and tenant confirmed manually.');
  const phase=add('p','controller-stage','Ready. Start validation runs setup, replay and the CSV automatically.');
  phase.setAttribute('role','status'); phase.setAttribute('aria-live','polite');
  const progress=add('progress','controller-progress',''); progress.max=__ROWS__;progress.value=0;
  progress.setAttribute('aria-label','CSV rows resolved');
  const counts=add('p','controller-counts','0 results. Pending rows have not been looked up.');
  const start=add('button','controller-start','Start validation');start.type='button';
  const stop=add('button','controller-stop','Stop');stop.type='button';stop.disabled=true;stop.style.marginLeft='8px';
  let requested=false, stopped=false, phaseName='Ready';
  start.addEventListener('click',() => {
    const s=bridge.state();
    if(requested || stopped || !s.identityConfirmed || s.busy || s.stopRequested) return;
    requested=true;start.disabled=true;stop.disabled=false;
    phase.textContent='Starting. The launcher will prepare API Explorer and verify the sample.';
  });
  stop.addEventListener('click',() => {
    stopped=true;stop.disabled=true;bridge.stop();
    phase.textContent='Stopping. Saving the available report; pending rows remain unprocessed.';
  });
  host.mdeController=Object.freeze({
    state(){return {requested,stopped,phase:phaseName};},
    stage(name){
      if(!['Preparing','Capturing','Replaying','Validating','Complete','Stopped','Failed'].includes(name)) throw Error('Unknown stage.');
      phaseName=name;phase.textContent={
        Preparing:'Preparing API Explorer: GET, full file URL and empty request body.',
        Capturing:'Checking the sample file response.',
        Replaying:'Verifying replay before starting the CSV.',
        Validating:'Validating CSV hashes. Results are saved automatically.',
        Complete:'Validation complete. The separate report has been saved.',
        Stopped:'Stopped. Available results saved; pending rows were not looked up.',
        Failed:'Validation stopped after an error. Read the status and console; pending rows are not results.'
      }[name];
      engineStatus.hidden=!['Validating','Complete'].includes(name);
      if(['Complete','Stopped','Failed'].includes(name)){start.disabled=true;stop.disabled=true;}
      return true;
    },
    failure(stage,category){
      if(!/^[A-Za-z]{1,64}$/.test(stage) || !/^[A-Za-z]{1,64}$/.test(category)) throw Error('Invalid failure classification.');
      this.stage('Failed');
      phase.textContent=`Stopped at ${stage} (${category}). No further requests. Retain the report; pending rows are unprocessed. See the launcher recovery message.`;
      return true;
    },
    startBatch(){
      const s=bridge.state();
      if(!requested || stopped || !s.identityConfirmed || s.stopRequested || s.busy || engineRun.disabled) throw Error('Batch start refused.');
      engineRun.click(); // Do not await the engine: it waits for CDP replies.
      if(!bridge.state().busy && !bridge.state().finished) throw Error('Batch did not start.');
      return true;
    },
    progress(p){
      if(!Number.isInteger(p.total) || !Number.isInteger(p.resolved) || p.total!==__ROWS__ || p.resolved<0 || p.resolved>p.total) throw Error('Invalid progress.');
      progress.value=p.resolved;
      counts.textContent=`${p.resolved} of ${p.total} rows resolved. Found: ${p.found}. Not found: ${p.notFound}. Skipped: ${p.skipped}. Errors: ${p.errors}. Pending: ${p.pending}. Not found is not a clean verdict.`;
      return true;
    }
  });
  start.focus();return true;
})()
'@.Replace('__ROWS__', [string]$Rows)
}
function Get-ReportProgress {
    param([string]$Csv)
    $records = @($Csv.TrimStart([char]0xFEFF) | ConvertFrom-Csv)
    if (-not $records.Count) { throw (New-LauncherException 'ProtocolShape') }
    # Enrichment columns follow source columns. On collisions the engine adds
    # MDE_ prefixes; the LAST matching name is the engine-owned status column.
    $column = @($records[0].PSObject.Properties.Name | Where-Object { $_ -cmatch '^(?:MDE_)*LookupStatus$' })[-1]
    if (-not $column) { throw (New-LauncherException 'ProtocolShape') }
    $p = @{ total=$records.Count; resolved=0; found=0; notFound=0; skipped=0; errors=0; pending=0 }
    foreach ($r in $records) {
        switch -CaseSensitive ([string]$r.$column) {
            'Found' { $p.found++; $p.resolved++ }
            'NotFound' { $p.notFound++; $p.resolved++ }
            'NotProcessed' { $p.pending++ }
            { $_ -cin @('InvalidInput','Unsupported','NotEvaluated','NotProbed') } { $p.skipped++; $p.resolved++ }
            default { $p.errors++; $p.resolved++ }
        }
    }
    return $p
}
function Get-ExplorerSetupSamples {
    param([string]$Csv)
    $records = @($Csv.TrimStart([char]0xFEFF) | ConvertFrom-Csv)
    if (-not $records.Count) { throw (New-LauncherException 'ProtocolShape') }
    $columns = @{}
    foreach ($name in @('InputRow','NormalizedHash','ResolvedIndicatorType','LookupStatus')) {
        $matches = @($records[0].PSObject.Properties.Name | Where-Object { $_ -cmatch "^(?:MDE_)*$name`$" })
        if (-not $matches.Count) { throw (New-LauncherException 'ProtocolShape') }
        $columns[$name] = $matches[-1]
    }
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($record in $records) {
        if ($record.($columns.LookupStatus) -cne 'NotProcessed' -or
            $record.($columns.ResolvedIndicatorType) -cnotin @('FileSha1','FileSha256')) { continue }
        $hash = [string]$record.($columns.NormalizedHash)
        $row = 0
        if ($hash -cnotmatch '^(?:[a-f0-9]{40}|[a-f0-9]{64})$' -or
            -not [int]::TryParse([string]$record.($columns.InputRow), [ref]$row) -or $row -lt 1 -or $row -gt 10000) {
            throw (New-LauncherException 'ProtocolShape')
        }
        if (-not $seen.Add($hash)) { continue }
        @{ hash=$hash; type=[string]$record.($columns.ResolvedIndicatorType); row=$row }
        if ($seen.Count -ge 25) { break }
    }
}
function Set-ControllerStage {
    param([object]$Client, [ValidateSet('Preparing','Capturing','Replaying','Validating','Complete','Stopped','Failed')][string]$Stage)
    $stageJson = ConvertTo-Json -InputObject $Stage -Compress
    Invoke-PageExpression $Client "document.getElementById('mde-local-hash-validator').mdeController.stage($stageJson)" | Out-Null
}
function Update-ControllerProgress {
    param([object]$Client, [string]$Csv)
    $p = Get-ReportProgress $Csv
    $payload = ConvertTo-Json -InputObject $p -Compress
    Invoke-PageExpression $Client "document.getElementById('mde-local-hash-validator').mdeController.progress($payload)" | Out-Null
    return $p
}
function Wait-ControllerStart {
    param([object]$Client, [int]$Hours)
    $deadline = [datetime]::UtcNow.AddHours($Hours)
    while ([datetime]::UtcNow -lt $deadline) {
        $s = Invoke-PageExpression $Client "JSON.stringify(document.getElementById('mde-local-hash-validator').mdeController.state())" |
            ConvertFrom-Json -AsHashtable
        if ($s['stopped']) { throw (New-LauncherException 'ExplorerStartRefused') }
        Assert-ExplorerActive $Client
        if ($s['requested']) { return }
        Start-Sleep -Milliseconds 100
    }
    throw (New-LauncherException 'ExplorerStartRefused')
}
function Invoke-AutomatedExplorerCapture {
    param([object]$Client, [string]$Sample, [string]$Portal, [string]$Resource, [string]$Trigger)
    if ($null -ne $script:ExplorerCaptureTrigger) { throw (New-LauncherException 'ExplorerStartRefused') }
    $script:ExplorerCaptureTrigger = $Trigger
    try {
        return Invoke-ExplorerExchange -Client $Client -Sample $Sample -Hash $Sample -Portal $Portal -Resource $Resource -Capture
    } finally { $script:ExplorerCaptureTrigger = $null }
}
function Get-ExplorerFormExpression {
    param([string]$Url, [string]$Portal, [ValidateSet('Prepare','Check','Run')][string]$Action)
    $urlJson = ConvertTo-Json -InputObject $Url -Compress
    $portalJson = ConvertTo-Json -InputObject $Portal -Compress
    $actionJson = ConvertTo-Json -InputObject $Action -Compress
    # Selectors grounded in the live Commercial API Explorer inspected Nov 12.
    # Every use revalidates the current DOM/model binding. No model URI is fixed.
    return @'
(() => {
  const wanted=__URL__, portal=__PORTAL__, action=__ACTION__;
  const bridge=document.getElementById('mde-local-hash-validator')?.mdeLocalBridge;
  const identity=bridge?.state();
  if(location.origin!==portal || !identity?.identityConfirmed || identity.stopRequested) return 'identity';
  const visible=e=>!!e.getClientRects().length && getComputedStyle(e).visibility!=='hidden' && getComputedStyle(e).display!=='none';
  const one=selector=>{const a=[...document.querySelectorAll(selector)].filter(visible);return a.length===1?a[0]:null;};
  const path=one('input[type="text"][placeholder="Type request path"]');
  const method=one('[role="combobox"][aria-label="Method"]');
  const run=[...document.querySelectorAll('button,[role="button"]')].filter(e=>visible(e)&&e.textContent.trim().replace(/\s+/g,' ')==='Run query');
  if(!path || !method || run.length!==1) return 'controls';
  const heading=text=>{const a=[...document.querySelectorAll('h1,h2,h3,h4,label,span,div')].filter(e=>visible(e)&&!e.children.length&&e.textContent.trim()===text);return a.length===1?a[0]:null;};
  // Observed portal DOM has no Request body heading. The response label
  // includes a colon; distinguish the request by its position and textarea.
  const responseHeading=heading('Response body:');
  if(!responseHeading) return 'body-boundaries';
  const editors=[...document.querySelectorAll('.monaco-editor[data-uri]')].filter(visible);
  if(editors.length!==2) return 'request-editor';
  const candidates=editors.filter(e=>(path.compareDocumentPosition(e)&4)&&(method.compareDocumentPosition(e)&4)&&
    (run[0].compareDocumentPosition(e)&4)&&(e.compareDocumentPosition(responseHeading)&4)&&
    e.querySelectorAll('textarea[aria-label="Editor content"][aria-autocomplete="both"]').length===1);
  const responses=editors.filter(e=>(responseHeading.compareDocumentPosition(e)&4));
  if(candidates.length!==1 || responses.length!==1 || candidates[0]===responses[0]) return 'request-editor';
  const uri=candidates[0].getAttribute('data-uri');
  const models=window.monaco?.editor?.getModels?.();
  const bound=Array.isArray(models)?models.filter(m=>String(m.uri)===uri):[];
  if(!uri || bound.length!==1 || typeof bound[0].getValue!=='function' || typeof bound[0].setValue!=='function') return 'request-model';
  const model=bound[0];
  if(method.getAttribute('aria-disabled')==='true' || path.disabled) return 'busy';
  // Fluent's combobox textContent includes the ChevronDown font glyph.
  const methodTitles=[...method.querySelectorAll('span.ms-Dropdown-title')].filter(visible);
  if(methodTitles.length!==1) return 'method-label';
  if(methodTitles[0].textContent.trim()!=='GET'){
    if(action!=='Prepare') return 'method';
    const options=[...document.querySelectorAll('[role="option"]')].filter(e=>visible(e)&&e.textContent.trim()==='GET');
    if(method.getAttribute('aria-expanded')==='true'){
      if(options.length!==1) return 'get-option';
      options[0].click();return 'stabilizing';
    }
    method.click();return 'stabilizing';
  }
  if(action==='Prepare'){
    let changed=false;
    if(path.value!==wanted){
      const setter=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value')?.set;
      if(!setter) return 'path-setter';
      setter.call(path,wanted);
      path.dispatchEvent(new Event('input',{bubbles:true}));
      path.dispatchEvent(new Event('change',{bubbles:true}));
      changed=true;
    }
    if(model.getValue()!==''){model.setValue('');changed=true;}
    if(changed) return 'stabilizing';
  }
  if(path.value!==wanted || model.getValue()!=='') return 'form-mismatch';
  if(run[0].disabled || run[0].getAttribute('aria-disabled')==='true') return 'busy';
  if(action==='Run'){run[0].click();return 'clicked';}
  return 'prepared';
})()
'@.Replace('__URL__', $urlJson).Replace('__PORTAL__', $portalJson).Replace('__ACTION__', $actionJson)
}
function Initialize-ExplorerForm {
    param([object]$Client, [string]$Url, [string]$Portal)
    $expression = Get-ExplorerFormExpression $Url $Portal 'Prepare'
    $deadline = [datetime]::UtcNow.AddSeconds(15)
    do {
        Assert-ExplorerActive $Client
        $result = Invoke-PageExpression $Client $expression
        if ($result -ceq 'prepared') {
            # Separate readback after input/change and Monaco updates settled.
            if ((Invoke-PageExpression $Client (Get-ExplorerFormExpression $Url $Portal 'Check')) -ceq 'prepared') { return }
            throw (New-LauncherException 'ExplorerControlsUnavailable')
        }
        if ($result -cnotin @('stabilizing','busy')) { throw (New-LauncherException 'ExplorerControlsUnavailable') }
        Start-Sleep -Milliseconds 100
    } while ([datetime]::UtcNow -lt $deadline)
    throw (New-LauncherException 'ExplorerControlsUnavailable')
}

$client = $null
$edgeProcess = $null
$outputStream = $null
$outputFull = $null
$checkpointWritten = $false
$profilePath = $null
$port = 0
$lastRevision = -1
$failed = $false
$controllerInstalled = $false
$runComplete = $false
$bridge = 'document.getElementById("mde-local-hash-validator")?.mdeLocalBridge'
try {
    $script:DiagnosticStage = 'Environment'
    if (-not $IsWindows) { throw 'This entry point requires Windows and Microsoft Edge.' }
    $script:DiagnosticStage = 'InputInspect'
    if (-not (Test-Path -LiteralPath $InputPath)) { throw (New-LauncherException 'MissingInput') }
    $inputFile = Get-Item -LiteralPath $InputPath
    if ($inputFile.PSIsContainer -or $inputFile.Extension -ine '.csv' -or $inputFile.Length -gt 5242880) {
        throw 'Input must be a CSV file no larger than five MiB.'
    }
    $inputFull = $inputFile.FullName
    $script:DiagnosticStage = 'OutputValidation'
    $outputFull = [IO.Path]::GetFullPath($OutputPath)
    if ([string]::Equals($inputFull, $outputFull, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'OutputPath must be a separate new CSV file, not the input.'
    }
    if ([IO.Path]::GetExtension($outputFull) -ine '.csv' -or
        -not [IO.Directory]::Exists([IO.Path]::GetDirectoryName($outputFull))) {
        throw 'OutputPath must end in .csv in an existing directory.'
    }
    if (Test-Path -LiteralPath $outputFull) { throw 'OutputPath already exists. Choose a new file. Nothing was overwritten.' }
    $script:DiagnosticStage = 'DependencyCheck'
    foreach ($support in @('ApiExplorer.Transport.ps1','ExplorerCdp.cs','hash-validator.js')) {
        if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot $support) -PathType Leaf)) {
            throw (New-LauncherException 'MissingDependency')
        }
    }
    $script:DiagnosticStage = 'DependencyLoad'
    $helperTokens = $null; $helperErrors = $null
    [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'ApiExplorer.Transport.ps1'),
        [ref]$helperTokens, [ref]$helperErrors) | Out-Null
    if ($helperErrors.Count) { throw (New-LauncherException 'DependencySyntax') }
    . (Join-Path $PSScriptRoot 'ApiExplorer.Transport.ps1')
    $script:DiagnosticStage = 'ReadEngine'
    $enginePath = Join-Path $PSScriptRoot 'hash-validator.js'
    $engine = [IO.File]::ReadAllText($enginePath)
    $script:DiagnosticStage = 'ReadCsv'
    $csvText = [IO.File]::ReadAllText($inputFull, [Text.UTF8Encoding]::new($false, $true))
    $script:DiagnosticStage = 'ResolveEdge'
    $edgePath = Resolve-EdgeExecutable
    $script:DiagnosticStage = 'CompileCdp'
    Initialize-CdpType
    Initialize-AccountSelectionType
    $script:DiagnosticStage = 'CreateProfile'
    $profilePath = Join-Path ([IO.Path]::GetTempPath()) ('MdeHashBrowser-' + [guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($profilePath) | Out-Null
    $script:DiagnosticStage = 'BindLoopback'
    $port = Get-AvailableTcpPort
    $edgeArguments = @("--remote-debugging-address=127.0.0.1", "--remote-debugging-port=$port",
        "--user-data-dir=`"$profilePath`"", '--no-first-run',
        '--disable-features=msEdgeFirstRunExperience', 'about:blank')
    $script:DiagnosticStage = 'LaunchEdge'
    $edgeProcess = Start-Process -FilePath $edgePath -ArgumentList $edgeArguments -PassThru
    $script:DiagnosticStage = 'DiscoverDevTools'
    $deadline = [datetime]::UtcNow.AddSeconds(30)
    $target = $null
    while ([datetime]::UtcNow -lt $deadline) {
        try {
            $targets = Invoke-RestMethod -Uri "http://127.0.0.1:$port/json/list" -TimeoutSec 2 -NoProxy
            $target = $targets | Where-Object { $_.type -eq 'page' -and $_.url -eq 'about:blank' } | Select-Object -First 1
            if ($target) { break }
        } catch { }
        Start-Sleep -Milliseconds 200
    }
    if (-not $target) { throw 'Edge did not expose a local blank page. Debugging may be blocked by policy.' }
    $socketUri = [uri]$target.webSocketDebuggerUrl
    if ($socketUri.Scheme -ne 'ws' -or $socketUri.Host -notin @('127.0.0.1', 'localhost') -or
        $socketUri.Port -ne $port -or $socketUri.AbsolutePath -notlike '/devtools/page/*') {
        throw 'Unexpected DevTools endpoint. No connection was made.'
    }
    $script:DiagnosticStage = 'ConnectDevTools'
    $client = [MdeHashAccountSelection.SignInClient]::new()
    $client.Connect($socketUri.AbsoluteUri)
    $origin = if ($Cloud -eq 'DoD') { 'https://security.apps.mil' } else { 'https://security.microsoft.com' }
    $portalUrl = $origin + $(if ($Transport -eq 'ApiExplorer') { '/interoperability/api-explorer?tid=' } else { '/?tid=' }) + $TenantId.ToString('D')
    $script:DiagnosticStage = 'AccountSelection'
    $frameTree = Invoke-CdpCommand $client 'Page.getFrameTree'
    $authHost = if ($Cloud -eq 'DoD') { 'login.microsoftonline.us' } else { 'login.microsoftonline.com' }
    $client.BeginAuthentication($UserPrincipalName, $authHost, [string]$frameTree['frameTree']['frame']['id'], $LoginTimeoutSeconds)
    Invoke-CdpCommand $client 'Fetch.enable' @{
        patterns = @(@{ urlPattern = "https://$authHost/*"; resourceType = 'Document'; requestStage = 'Request' })
    } | Out-Null
    $script:DiagnosticStage = 'NavigatePortal'
    Invoke-CdpCommand $client 'Page.navigate' @{ url = $portalUrl } | Out-Null
    Write-Host "Sign in inside the isolated Edge window as the requested account: $UserPrincipalName"
    Write-Host 'Interactive sign in requests use prompt=login and the requested login_hint. Complete MFA normally. Organization policy still applies.'
    Write-Host 'The requested tenant in the URL is a navigation hint, not proof of identity.'
    $script:DiagnosticStage = 'AwaitPortal'
    $deadline = [datetime]::UtcNow.AddSeconds($LoginTimeoutSeconds)
    $ready = $false
    while ([datetime]::UtcNow -lt $deadline) {
        try {
            $actual = Invoke-PageExpression $client 'JSON.stringify({origin:location.origin,ready:document.readyState})' |
                ConvertFrom-Json -AsHashtable
            # A portal SPA can be complete before its first sign in redirect.
            # Do not disarm targeting merely because that initial shell is ready.
            if ($actual['origin'] -eq $origin -and $actual['ready'] -eq 'complete' -and
                $client.TargetedAuthorizationRequests -gt 0) { $ready = $true; break }
        } catch {
            if ($client.AuthenticationFailed) { throw (New-LauncherException 'AccountSelectionFailed' $_.Exception) }
        }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) {
        if ($client.TargetedAuthorizationRequests -eq 0) { throw (New-LauncherException 'AccountSelectionNotObserved') }
        throw 'Timed out waiting for the selected portal. No hash lookup was attempted.'
    }
    $script:DiagnosticStage = 'EndAccountSelection'
    Invoke-CdpCommand $client 'Fetch.disable' | Out-Null
    $client.EndAuthentication()
    $client.Dispose()
    $script:DiagnosticStage = 'ConnectDevTools'
    $client = [MdeHashExplorer.CdpClient]::new()
    $client.Connect($socketUri.AbsoluteUri)
    $script:DiagnosticStage = 'ConfirmIdentity'
    Write-Host 'Check the account and tenant INSIDE Defender, not the Edge toolbar. Unknown identity means cancel.'
    $observedUser = Read-Host 'Enter the full account email shown inside Defender, or CANCEL'
    if (-not [string]::Equals($observedUser.Trim(), $UserPrincipalName, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'The manually confirmed account did not match. No hash lookup was attempted.'
    }
    $observedTenant = Read-Host 'Enter the tenant ID verified inside Defender, or CANCEL'
    if (-not [string]::Equals($observedTenant.Trim(), $TenantId.ToString('D'), [StringComparison]::OrdinalIgnoreCase)) {
        throw 'The manually confirmed tenant did not match. No hash lookup was attempted.'
    }
    $script:DiagnosticStage = 'InjectEngine'
    Invoke-PageExpression $client ($engine + "`ntrue;") | Out-Null
    $script:DiagnosticStage = 'LoadCsv'
    $csvJson = ConvertTo-Json -InputObject $csvText -Compress
    $loaded = Invoke-PageExpression $client "($bridge).loadCsv($csvJson)"
    # Both console identity comparisons succeeded above. Reflect that same
    # confirmation rather than requiring a second independent checkbox action.
    Invoke-PageExpression $client "($bridge).confirmIdentityFromController()" | Out-Null
    $csvText = $null
    $csvJson = $null
    # Reserve only after identity verification and successful CSV import. CreateNew
    # still prevents overwrite if another file appeared during sign in.
    $script:DiagnosticStage = 'ReserveOutput'
    $outputStream = [IO.FileStream]::new($outputFull, [IO.FileMode]::CreateNew,
        [IO.FileAccess]::Write, [IO.FileShare]::Read)
    $script:DiagnosticStage = 'Checkpoint'
    $csv = Invoke-PageExpression $client "($bridge).csv()"
    Write-ReportCheckpoint $outputStream $csv
    $checkpointWritten = $true
    Write-Host "Initial report checkpoint written for $loaded input rows. No hash lookup has completed yet."
    $explorerTemplate = $null
    $explorerClock = @{ watch = [Diagnostics.Stopwatch]::StartNew(); lastStart = -2500 }
    if ($Transport -eq 'ApiExplorer') {
        $script:DiagnosticStage = 'ExplorerSetup'
        Invoke-PageExpression $client "($bridge).setExplorerMode()" | Out-Null
        Write-Host "Loaded $loaded rows. The panel reflects the account and tenant verification already completed in this console."
        $selection = Invoke-PageExpression $client "JSON.stringify(($bridge).firstSupportedHash())" |
            ConvertFrom-Json -AsHashtable
        if ($selection -isnot [hashtable]) { throw (New-LauncherException 'NoEligibleHashes') }
        $sampleHash = [string]$selection['hash']
        Assert-ExplorerHash $sampleHash
        $sampleJson = ConvertTo-Json -InputObject $sampleHash -Compress
        if (-not (Invoke-PageExpression $client "($bridge).hasSupportedHash($sampleJson)")) {
            throw 'Explorer sample is not a supported hash in the CSV.'
        }
        $samples = @(Get-ExplorerSetupSamples $csv)
        if (-not $samples.Count -or $samples[0].hash -cne $sampleHash -or $samples[0].row -ne $selection['row']) {
            throw (New-LauncherException 'ProtocolShape')
        }
        Write-Host "Selected CSV row $($selection['row']) ($($selection['type'])) for the API Explorer setup query. No hash entry is needed."
        Assert-ExplorerActive $client
        $resource = if ($Cloud -eq 'DoD') { 'https://api-gov.securitycenter.microsoft.us' } else { 'https://api.security.microsoft.com' }
        Invoke-PageExpression $client (Get-ControllerInstallExpression $loaded) | Out-Null
        $controllerInstalled = $true
        Update-ControllerProgress $client $csv | Out-Null
        Write-Host "CSV loaded: $loaded rows. Click Start validation once in the popup. Setup, replay, batch and saving are automatic."
        Write-Host 'The separate checkpoint contains pending rows, not completed lookups. Stop cancels setup or the batch.'
        Wait-ControllerStart $client $SessionHours
        foreach ($candidate in $samples) {
            $script:DiagnosticStage = 'ExplorerSetup'
            $sampleHash = $candidate.hash
            $sampleJson = ConvertTo-Json -InputObject $sampleHash -Compress
            if (-not (Invoke-PageExpression $client "($bridge).hasSupportedHash($sampleJson)")) {
                throw (New-LauncherException 'ProtocolShape')
            }
            Set-ControllerStage $client 'Preparing'
            $sampleUrl = "$resource/api/files/$sampleHash"
            Initialize-ExplorerForm $client $sampleUrl $origin
            Invoke-CdpCommand $client 'Network.enable' @{ maxTotalBufferSize = 2097152; maxResourceBufferSize = 1048576; maxPostDataSize = 16384 } | Out-Null
            Set-ControllerStage $client 'Capturing'
            $script:DiagnosticStage = 'ExplorerCapture'
            Wait-ExplorerSlot $client $explorerClock
            $trigger = Get-ExplorerFormExpression $sampleUrl $origin 'Run'
            $capture = Invoke-AutomatedExplorerCapture -Client $client -Sample $sampleHash -Portal $origin -Resource $resource -Trigger $trigger
            $explorerClock['lastStart'] = $explorerClock['watch'].ElapsedMilliseconds
            if ($capture['http'] -eq 404) {
                Write-Host "Setup sample at CSV row $($candidate.row) returned HTTP 404. Trying the next supported CSV sample, up to 25 unique hashes. This is not a clean verdict."
                continue
            }
            if ($capture['http'] -ne 200) { throw (New-ExplorerHttpException ([int]$capture['http'])) }
            if (-not $capture['template']) { throw (New-LauncherException 'ProtocolShape') }
            $script:DiagnosticStage = 'ExplorerValidate'
            $bodyJson = ConvertTo-Json -InputObject $capture['body'] -Compress
            Invoke-PageExpression $client "($bridge).validateExplorer($bodyJson,$sampleJson)" | Out-Null
            $explorerTemplate = $capture['template']
            break
        }
        if (-not $explorerTemplate) {
            Write-Host "None of the $($samples.Count) supported setup candidates returned matching file intelligence. Batch did not start."
            throw (New-ExplorerHttpException 404)
        }
        Write-Host 'Observed sample succeeded. Replaying the same sample through the portal Run query button before enabling bulk.'
        $script:DiagnosticStage = 'ExplorerReplay'
        Set-ControllerStage $client 'Replaying'
        $replay = Invoke-ExplorerLookup -Client $client -Template $explorerTemplate -Hash $sampleHash `
            -Clock $explorerClock -ManualRunQuery:$ManualRunQuery
        if ($replay['http'] -ne 200) { throw (New-ExplorerHttpException ([int]$replay['http'])) }
        $script:DiagnosticStage = 'ExplorerValidate'
        $bodyJson = ConvertTo-Json -InputObject $replay['body'] -Compress
        Invoke-PageExpression $client "($bridge).validateExplorer($bodyJson,$sampleJson)" | Out-Null
        $script:DiagnosticStage = 'ExplorerApprove'
        Invoke-PageExpression $client "($bridge).approveExplorer()" | Out-Null
        Invoke-PageExpression $client "document.getElementById('mde-local-hash-validator').mdeController.startBatch()" | Out-Null
        Set-ControllerStage $client 'Validating'
        Write-Host 'Capture and replay verified. CSV validation started automatically. Keep API Explorer on the same sample GET.'
    } else {
        Write-Host "Loaded $loaded input rows locally. Confirm identity, probe an observed same origin GET, then run CSV lookups."
        Write-Host 'DirectGet is the optional cookie session adapter, not the API Explorer transport.'
    }
    Write-Host 'Stop in the panel cancels work. Press Q here to save current results and close this isolated browser.'
    $deadline = [datetime]::UtcNow.AddHours($SessionHours)
    while ([datetime]::UtcNow -lt $deadline) {
        $script:DiagnosticStage = 'ProcessCsv'
        $stateJson = Invoke-PageExpression $client "JSON.stringify(($bridge)?.state() ?? null)"
        $state = $stateJson | ConvertFrom-Json -AsHashtable
        if ($null -eq $state) { break }
        if ($Transport -eq 'ApiExplorer' -and $state['pending']) {
            $pending = $state['pending']
            try {
                $reply = Invoke-ExplorerLookup -Client $client -Template $explorerTemplate -Hash $pending['hash'] `
                    -Clock $explorerClock -ManualRunQuery:$ManualRunQuery
                $reply.Remove('template')
                $payload = ConvertTo-Json -InputObject $reply -Depth 10 -Compress
                Invoke-PageExpression $client "($bridge).completeExplorer($($pending['id']),$payload)" | Out-Null
            } catch {
                # Do not expose protocol exceptions or arbitrary portal response text.
                $statusCode = if ($_.Exception.Message -like 'Explorer stopped*') { 'Aborted' }
                    elseif ($_.Exception.Message -like 'Explorer *Retry After*') { 'RateLimited' }
                    elseif ($_.Exception.Message -match '^Explorer (browser request failed|timed out|Run query)') { 'RequestFailed' }
                    else { 'ResponseMismatch' }
                $payload = @{errorStatus=$statusCode;error='API Explorer request, response, identity, or control validation failed. Stopped.'} |
                    ConvertTo-Json -Compress
                Invoke-PageExpression $client "($bridge).completeExplorer($($pending['id']),$payload)" | Out-Null
                throw [InvalidOperationException]::new('Explorer transport stopped.', $_.Exception)
            }
        }
        if ($state['revision'] -ne $lastRevision) {
            $script:DiagnosticStage = 'Checkpoint'
            $csv = Invoke-PageExpression $client "($bridge).csv()"
            Write-ReportCheckpoint $outputStream $csv
            $checkpointWritten = $true
            $lastRevision = $state['revision']
            if ($controllerInstalled) {
                $progress = Update-ControllerProgress $client $csv
                Write-Host "Saved report: $($progress.resolved) of $($progress.total) rows resolved; Found=$($progress.found); NotFound=$($progress.notFound); Errors=$($progress.errors); Pending=$($progress.pending)."
            } else { Write-Host "Saved local report checkpoint. Completed run: $($state['finished'])." }
        }
        if ($state['finished']) {
            $runComplete = $true
            if ($controllerInstalled) { Set-ControllerStage $client 'Complete' }
            Write-Host 'CSV processing complete. Found is not malicious, NotFound is not clean, and no deletion recommendation is made.'
            break
        }
        if ($Transport -eq 'ApiExplorer' -and $state['terminalError']) {
            $failed = $true
            if ($controllerInstalled) { Set-ControllerStage $client 'Failed' }
            break
        }
        $script:DiagnosticStage = 'QuitInput'
        if (-not [Console]::IsInputRedirected -and [Console]::KeyAvailable) {
            $key = [Console]::ReadKey($true)
            if ($key.Key -eq [ConsoleKey]::Q) { break }
        }
        Start-Sleep -Milliseconds 100
    }
} catch {
    $failed = $true
    $failure = $_
    $stopDiagnostic = Get-SafeLauncherDiagnostic $failure $script:DiagnosticStage
    if ($controllerInstalled) {
        try {
            $stageJson = ConvertTo-Json -InputObject $stopDiagnostic.Stage -Compress
            $categoryJson = ConvertTo-Json -InputObject $stopDiagnostic.Category -Compress
            Invoke-PageExpression $client "document.getElementById('mde-local-hash-validator').mdeController.failure($stageJson,$categoryJson)" | Out-Null
        } catch { }
    }
    if ($client -and $stopDiagnostic.Stage -in @('ExplorerSetup','ExplorerCapture','ExplorerValidate','ExplorerReplay','ExplorerApprove')) {
        try {
            $stageJson = ConvertTo-Json -InputObject $stopDiagnostic.Stage -Compress
            $categoryJson = ConvertTo-Json -InputObject $stopDiagnostic.Category -Compress
            Invoke-PageExpression $client "(($bridge)?.recordStopReason($stageJson,$categoryJson)) ?? 0" | Out-Null
        } catch { } # Preserve the original failure if the panel no longer exists.
    }
    Write-SafeLauncherWarning $failure $script:DiagnosticStage
} finally {
    if ($client) {
        try {
            Invoke-PageExpression $client "($bridge)?.stop() ?? true" | Out-Null
            # Allow the abort to finish and capture the final partial row.
            for ($n = 0; $n -lt 10; $n++) {
                $json = Invoke-PageExpression $client "JSON.stringify(($bridge)?.state() ?? null)"
                $state = $json | ConvertFrom-Json -AsHashtable
                if (-not $state -or -not $state['busy']) { break }
                Start-Sleep -Milliseconds 200
            }
            if ($state -and $outputStream) {
                $csv = Invoke-PageExpression $client "($bridge).csv()"
                Write-ReportCheckpoint $outputStream $csv
                $checkpointWritten = $true
                if ($controllerInstalled) {
                    Update-ControllerProgress $client $csv | Out-Null
                    if (-not $runComplete -and ($state['stopRequested'] -or -not $failed)) { Set-ControllerStage $client 'Stopped' }
                }
            }
        } catch { Write-SafeLauncherWarning $_ 'FinalCheckpoint' }
        try { Invoke-CdpCommand $client 'Fetch.disable' | Out-Null } catch { }
        try { Invoke-CdpCommand $client 'Network.disable' | Out-Null } catch { }
        try { Invoke-CdpCommand $client 'Browser.close' | Out-Null } catch { Write-SafeLauncherWarning $_ 'CloseBrowser' }
        try { $client.Dispose() } catch { Write-SafeLauncherWarning $_ 'CloseBrowser' }
    }
    if ($outputStream) {
        try { $outputStream.Dispose() }
        catch { Write-SafeLauncherWarning $_ 'DisposeOutput' }
    }
    if ($checkpointWritten -and $outputFull -and [IO.File]::Exists($outputFull) -and
        ([IO.FileInfo]::new($outputFull)).Length -gt 0) {
        Write-Host 'Separate report checkpoint saved. This does not imply completed hash lookups. Original input was not modified.'
    } elseif ($outputStream -and $outputFull -and [IO.File]::Exists($outputFull)) {
        Write-Warning 'No complete CSV checkpoint was confirmed. A reserved or incomplete output file may remain. Do not treat it as a result.'
    } else {
        Write-Host 'No output CSV created by this invocation.'
    }
    # Remove only the fresh profile created by this invocation, and only after
    # its DevTools endpoint has closed. No existing user profiles are touched.
    if ($profilePath) {
        $closed = $false
        if ($edgeProcess -and -not $edgeProcess.HasExited) { $edgeProcess.WaitForExit(5000) | Out-Null }
        try {
            Invoke-RestMethod -Uri "http://127.0.0.1:$port/json/version" -TimeoutSec 2 -NoProxy | Out-Null
        } catch { $closed = $true }
        if ($closed) {
            try { [IO.Directory]::Delete($profilePath, $true) }
            catch { Write-SafeLauncherWarning $_ 'ProfileCleanup' }
        } else {
            Write-Warning 'The isolated Edge window is still running. Close it now. Its temporary profile may retain browser session data until removed through approved local procedures.'
        }
    }
}
if ($failed) { exit 1 }
