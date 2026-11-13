#Requires -Version 7.0
# Sanitized error classification and real missing input regression.
# No browser launch, cloud request, source CSV creation or authentication.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$entry = Join-Path $PSScriptRoot 'Invoke-EdgeHashValidation.ps1'
$tokens=$null; $errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($entry,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw 'Launcher syntax invalid.' }
foreach ($helper in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)) {
    . ([scriptblock]::Create($helper.Extent.Text))
}
function Assert-True([bool]$Condition,[string]$Message) { if(-not $Condition){throw $Message} }
function New-TestRecord([Exception]$Exception) {
    [Management.Automation.ErrorRecord]::new($Exception,'Synthetic',[Management.Automation.ErrorCategory]::NotSpecified,$null)
}
$sensitive='Bearer SYNTHETIC_SECRET https://invalid.example/path?token=SYNTHETIC_SECRET synthetic-user@example.invalid C:\Users\SyntheticPerson\private.csv'
$cases=@(
    @{stage='InputInspect';exception=[IO.FileNotFoundException]::new($sensitive);category='MissingInput'},
    @{stage='ReserveOutput';exception=[UnauthorizedAccessException]::new($sensitive);category='AccessDenied'},
    @{stage='ReadCsv';exception=[Text.DecoderFallbackException]::new($sensitive);category='InputEncoding'},
    @{stage='CompileCdp';exception=[Exception]::new("CS0234 CS0012 $sensitive");category='CdpCompilation'},
    @{stage='ConnectDevTools';exception=[Net.WebSockets.WebSocketException]::new($sensitive);category='DevToolsWebSocket'},
    @{stage='BindLoopback';exception=[Net.Sockets.SocketException]::new(10061);category='LoopbackSocket'},
    @{stage='LaunchEdge';exception=[ComponentModel.Win32Exception]::new(1260,$sensitive);category='ProcessStart'},
    @{stage='ProcessCsv';exception=[Text.Json.JsonException]::new($sensitive);category='InvalidJson'},
    @{stage='AwaitPortal';exception=[TimeoutException]::new($sensitive);category='TimeoutOrCancelled'},
    @{stage='ProcessCsv';exception=[InvalidOperationException]::new($sensitive);category='RuntimeFailure'}
)
foreach($case in $cases){
    $record=New-TestRecord $case.exception
    $d=Get-SafeLauncherDiagnostic $record $case.stage
    Assert-True ($d.Category -eq $case.category) 'Diagnostic category mismatch.'
    $warning=(& {Write-SafeLauncherWarning $record $case.stage} 3>&1 | Out-String)
    Assert-True ($warning -notmatch 'SYNTHETIC_SECRET|invalid\.example|SyntheticPerson|synthetic-user@|Bearer') 'Sensitive exception content escaped redaction.'
    Assert-True ($warning -match 'Stage=' -and $warning -match 'Category=' -and $warning -match 'Line=' -and $warning -match 'Action:') 'Diagnostic is not actionable.'
    if($case.stage -eq 'CompileCdp'){
        Assert-True ($d.CompilerCodes -eq 'CS0234,CS0012') 'Compiler codes were lost.'
    }
}
foreach($case in @(
    @{http=401;category='ExplorerUnauthorized'},
    @{http=403;category='ExplorerForbidden'},
    @{http=404;category='ExplorerFileNotFound'},
    @{http=429;category='ExplorerRateLimited'},
    @{http=503;category='ExplorerServiceFailure'},
    @{http=418;category='ExplorerHttpFailure'}
)){
    $exception=New-ExplorerHttpException $case.http
    $record=New-TestRecord ([InvalidOperationException]::new($sensitive,$exception))
    $diagnostic=Get-SafeLauncherDiagnostic $record 'ExplorerCapture'
    Assert-True ($diagnostic.Category -eq $case.category -and $diagnostic.HttpStatus -eq [string]$case.http) 'Setup HTTP status or classification was lost.'
    $warning=(& {Write-SafeLauncherWarning $record 'ExplorerCapture'} 3>&1|Out-String)
    Assert-True ($warning -match "HttpStatus=$($case.http)" -and
        $warning -notmatch 'SYNTHETIC_SECRET|invalid\.example|SyntheticPerson|synthetic-user@|Bearer') 'HTTP diagnostics exposed response data or concealed the status.'
}
$exception=New-ExplorerHttpException 403
$exception.Data['MdeHttpStatus']=$sensitive
Assert-True ((Get-SafeLauncherDiagnostic (New-TestRecord $exception) 'ExplorerCapture').HttpStatus -eq '') 'Untrusted HTTP diagnostic data was printed.'

$sampleRows=@(
    @{row=1;hash=('a'*40);type='FileSha1';status='NotProcessed'},
    @{row=2;hash=('a'*40);type='FileSha1';status='NotProcessed'},
    @{row=3;hash=('b'*32);type='FileMd5';status='Unsupported'},
    @{row=4;hash='invalid';type='Unknown';status='InvalidInput'},
    @{row=5;hash=('b'*64);type='FileSha256';status='NotProcessed'}
)
$sampleReport=@(foreach($row in $sampleRows){
    [pscustomobject][ordered]@{
        InputRow='9999';NormalizedHash='source-value';ResolvedIndicatorType='FileMd5';LookupStatus='Found'
        MDE_InputRow=$row.row;MDE_NormalizedHash=$row.hash;MDE_ResolvedIndicatorType=$row.type;MDE_LookupStatus=$row.status
    }
})
$samples=@(Get-ExplorerSetupSamples (($sampleReport|ConvertTo-Csv -NoTypeInformation) -join "`r`n"))
Assert-True ($samples.Count -eq 2 -and $samples[0].row -eq 1 -and $samples[0].hash -ceq ('a'*40) -and
    $samples[1].row -eq 5 -and $samples[1].hash -ceq ('b'*64)) 'Sample selection used source collisions, duplicates or skipped rows.'
$boundedReport=@(foreach($row in 1..26){
    [pscustomobject]@{InputRow=$row;NormalizedHash=$row.ToString('x40');ResolvedIndicatorType='FileSha1';LookupStatus='NotProcessed'}
})
$samples=@(Get-ExplorerSetupSamples (($boundedReport|ConvertTo-Csv -NoTypeInformation) -join "`r`n"))
Assert-True ($samples.Count -eq 25 -and $samples[-1].row -eq 25) 'Setup sample search exceeded its request candidate bound.'
# Actual local strict UTF8 decoding failure and current runtime compilation,
# neither requiring Edge. Compiler helper was tested by the other launcher suite.
$record=$null
try { [Text.UTF8Encoding]::new($false,$true).GetString([byte[]]@(255,254,255)) | Out-Null }
catch { $record=$_ }
Assert-True ($null -ne $record) 'Strict decoder fixture did not fail.'
Assert-True ((Get-SafeLauncherDiagnostic $record 'ReadCsv').Category -eq 'InputEncoding') 'Wrapped decoder exception was not recognized.'

function New-FakeClient([string]$Response){
    $client=[pscustomobject]@{response=$Response}
    $client|Add-Member ScriptMethod Call {param($method,$parameters) return $this.response}
    return $client
}
foreach($fixture in @(
    @{response=$sensitive;category='ProtocolJson'},
    @{response='{"id":1}';category='ProtocolShape'},
    @{response=('{"error":{"code":-32602,"message":' + ($sensitive|ConvertTo-Json -Compress) + '}}');category='ProtocolRejected'}
)){
    $record=$null
    try { Invoke-CdpCommand (New-FakeClient $fixture.response) 'Runtime.evaluate' @{} | Out-Null }
    catch { $record=$_ }
    Assert-True ($null -ne $record) 'Protocol fixture did not fail.'
    $d=Get-SafeLauncherDiagnostic $record 'LoadCsv'
    Assert-True ($d.Category -eq $fixture.category) 'Protocol failure cause was concealed.'
    Assert-True (($d|ConvertTo-Json -Compress) -notmatch 'SYNTHETIC_SECRET|Bearer|invalid\.example|SyntheticPerson') 'Protocol data escaped redaction.'
    if($fixture.category -eq 'ProtocolRejected'){Assert-True ($d.ProtocolCode -eq '-32602') 'Numeric protocol code was lost.'}
}
$record=$null
$response=@{result=@{exceptionDetails=@{exception=@{description=$sensitive}}}}|ConvertTo-Json -Depth 8 -Compress
try {Invoke-PageExpression (New-FakeClient $response) 'true'|Out-Null}catch{$record=$_}
Assert-True ((Get-SafeLauncherDiagnostic $record 'InjectEngine').Category -eq 'BrowserScriptRejected') 'Browser exception was not safely classified.'

$folder=Join-Path $PSScriptRoot ('.diagnostic-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($folder)|Out-Null
try{
    $missing=Join-Path $folder 'does-not-exist.csv'
    $output=Join-Path $folder 'must-not-be-created.csv'
    $pwsh=(Get-Process -Id $PID).Path
    $result=& $pwsh -NoLogo -NoProfile -File $entry -InputPath $missing -OutputPath $output `
        -Cloud Commercial -TenantId '00000000-0000-0000-0000-000000000000' `
        -UserPrincipalName 'synthetic@example.invalid' 2>&1
    Assert-True ($LASTEXITCODE -eq 1) 'Missing input did not fail.'
    $text=$result -join ' '
    Assert-True ($text -match 'Stage=InputInspect' -and $text -match 'Category=MissingInput' -and
        $text -match 'Input file does not exist') 'Missing input root cause is not explicit.'
    Assert-True ($text -match 'Line=[1-9][0-9]*') 'Failure line number missing.'
    Assert-True ($text -notmatch [regex]::Escape($folder)) 'Private path was printed.'
    Assert-True (-not [IO.File]::Exists($output) -and -not [IO.File]::Exists($missing)) 'A source or output CSV was created.'
}finally{[IO.Directory]::Delete($folder,$true)}
Write-Host 'synthetic diagnostics: passed, missing input explicit before launch or output creation, exception and HTTP categories, bounded supported sample selection, strict decoder, protocol JSON and errors classified, sensitive content suppressed'
