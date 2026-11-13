#Requires -Version 7.0
param([switch]$Worker,[string]$Scenario='Success',[string]$FixtureRoot,[string]$EntryPath,[switch]$ExpectLegacyStall,[string[]]$Cases)
# Actual launcher + unchanged transport + real JS engine. Only the browser/CDP
# peer and manual identity answers are synthetic. No network/cloud access.
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$entry=if($EntryPath){$EntryPath}else{Join-Path $PSScriptRoot 'Invoke-EdgeHashValidation.ps1'}
function Assert-True([bool]$Condition,[string]$Message){if(-not $Condition){throw $Message}}
if($Worker){
    $env:TMP=$FixtureRoot;$env:TEMP=$FixtureRoot
    $env:MDE_WORKFLOW_SCENARIO=$Scenario
    $env:MDE_WORKFLOW_CLOUD=if($Scenario -in @('DoD','FirstSampleNotFound','AllSamplesNotFound','InitialUnauthorized','InitialForbidden','InitialRateLimited','InitialServerError')){'DoD'}else{'Commercial'}
    $env:MDE_WORKFLOW_PEER=Join-Path $PSScriptRoot 'workflow-peer.cjs'
    $env:MDE_WORKFLOW_NODE=(Get-Command node).Source
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Text.Json;
namespace MdeHashAccountSelection {
  public sealed class SignInClient : IDisposable {
    public int TargetedAuthorizationRequests {get{return 1;}}
    public bool AuthenticationFailed {get{return false;}}
    public void BeginAuthentication(string u,string h,string f,int timeoutSeconds) {}
    public void EndAuthentication() {}
    public void Connect(string url) {}
    public string Call(string method,string p) {
      if(method=="Page.getFrameTree")return "{\"result\":{\"frameTree\":{\"frame\":{\"id\":\"main\"}}}}";
      if(method=="Runtime.evaluate"){
        string origin=Environment.GetEnvironmentVariable("MDE_WORKFLOW_CLOUD")=="DoD"?"https://security.apps.mil":"https://security.microsoft.com";
        return JsonSerializer.Serialize(new{result=new{result=new{value=JsonSerializer.Serialize(new{origin=origin,ready="complete"})}}});
      }
      return "{\"result\":{}}";
    }
    public void Dispose() {}
  }
}
namespace MdeHashExplorer {
  public sealed class CdpClient : IDisposable {
    private readonly Process peer;
    private readonly Queue<string> events=new Queue<string>();
    private string sample,hash,resource,portal,body="";
    private bool network,intercept;
    public static int QueryClicks,StartClicks,Configured,Closed;
    public static bool UIHidden,ResponseUntouched=true,ExactForm=true;
    public CdpClient(){
      var info=new ProcessStartInfo(Environment.GetEnvironmentVariable("MDE_WORKFLOW_NODE")){
        UseShellExecute=false,RedirectStandardInput=true,RedirectStandardOutput=true
      };
      info.ArgumentList.Add(Environment.GetEnvironmentVariable("MDE_WORKFLOW_PEER"));
      peer=Process.Start(info);
    }
    public void Connect(string url) {}
    public void Configure(string p,string r,string s,string h){
      portal=p;resource=r;sample=s;hash=h;Configured++;events.Clear();
    }
    public string[] Drain(){var result=events.ToArray();events.Clear();return result;}
    private void Push(object e){events.Enqueue(JsonSerializer.Serialize(e));}
    private void Respond(){
      string scenario=Environment.GetEnvironmentVariable("MDE_WORKFLOW_SCENARIO");
      string replyHash=scenario=="WrongHash"?new string('c',hash.Length):hash;
      int status=scenario=="InitialUnauthorized"?401:scenario=="InitialForbidden"?403:
        scenario=="InitialRateLimited"?429:scenario=="InitialServerError"?503:
        scenario=="AllSamplesNotFound" || (scenario=="FirstSampleNotFound" && hash==new string('a',40))?404:200;
      var file=new Dictionary<string,object>{
        [hash.Length==40?"sha1":"sha256"]=replyHash,["determinationType"]="Malware",
        ["determinationValue"]=hash.Length==40?"Synthetic.First":"Synthetic.Second",["size"]=14544,
        ["globalPrevalence"]=1,["isValidCertificate"]=false
      };
      body=status==200?JsonSerializer.Serialize(file):"{\"error\":{\"message\":\"Bearer SYNTHETIC_HTTP_SECRET\"}}";
      Push(new{kind="Network.responseReceived",requestId="net",url=resource+"/api/files/"+sample,status=status,mimeType="application/json",retryAfter=""});
      Push(new{kind="Network.loadingFinished",requestId="net",bytes=body.Length});
    }
    public string Call(string method,string parameters){
      if(method=="Page.navigate")return "{\"result\":{}}";
      if(method=="Browser.close"){Closed++;return "{\"result\":{}}";}
      if(method=="Network.enable"){network=true;return "{\"result\":{}}";}
      if(method=="Network.disable")return "{\"result\":{}}";
      if(method=="Fetch.disable"){intercept=false;return "{\"result\":{}}";}
      if(method=="Fetch.enable"){
        using(var doc=JsonDocument.Parse(parameters)){
          if(doc.RootElement.GetProperty("patterns")[0].GetProperty("urlPattern").GetString()!=resource+"/api/files/"+sample)
            throw new Exception("Replay interception was not exact.");
        }
        intercept=true;return "{\"result\":{}}";
      }
      if(method=="Fetch.continueRequest"){
        using(var doc=JsonDocument.Parse(parameters)){
          var p=doc.RootElement;
          if(p.TryGetProperty("headers",out _) || p.TryGetProperty("method",out _))throw new Exception("Headers or method overridden.");
          hash=p.GetProperty("url").GetString().Substring((resource+"/api/files/").Length);
        }
        Respond();return "{\"result\":{}}";
      }
      if(method=="Network.getResponseBody")return JsonSerializer.Serialize(new{result=new{body=body,base64Encoded=false}});
      if(method!="Runtime.evaluate")throw new Exception("Unexpected synthetic protocol command.");
      string expression;
      using(var doc=JsonDocument.Parse(parameters))expression=doc.RootElement.GetProperty("expression").GetString();
      if(expression=="true" && QueryClicks==0 && Configured>0)
        throw new Exception("Passive manual capture reached without any automatic query trigger.");
      peer.StandardInput.WriteLine(JsonSerializer.Serialize(new{expression=expression}));
      string line=peer.StandardOutput.ReadLine();
      if(line==null)throw new Exception("Runtime peer stopped.");
      using(var doc=JsonDocument.Parse(line)){
        var r=doc.RootElement;
        if(r.TryGetProperty("fixtureError",out var error))
          return JsonSerializer.Serialize(new{result=new{exceptionDetails=new{exception=new{description=error.GetString()}}}});
        int clicked=r.GetProperty("queryClicks").GetInt32();
        StartClicks=r.GetProperty("startClicks").GetInt32();
        UIHidden=r.GetProperty("directGetControlsHidden").GetBoolean();
        ResponseUntouched &= r.GetProperty("responseUntouched").GetBoolean();
        if(clicked>QueryClicks){
          if(clicked!=QueryClicks+1 || !network || Configured<1 || StartClicks!=1)throw new Exception("Observer was not armed before query click.");
          ExactForm &= r.GetProperty("lastMethod").GetString()=="GET" &&
            r.GetProperty("lastUrl").GetString()==resource+"/api/files/"+sample &&
            r.GetProperty("lastBodyEmpty").GetBoolean();
          if(!ExactForm)throw new Exception("Full URL GET empty body was not populated.");
          QueryClicks=clicked;
          if(intercept)Push(new{kind="Fetch.requestPaused",requestId="pause",networkId="net",url=resource+"/api/files/"+sample,method="GET",safe=true});
          else{
            Push(new{kind="Network.requestWillBeSent",requestId="net",url=resource+"/api/files/"+sample,method="GET",safe=true});
            Respond();
          }
        }
        object value=r.GetProperty("value").ValueKind==JsonValueKind.Undefined?null:(object)r.GetProperty("value");
        return JsonSerializer.Serialize(new{result=new{result=new{value=value}}});
      }
    }
    public void Dispose(){
      peer.StandardInput.Close();
      if(!peer.WaitForExit(5000))peer.Kill();
      peer.Dispose();
    }
  }
}
'@
    function global:Start-Process {param($FilePath,$ArgumentList,[switch]$PassThru) return [pscustomobject]@{HasExited=$true}}
    function global:Test-Path {
        param([string]$LiteralPath,$PathType)
        if($LiteralPath -like '*Microsoft\Edge\Application\msedge.exe'){return $true}
        $p=@{LiteralPath=$LiteralPath};if($PathType){$p.PathType=$PathType}
        return Microsoft.PowerShell.Management\Test-Path @p
    }
    function global:Invoke-RestMethod {
        param([uri]$Uri,$TimeoutSec,[switch]$NoProxy)
        if($Uri.Host -ne '127.0.0.1'){throw 'Cloud request prohibited.'}
        if($Uri.AbsolutePath -eq '/json/list'){return @([pscustomobject]@{type='page';url='about:blank';webSocketDebuggerUrl="ws://127.0.0.1:$($Uri.Port)/devtools/page/synthetic"})}
        throw [Net.Sockets.SocketException]::new(10061)
    }
    $global:Answers=[Collections.Generic.Queue[string]]::new()
    $global:Answers.Enqueue('synthetic@example.invalid');$global:Answers.Enqueue('00000000-0000-0000-0000-000000000000')
    function global:Read-Host {param($Prompt) return $global:Answers.Dequeue()}
    $global:LASTEXITCODE=0
    & $entry -InputPath (Join-Path $FixtureRoot 'input.csv') -OutputPath (Join-Path $FixtureRoot 'output.csv') `
        -Cloud $env:MDE_WORKFLOW_CLOUD -TenantId '00000000-0000-0000-0000-000000000000' -UserPrincipalName 'synthetic@example.invalid'
    $code=$LASTEXITCODE
    Write-Host "WorkflowClicks=$([MdeHashExplorer.CdpClient]::QueryClicks). StartClicks=$([MdeHashExplorer.CdpClient]::StartClicks). ExactForm=$([MdeHashExplorer.CdpClient]::ExactForm). UIHidden=$([MdeHashExplorer.CdpClient]::UIHidden). ResponseUntouched=$([MdeHashExplorer.CdpClient]::ResponseUntouched). Closed=$([MdeHashExplorer.CdpClient]::Closed)."
    exit $code
}
$root=Join-Path $PSScriptRoot ('.workflow-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
try{
    $pwsh=(Get-Process -Id $PID).Path
    $allCases=@('Success','DoD','PostMethod','FirstSampleNotFound','AllSamplesNotFound','InitialUnauthorized','InitialForbidden','InitialRateLimited','InitialServerError',
        'AmbiguousPath','AmbiguousEditor','AmbiguousRun','AmbiguousMethodTitle','AmbiguousResponse','AmbiguousRequestTextarea','MissingResponseBoundary','RevertedPath','WrongHash','StopBeforeSetup','StopAfterOne')
    if($ExpectLegacyStall){$cases=@('Baseline')}
    elseif($PSBoundParameters.ContainsKey('Cases')){
        foreach($case in $Cases){Assert-True ($case -in $allCases) "Unknown workflow scenario: $case."}
        $cases=$Cases
    }else{$cases=$allCases}
    foreach($case in $cases){
        $folder=Join-Path $root $case;[IO.Directory]::CreateDirectory($folder)|Out-Null
        $input=Join-Path $folder 'input.csv';$output=Join-Path $folder 'output.csv'
        [IO.File]::WriteAllText($input,"Indicator Value,Indicator Type,LookupStatus`r`n"+('a'*40)+",FileSha1,source-status`r`n"+('b'*64)+",FileSha256,source-status`r`n"+('a'*40)+",FileSha1,source-status`r`n")
        $before=(Get-FileHash $input).Hash
        $log=& $pwsh -NoLogo -NoProfile -File $PSCommandPath -Worker -Scenario $case -FixtureRoot $folder -EntryPath $entry 2>&1
        $exitCode=$LASTEXITCODE;$text=$log -join "`n"
        $success=$case -in @('Success','DoD','PostMethod','FirstSampleNotFound')
        if($case -eq 'Baseline'){
            Assert-True ($exitCode -eq 1 -and $text -match 'Within 120 seconds' -and
                $text -match 'WorkflowClicks=0' -and $text -match 'Stage=ExplorerCapture') 'Original launcher did not reproduce passive manual bootstrap.'
            Write-Host 'Expected baseline manual stall confirmed: actual old entrypoint requested manual setup and emitted no query.'
            continue
        }elseif($success){
            if($exitCode -ne 0){Write-Host $text}
            Assert-True ($exitCode -eq 0) "Actual automated workflow failed: $case."
            $clicks=if($case -eq 'FirstSampleNotFound'){5}else{4}
            Assert-True ($text -match "WorkflowClicks=$clicks" -and $text -match 'StartClicks=1' -and $text -match 'ExactForm=True') 'Expected capture, replay and two unique file lookups after one Start.'
            $report=@(Get-Content $output -Raw|ConvertFrom-Csv)
            $found=if($case -eq 'FirstSampleNotFound'){1}else{3}
            Assert-True ($report.Count -eq 3 -and @($report|Where-Object MDE_LookupStatus -eq Found).Count -eq $found) 'Actual engine did not save the expected completed intelligence rows.'
            Assert-True ($report[1].ThreatName -eq 'Synthetic.Second' -and $report[2].DuplicateOfInputRow -eq '1' -and
                $report[0].LookupStatus -eq 'source-status') 'Intelligence, duplicate reuse or source column preservation failed.'
            if($case -eq 'FirstSampleNotFound'){
                Assert-True ($report[0].MDE_LookupStatus -eq 'NotFound' -and $report[0].HttpStatus -eq '404' -and
                    $report[2].MDE_LookupStatus -eq 'NotFound' -and $report[2].HttpStatus -eq '404') 'The missing sample or its duplicate was not preserved as NotFound.'
            }else{Assert-True ($report[0].ThreatName -eq 'Synthetic.First') 'First intelligence result missing.'}
        }elseif($case -in @('AllSamplesNotFound','InitialUnauthorized','InitialForbidden','InitialRateLimited','InitialServerError')){
            $expected=switch($case){
                AllSamplesNotFound {@{http=404;category='ExplorerFileNotFound';clicks=2}}
                InitialUnauthorized {@{http=401;category='ExplorerUnauthorized';clicks=1}}
                InitialForbidden {@{http=403;category='ExplorerForbidden';clicks=1}}
                InitialRateLimited {@{http=429;category='ExplorerRateLimited';clicks=1}}
                InitialServerError {@{http=503;category='ExplorerServiceFailure';clicks=1}}
            }
            Assert-True ($exitCode -eq 1 -and $text -match "Category=$($expected.category)" -and
                $text -match "HttpStatus=$($expected.http)") "Initial HTTP failure was concealed: $case."
            Assert-True ($text -match "WorkflowClicks=$($expected.clicks)" -and $text -match 'StartClicks=1') 'Initial failure sent an extra request or required another Start.'
            $report=@(Get-Content $output -Raw|ConvertFrom-Csv)
            Assert-True (@($report|Where-Object MDE_LookupStatus -ne NotProcessed).Count -eq 0 -and
                @($report|Where-Object Error -Match $expected.category).Count -eq 3) 'Unverified setup rows were mislabeled as lookup results.'
        }elseif($case -in @('StopBeforeSetup','StopAfterOne')){
            Assert-True ($exitCode -eq 1) 'Stop did not leave an incomplete result.'
            $clicks=if($case -eq 'StopBeforeSetup'){0}else{3}
            Assert-True ($text -match "WorkflowClicks=$clicks") 'Stop allowed an extra file request.'
            $report=@(Get-Content $output -Raw|ConvertFrom-Csv)
            Assert-True (@($report|Where-Object MDE_LookupStatus -eq NotProcessed).Count -ge 2) 'Stop mislabeled pending rows.'
        }else{
            Assert-True ($exitCode -eq 1) 'Unsafe form or response did not stop.'
            Assert-True ($text -match 'Category=ExplorerControlsUnavailable|Category=BrowserScriptRejected') 'Form or response rejection was not actionable.'
            $expected=if($case -eq 'WrongHash'){1}else{0}
            Assert-True ($text -match "WorkflowClicks=$expected") 'Ambiguous/unrecognized form issued a query, or response failure retried.'
            $report=@(Get-Content $output -Raw|ConvertFrom-Csv)
            Assert-True (@($report|Where-Object MDE_LookupStatus -ne NotProcessed).Count -eq 0) 'Pending setup rows were mislabeled as results.'
            Assert-True (@($report|Where-Object Error -Match 'Stopped before lookup').Count -eq 3) 'Pending report does not explain setup failure.'
        }
        Assert-True ($text -match 'UIHidden=True' -and $text -match 'ResponseUntouched=True' -and $text -match 'Closed=1') 'Controller view, response isolation or owned browser cleanup failed.'
        Assert-True ($text -notmatch 'SYNTHETIC_HTTP_SECRET|Bearer') 'An API error body escaped sanitized diagnostics.'
        Assert-True ((Get-FileHash $input).Hash -eq $before) 'Source CSV changed.'
        Write-Host "workflow scenario $case passed"
    }
    Write-Host 'synthetic automated workflow: passed, real engine and unchanged transport, one Start, full URL GET empty body, observer armed before click, capture plus replay before batch, intelligence CSV and duplicate reuse, ambiguous controls send no query, pending reports not clean'
}finally{[IO.Directory]::Delete($root,$true)}
