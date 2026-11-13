#Requires -Version 7.0
param([switch]$Worker,[string]$AnswerEncoded,[string]$FixtureRoot,[string]$EntryPath)
# Executes the actual launcher in fresh child PowerShell processes. Only Edge,
# prompts, loopback HTTP and the CDP peer are replaced. No browser is launched.
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$entry=if($EntryPath){$EntryPath}else{Join-Path $PSScriptRoot 'Invoke-EdgeHashValidation.ps1'}
function Assert-True([bool]$Condition,[string]$Message){if(-not $Condition){throw $Message}}
if($Worker){
    $env:TMP=$FixtureRoot; $env:TEMP=$FixtureRoot
    $scenario=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($AnswerEncoded))|ConvertFrom-Json
    $global:MdeFixtureAnswers=[Collections.Generic.Queue[string]]::new()
    $account='synthetic@example.invalid';$tenant='00000000-0000-0000-0000-000000000000'
    switch($scenario){
        VerifiedCase {$account='  SYNTHETIC@EXAMPLE.INVALID  '}
        WrongAccount {$account='different@example.invalid'}
        WrongTenant {$tenant='11111111-1111-1111-1111-111111111111'}
        CancelAccount {$account='CANCEL'}
        CancelTenant {$tenant='CANCEL'}
        EmptyAccount {$account=''}
        EmptyTenant {$tenant=''}
    }
    foreach($a in @($account,$tenant)){$global:MdeFixtureAnswers.Enqueue($a)}
    $global:MdeFixturePromptCount=0
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Text.Json;
namespace MdeHashExplorer {
  public class CdpClient : IDisposable {
    public static int Injected, Loaded, Closed, Confirmed, Configured, AuthStarted, AuthEnded;
    public int TargetedAuthorizationRequests { get; private set; }
    public bool AuthenticationFailed { get; private set; }
    private int readyChecks;
    private bool authEnabled;
    public void BeginAuthentication(string user,string host,string frame,int timeoutSeconds) {
      if(user!="synthetic@example.invalid" ||
         host!=((Scenario=="VerifiedDoD" || Scenario=="DefaultDoD") ? "login.microsoftonline.us" : "login.microsoftonline.com") || frame!="main" ||
         timeoutSeconds!=600)
        throw new Exception("Requested UPN or cloud not forwarded.");
      AuthStarted++;
    }
    public void EndAuthentication() {
      if(authEnabled) throw new Exception("Auth interception was not disabled.");
      if(Scenario=="EarlyPortal" && readyChecks<2) throw new Exception("Initial portal shell disarmed targeting too early.");
      AuthEnded++;
    }
    public static bool StopAnnotated;
    public static string Scenario;
    public void Connect(string url) {
      if(GetType().Name=="CdpClient" && AuthEnded!=1)
        throw new Exception("Original file transport attached before sign in teardown.");
    }
    public void Configure(string a,string b,string c,string d) {
      if(Confirmed!=1 || c!=new string('a',40) || d!=c) throw new Exception("CSV selection or console identity was not reused.");
      bool dod=Scenario=="VerifiedDoD" || Scenario=="DefaultDoD";
      if(a!=(dod ? "https://security.apps.mil" : "https://security.microsoft.com") ||
         b!=(dod ? "https://api-gov.securitycenter.microsoft.us" : "https://api.security.microsoft.com"))
        throw new Exception("Wrong cloud portal or file API.");
      Configured++;throw new Exception("Fixture stops before API requests.");
    }
    public string[] Drain() { return new string[0]; }
    private static string Remote(object value) {
      return JsonSerializer.Serialize(new {result=new {result=new {value=value}}});
    }
    public string Call(string method,string parameters) {
      if(method=="Page.getFrameTree") return "{\"result\":{\"frameTree\":{\"frame\":{\"id\":\"main\"}}}}";
      if(method=="Fetch.enable") {
        bool dod=Scenario=="VerifiedDoD" || Scenario=="DefaultDoD";
        string host=dod ? "login.microsoftonline.us" : "login.microsoftonline.com";
        string other=dod ? "login.microsoftonline.com" : "login.microsoftonline.us";
        if(AuthStarted!=1 || !parameters.Contains(host) ||
           !parameters.Contains("Document") || parameters.Contains(other))
          throw new Exception("Unbounded or wrong cloud authentication interception.");
        authEnabled=true;return "{\"result\":{}}";
      }
      if(method=="Page.navigate") {
        if(AuthStarted!=1 || !authEnabled) throw new Exception("UPN targeting missing before navigation.");
        using(var navigation=JsonDocument.Parse(parameters)) {
          string origin=(Scenario=="VerifiedDoD" || Scenario=="DefaultDoD") ? "https://security.apps.mil" : "https://security.microsoft.com";
          if(navigation.RootElement.GetProperty("url").GetString()!=origin+"/interoperability/api-explorer?tid=00000000-0000-0000-0000-000000000000")
            throw new Exception("Wrong cloud Explorer navigation.");
        }
        return "{\"result\":{}}";
      }
      if(method=="Browser.close") {Closed++;return "{\"result\":{}}";}
      if(method=="Fetch.disable") {authEnabled=false;return "{\"result\":{}}";}
      if(method=="Network.disable" || method=="Network.enable") return "{\"result\":{}}";
      if(method!="Runtime.evaluate") throw new Exception("Unexpected nonlocal request.");
      using(var doc=JsonDocument.Parse(parameters)) {
        string expression=doc.RootElement.GetProperty("expression").GetString();
        if(expression.StartsWith("JSON.stringify({origin:location.origin")) {
          if(Scenario=="AuthContinuationRejected") {
            AuthenticationFailed=true;throw new Exception("SYNTHETIC_ENTRY_SECRET");
          }
          readyChecks++;
          if(Scenario!="EarlyPortal" || readyChecks>1) TargetedAuthorizationRequests=1;
          return Remote("{\"origin\":\""+((Scenario=="VerifiedDoD" || Scenario=="DefaultDoD") ? "https://security.apps.mil" : "https://security.microsoft.com")+"\",\"ready\":\"complete\"}");
        }
        if(expression.Contains("const engineRun =") || expression.Contains(".mdeController.progress(") ||
           expression.Contains(".mdeController.stage(")) return Remote(true);
        if(expression.Contains(".mdeController.state()"))
          return Remote("{\"requested\":true,\"stopped\":false,\"phase\":\"Ready\"}");
        if(expression.Contains("const wanted=")) return Remote("prepared");
        if(expression.Contains("function classify(") && expression.Length>20000) {
          if(GetType().Name!="CdpClient" || AuthEnded!=1)
            throw new Exception("Sign in connection was not handed off to unchanged file transport.");
          Injected++;
          if(Scenario=="InjectRejected")
            return "{\"result\":{\"exceptionDetails\":{\"exception\":{\"description\":\"Bearer SYNTHETIC_ENTRY_SECRET\"}}}}";
          if(Scenario=="MalformedProtocol") return "not JSON SYNTHETIC_ENTRY_SECRET";
          return Remote(true);
        }
        if(expression.Contains(".loadCsv(")) {
          if(Scenario=="LoadRejected")
            return "{\"result\":{\"exceptionDetails\":{\"exception\":{\"description\":\"Bearer SYNTHETIC_ENTRY_SECRET\"}}}}";
          if(Scenario=="MissingRemoteValue")
            return "{\"result\":{\"result\":{\"type\":\"undefined\"}}}";
          int start=expression.IndexOf(".loadCsv(")+9;
          using(var csv=JsonDocument.Parse(expression.Substring(start,expression.Length-start-1))) {
            string text=csv.RootElement.GetString();
            if(!text.StartsWith("Indicator Value,Indicator Type") ||
               (Scenario!="NoEligible" && (!text.Contains("FileSha1") || !text.Contains("FileSha256"))))
              throw new Exception("Mixed algorithm source fixture missing.");
          }
          Loaded++;return Remote(2);
        }
        if(expression.Contains(".confirmIdentityFromController()")) {Confirmed++;return Remote(true);}
        if(expression.Contains(".firstSupportedHash()"))
          return Remote(Scenario=="NoEligible" ? "null" :
            JsonSerializer.Serialize(new {hash=new string('a',40),type="FileSha1",row=1}));
        if(expression.Contains(".hasSupportedHash(")) return Remote(true);
        if(expression.Contains(".recordStopReason(")) {StopAnnotated=true;return Remote(2);}
        if(expression.Contains(".setExplorerMode()") || expression.Contains(".stop()")) return Remote(true);
        if(expression.Contains(".state()"))
          return Remote(JsonSerializer.Serialize(new {busy=false,revision=1,finished=false,rows=2,
            identityConfirmed=Confirmed==1,stopRequested=false,terminalError=false,pending=(object)null}));
        if(expression.Contains(".csv()"))
          return Remote("\uFEFF\"InputRow\",\"LookupStatus\",\"NormalizedHash\",\"ResolvedIndicatorType\",\"Error\"\r\n\"1\",\"NotProcessed\",\"" +
            new string('a',40)+"\",\"FileSha1\",\"" +
            (StopAnnotated ? "Stopped before lookup. Stage=ExplorerSetup; Category=RuntimeFailure. No CSV lookup result was obtained." : "") +
            "\"\r\n\"2\",\"NotProcessed\",\""+new string('b',64)+"\",\"FileSha256\",\"\"\r\n");
        throw new Exception("Unexpected local expression.");
      }
    }
    public void Dispose() {}
  }
}
namespace MdeHashAccountSelection {
  public sealed class SignInClient : MdeHashExplorer.CdpClient {}
}
'@
    [MdeHashExplorer.CdpClient]::Scenario=$scenario
    function global:Start-Process {
        param($FilePath,$ArgumentList,[switch]$PassThru)
        if(($ArgumentList -join ' ') -notmatch '--user-data-dir=' -or
           ($ArgumentList -join ' ') -notmatch 'about:blank' -or
           ($ArgumentList -join ' ') -match '(?i)inprivate|login_hint|synthetic@|sso|broker'){
            throw 'Isolated profile launch and authenticated identity targeting must remain separate.'
        }
        return [pscustomobject]@{HasExited=$true}
    }
    function global:Test-Path {
        param([string]$LiteralPath,$PathType)
        if($LiteralPath -like '*Microsoft\Edge\Application\msedge.exe'){return $true}
        $p=@{LiteralPath=$LiteralPath}
        if($PathType){$p['PathType']=$PathType}
        return Microsoft.PowerShell.Management\Test-Path @p
    }
    function global:Invoke-RestMethod {
        param([uri]$Uri,$TimeoutSec,[switch]$NoProxy)
        if($Uri.Host -ne '127.0.0.1'){throw 'Nonlocal request prohibited.'}
        if($Uri.AbsolutePath -eq '/json/list'){
            return @([pscustomobject]@{type='page';url='about:blank';webSocketDebuggerUrl="ws://127.0.0.1:$($Uri.Port)/devtools/page/synthetic"})
        }
        throw [Net.Sockets.SocketException]::new(10061)
    }
    function global:Read-Host {
        param($Prompt)
        if($Prompt -match '^Are you authorized|Enter YES|tenant GUID|Enter one SHA1|SHA256 from the input'){throw 'Obsolete permission, sample hash or tenant GUID prompt.'}
        $global:MdeFixturePromptCount++
        return $global:MdeFixtureAnswers.Dequeue()
    }
    $inputFile=Join-Path $FixtureRoot 'input.csv'
    $outputFile=Join-Path $FixtureRoot 'output.csv'
    $cloud=if($scenario -eq 'VerifiedDoD'){'DoD'}else{'Commercial'}
    $launch=@{InputPath=$inputFile;OutputPath=$outputFile;TenantId='00000000-0000-0000-0000-000000000000'
        UserPrincipalName='synthetic@example.invalid';Verbose=$true}
    if($scenario -ne 'DefaultDoD'){$launch.Cloud=$cloud}
    & $entry @launch
    $code=$LASTEXITCODE
    Write-Host "FixtureInjected=$([MdeHashExplorer.CdpClient]::Injected). FixtureLoaded=$([MdeHashExplorer.CdpClient]::Loaded). FixtureClosed=$([MdeHashExplorer.CdpClient]::Closed). FixturePrompts=$global:MdeFixturePromptCount. FixtureConfirmed=$([MdeHashExplorer.CdpClient]::Confirmed). FixtureConfigured=$([MdeHashExplorer.CdpClient]::Configured). FixtureAuthStarted=$([MdeHashExplorer.CdpClient]::AuthStarted). FixtureAuthEnded=$([MdeHashExplorer.CdpClient]::AuthEnded)."
    exit $code
}
$root=Join-Path $PSScriptRoot ('.entry-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
try{
    $pwsh=(Get-Process -Id $PID).Path
    $index=0
    foreach($scenario in @('Verified','VerifiedCase','VerifiedDoD','DefaultDoD','EarlyPortal','AuthContinuationRejected','WrongAccount','WrongTenant','CancelAccount','CancelTenant','EmptyAccount','EmptyTenant',
        'InjectRejected','LoadRejected','MalformedProtocol','MissingRemoteValue','NoEligible')){
        $folder=Join-Path $root ([string](++$index))
        [IO.Directory]::CreateDirectory($folder)|Out-Null
        $inputFile=Join-Path $folder 'input.csv'
        $outputFile=Join-Path $folder 'output.csv'
        $text="Indicator Value,Indicator Type`r`n" + ('a'*40) + ",FileSha1`r`n" + ('b'*64) + ",FileSha256`r`n"
        if($scenario -eq 'NoEligible'){$text="Indicator Value,Indicator Type`r`n" + ('0'*32) + ",FileMd5`r`n" + ('b'*64) + ",FileSha1`r`n"}
        [IO.File]::WriteAllText($inputFile,$text)
        $before=[Convert]::ToBase64String([IO.File]::ReadAllBytes($inputFile))
        $encoded=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $scenario -Compress)))
        $result=& $pwsh -NoLogo -NoProfile -File $PSCommandPath -Worker -AnswerEncoded $encoded -FixtureRoot $folder -EntryPath $entry 2>&1
        $resultText=$result -join ' '
        Assert-True ($resultText -match 'FixtureAuthStarted=1') 'Actual entrypoint did not forward requested UPN into narrow authentication targeting.'
        if($scenario -ne 'AuthContinuationRejected'){
            Assert-True ($resultText -match 'FixtureAuthEnded=1') 'Actual entrypoint did not finish narrow authentication targeting.'
        }
        $accepted=$scenario -in @('Verified','VerifiedCase','VerifiedDoD','DefaultDoD','EarlyPortal')
        if($accepted){
            if($resultText -notmatch 'FixtureInjected=1' -or $resultText -notmatch 'FixtureLoaded=1'){
                $safe=([regex]::Matches($resultText,'(?:Stage|Category|Line|Type|FixtureInjected|FixtureLoaded|FixtureClosed|FixturePrompts)=[A-Za-z0-9]+')|ForEach-Object Value)-join '; '
                throw "Verified entrypoint fixture failed: $safe"
            }
            Assert-True ($resultText -match 'FixtureInjected=1' -and $resultText -match 'FixtureLoaded=1') 'Verified identity did not reach actual entrypoint injection and CSV load.'
            Assert-True ($resultText -match 'Stage=ExplorerCapture' -and $resultText -match 'FixturePrompts=2' -and
                $resultText -match 'FixtureConfirmed=1' -and $resultText -match 'FixtureConfigured=1') 'Verified identity and CSV sample were not reused automatically.'
            Assert-True ($resultText -match 'Selected CSV row 1 \(FileSha1\)' -and $resultText -notmatch 'Category=IdentityNotConfirmed') 'Automatic sample choice or controller identity reflection failed.'
            Assert-True ([IO.File]::Exists($outputFile) -and ([IO.FileInfo]::new($outputFile)).Length -gt 0) 'Initial mixed algorithm checkpoint was not saved.'
            Assert-True ($resultText -match 'Initial report checkpoint written for 2 input rows' -and $resultText -match 'Separate report checkpoint saved') 'Written checkpoint was not reported accurately.'
            Assert-True ([IO.File]::ReadAllText($outputFile) -match 'Stopped before lookup') 'Final setup failure left the pending report unexplained.'
            Assert-True ($resultText -notmatch 'AccountMismatch|TenantMismatch') 'Verified identity was rejected.'
        }elseif($scenario -eq 'AuthContinuationRejected'){
            Assert-True ($resultText -match 'Category=AccountSelectionFailed' -and
                $resultText -match 'FixtureInjected=0' -and $resultText -match 'FixturePrompts=0' -and
                $resultText -match 'FixtureConfirmed=0' -and $resultText -match 'FixtureConfigured=0' -and
                $resultText -notmatch 'SYNTHETIC_ENTRY_SECRET') 'Auth continuation rejection was swallowed, leaked data or reached identity approval.'
            Assert-True (-not [IO.File]::Exists($outputFile)) 'Failed account targeting created output.'
        }elseif($scenario -eq 'NoEligible'){
            Assert-True ($resultText -match 'Category=NoEligibleHashes' -and $resultText -match 'FixtureConfigured=0' -and
                $resultText -match 'FixturePrompts=2') 'No eligible CSV hash did not stop before API setup.'
        }elseif($scenario -in @('InjectRejected','LoadRejected','MalformedProtocol','MissingRemoteValue')){
            $stage=if($scenario -in @('InjectRejected','MalformedProtocol')){'InjectEngine'}else{'LoadCsv'}
            $category=switch($scenario){MalformedProtocol {'ProtocolJson'} MissingRemoteValue {'ProtocolShape'} default {'BrowserScriptRejected'}}
            Assert-True ($resultText -match "Stage=$stage" -and $resultText -match "Category=$category") 'Postidentity error was not correctly diagnosed.'
            Assert-True ($resultText -match 'FixtureInjected=1' -and $resultText -match 'FixtureLoaded=0' -and
                $resultText -match 'FixturePrompts=2') 'Postidentity fixture did not execute the expected call sequence.'
            Assert-True (-not [IO.File]::Exists($outputFile)) 'Failed browser import created an output file.'
            Assert-True ($resultText -notmatch '(?i)checkpoint saved|output CSV saved|checkpoint written|SYNTHETIC_ENTRY_SECRET|Bearer') 'Failed browser import printed data or a false saved message.'
        }else{
            Assert-True ($resultText -match 'Category=AccountMismatch|Category=TenantMismatch') 'Identity cancellation did not stop at verification.'
            Assert-True ($resultText -match 'FixtureInjected=0' -and $resultText -match 'FixtureLoaded=0') 'Unverified identity installed the engine.'
            Assert-True ($resultText -match 'FixtureConfirmed=0' -and $resultText -match 'FixtureConfigured=0') 'Unverified identity was reflected or API setup was attempted.'
            Assert-True (-not [IO.File]::Exists($outputFile)) 'Cancellation created an output CSV.'
            Assert-True ($resultText -notmatch '(?i)checkpoint saved|output CSV saved|checkpoint written') 'Cancellation printed a false saved message.'
            Assert-True ($resultText -match 'No output CSV created by this invocation') 'Cancellation did not explain output absence.'
        }
        Assert-True ($resultText -match 'FixtureClosed=1') 'Owned browser close was not requested.'
        Assert-True ([Convert]::ToBase64String([IO.File]::ReadAllBytes($inputFile)) -ceq $before) 'Entrypoint changed the source CSV.'
    }
    Write-Host 'synthetic actual entrypoint: passed, 17 scenarios, DoD default and explicit cloud portal, authentication and API endpoints, UPN forwarding separate from profile launch, early portal shell guarded, auth failure stops before prompts, unchanged file transport handoff, identity refusals and checkpoints safe, source unchanged'
}finally{[IO.Directory]::Delete($root,$true)}
