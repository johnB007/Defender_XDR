#Requires -Version 7.0
# Synthetic URLs and loopback CDP only. No Edge, cloud sign in or API calls.
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-True([bool]$Condition,[string]$Message){if(-not $Condition){throw $Message}}
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Invoke-EdgeHashValidation.ps1'),[ref]$tokens,[ref]$errors)
Assert-True ($errors.Count -eq 0) 'Launcher syntax invalid.'
$initializer=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Initialize-AccountSelectionType'},$true)
. ([scriptblock]::Create($initializer.Extent.Text))
Initialize-AccountSelectionType
$user='synthetic+admin@example.invalid'
$base='https://login.microsoftonline.us/organizations/oauth2/v2.0/authorize'
$query='client_id=synthetic&state=a%2Bb%26c&nonce=n%3D&redirect_uri=https%3A%2F%2Fportal.invalid%2F&code_challenge=synthetic&scope=openid'
$url=$base+'?'+$query+'&login_hint=wrong%40example.invalid&%6Cogin_hint=other&LOGIN_HINT=duplicate&domain_hint=old&prompt=none&sid=old'
$expected=$base+'?'+$query+'&prompt=login&login_hint=synthetic%2Badmin%40example.invalid'
$actual=[MdeHashAccountSelection.SignInClient]::TargetAuthorizationUrl($url,$user,'login.microsoftonline.us')
Assert-True ($actual -ceq $expected) 'Account hints not replaced exactly, or unrelated authorization bytes changed.'
foreach($path in @('/common/oauth2/authorize','/organizations/oauth2/v2.0/authorize/')){
    Assert-True ([MdeHashAccountSelection.SignInClient]::TargetAuthorizationUrl(('https://login.microsoftonline.com'+$path+'?prompt=none'),$user,'login.microsoftonline.com') -match 'prompt=login&login_hint=') 'Supported original authorization route missed.'
}
foreach($unsafe in @(
    $url.Replace('https:','http:'),$url.Replace('.us/','.us.evil.invalid/'),
    $url.Replace('.us/','.com/'),$url.Replace('.us/','.us:444/'),
    $url.Replace('https://','https://synthetic@'),($url+'#fragment'),
    $url.Replace('/authorize?','/token?'),$url.Replace('/authorize?','/authorize/extra?')
)){
    Assert-True ($null -eq [MdeHashAccountSelection.SignInClient]::TargetAuthorizationUrl($unsafe,$user,'login.microsoftonline.us')) 'Out of scope authentication URL rewritten.'
}
$client=[MdeHashAccountSelection.SignInClient]::new()
$client.BeginAuthentication($user,'login.microsoftonline.us','main')
function New-Pause([string]$Frame='main',[string]$Resource='Document',[string]$Verb='GET',[string]$Url=$url){
    return (@{method='Fetch.requestPaused';params=@{requestId='pause';frameId=$Frame;resourceType=$Resource;
        request=@{method=$Verb;url=$Url;headers=@{Cookie='SYNTHETIC_SECRET';Authorization='SYNTHETIC_SECRET'};postData='SYNTHETIC_SECRET'}}}|ConvertTo-Json -Depth 10 -Compress)
}
$continuation=$client.AuthenticationContinuation((New-Pause))|ConvertFrom-Json -AsHashtable
Assert-True ($continuation.Count -eq 2 -and $continuation['url'] -ceq $expected) 'Production auth projector did not request selected account.'
foreach($event in @((New-Pause -Frame child),(New-Pause -Resource XHR),(New-Pause -Url 'https://login.microsoftonline.us/common/login'))){
    $pass=$client.AuthenticationContinuation($event)|ConvertFrom-Json -AsHashtable
    Assert-True ($pass.Count -eq 1 -and $pass['requestId'] -eq 'pause') 'Unrelated request modified rather than passed through.'
}
$refused=$false
try{$client.AuthenticationContinuation((New-Pause -Verb POST))|Out-Null}catch{$refused=$true}
Assert-True $refused 'Unsupported authorization POST was rewritten.'
Assert-True ($null -eq $client.PSObject.Methods['Drain']) 'Sign in client must not keep an authentication event queue.'
$client.EndAuthentication()
Assert-True ($null -eq $client.AuthenticationContinuation((New-Pause))) 'Auth interception remained active after teardown.'
$client.Dispose()

# Real production Call over a local WebSocket. The peer withholds the original
# response until Fetch.continueRequest arrives, then returns that response BEFORE
# its continuation acknowledgement. Recursive synchronous Call loses that response.
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
namespace AccountSelectionFixture {
  public sealed class Peer : IDisposable {
    private readonly HttpListener listener = new HttpListener();
    public readonly int Port;
    public readonly Task Work;
    public bool Continued, ExactHints;
    public Peer(bool reject, bool ackFirst) : this(reject, ackFirst, 0) {}
    public Peer(bool reject, bool ackFirst, int delayMilliseconds) {
      var probe=new TcpListener(IPAddress.Loopback,0);probe.Start();
      Port=((IPEndPoint)probe.LocalEndpoint).Port;probe.Stop();
      listener.Prefixes.Add("http://127.0.0.1:"+Port+"/");listener.Start();
      Work=Task.Run(async () => {
        using(var timeout=new CancellationTokenSource(Math.Max(10000,delayMilliseconds+5000))) {
          var context=await listener.GetContextAsync();
          var accepted=await context.AcceptWebSocketAsync(null);
          using(var ws=accepted.WebSocket) {
            string command=await Read(ws,timeout.Token);
            int current;
            using(var doc=JsonDocument.Parse(command)) {
              if(doc.RootElement.GetProperty("method").GetString()!="Page.navigate")
                throw new Exception("Unexpected fixture command.");
              current=doc.RootElement.GetProperty("id").GetInt32();
            }
            await Send(ws,"{\"method\":\"Fetch.requestPaused\",\"params\":{\"requestId\":\"pause\",\"frameId\":\"main\",\"resourceType\":\"Document\",\"request\":{\"method\":\"GET\",\"url\":\"https://login.microsoftonline.us/common/oauth2/v2.0/authorize?state=synthetic&prompt=none&login_hint=wrong\",\"headers\":{\"Cookie\":\"SYNTHETIC_SECRET\"}}}}",timeout.Token);
            string continuation=await Read(ws,timeout.Token);
            int followup;
            using(var doc=JsonDocument.Parse(continuation)) {
              var root=doc.RootElement;
              Continued=root.GetProperty("method").GetString()=="Fetch.continueRequest";
              followup=root.GetProperty("id").GetInt32();
              var p=root.GetProperty("params");
              ExactHints=p.GetProperty("url").GetString()=="https://login.microsoftonline.us/common/oauth2/v2.0/authorize?state=synthetic&prompt=login&login_hint=synthetic%2Badmin%40example.invalid"
                && p.GetProperty("requestId").GetString()=="pause" && !p.TryGetProperty("headers",out _);
            }
            if(delayMilliseconds>0) await Task.Delay(delayMilliseconds,timeout.Token);
            string original="{\"id\":"+current+",\"result\":{\"frameId\":\"main\"}}";
            string ack="{\"id\":"+followup+ (reject ? ",\"error\":{\"code\":-1,\"message\":\"SYNTHETIC_SECRET\"}}" : ",\"result\":{}}");
            if(ackFirst){await Send(ws,ack,timeout.Token);await Send(ws,original,timeout.Token);}
            else {await Send(ws,original,timeout.Token);await Task.Delay(50);await Send(ws,ack,timeout.Token);}
            await Task.Delay(100);
          }
        }
      });
    }
    private static async Task<string> Read(WebSocket ws,CancellationToken token) {
      byte[] buffer=new byte[65536];
      using(var stream=new MemoryStream()) {
        WebSocketReceiveResult result;
        do {
          result=await ws.ReceiveAsync(new ArraySegment<byte>(buffer),token);
          if(result.MessageType==WebSocketMessageType.Close) throw new Exception("Fixture socket closed.");
          stream.Write(buffer,0,result.Count);
        } while(!result.EndOfMessage);
        return Encoding.UTF8.GetString(stream.ToArray());
      }
    }
    private static Task Send(WebSocket ws,string text,CancellationToken token) {
      return ws.SendAsync(new ArraySegment<byte>(Encoding.UTF8.GetBytes(text)),WebSocketMessageType.Text,true,token);
    }
    public void Dispose(){listener.Close();}
  }
}
'@
foreach($reject in @($false,$true)){
    foreach($ackFirst in @($false,$true)){
        $peer=[AccountSelectionFixture.Peer]::new($reject,$ackFirst)
        $client=[MdeHashAccountSelection.SignInClient]::new()
        try{
            $client.Connect("ws://127.0.0.1:$($peer.Port)/")
            $client.BeginAuthentication($user,'login.microsoftonline.us','main')
            $errorText='';$response=$null
            try{$response=$client.Call('Page.navigate','{"url":"https://portal.invalid/"}')}catch{$errorText=$_.Exception.Message}
            Assert-True ($peer.Work.Wait(5000)) 'Loopback CDP peer did not finish.'
            Assert-True ($peer.Continued -and $peer.ExactHints) 'Production receive loop did not resume targeted auth request while navigation awaited.'
            if($reject){
                Assert-True ($errorText -match 'continuation rejected' -and $errorText -notmatch 'SYNTHETIC_SECRET') 'Continuation failure ignored or exposed protocol data.'
            }else{
                Assert-True ($errorText -eq '' -and ($response|ConvertFrom-Json).result.frameId -eq 'main') 'Out of order continuation acknowledgement lost the original response.'
            }
            Assert-True ($client.AuthenticationFailed -eq $reject) 'Authentication failure did not latch closed.'
        }finally{$client.Dispose();$peer.Dispose()}
    }
}
$peer=[AccountSelectionFixture.Peer]::new($false,$false,31000)
$client=[MdeHashAccountSelection.SignInClient]::new()
try{
    $client.Connect("ws://127.0.0.1:$($peer.Port)/")
    $client.BeginAuthentication($user,'login.microsoftonline.us','main',60)
    $response=$client.Call('Page.navigate','{"url":"https://portal.invalid/"}')
    Assert-True (($response|ConvertFrom-Json).result.frameId -eq 'main' -and -not $client.AuthenticationFailed) 'Interactive sign in was aborted at the shorter command timeout.'
    Assert-True ($peer.Work.Wait(5000)) 'Delayed loopback CDP peer did not finish.'
}finally{$client.Dispose();$peer.Dispose()}
$client=[MdeHashAccountSelection.SignInClient]::new()
try{
    $client.BeginAuthentication($user,'login.microsoftonline.us','main',1)
    Start-Sleep -Milliseconds 1100
    $expired=$false
    try{$client.Call('Page.navigate','{}')|Out-Null}catch{
        $errorException=$_.Exception
        while($errorException.InnerException){$errorException=$errorException.InnerException}
        $expired=$errorException -is [TimeoutException]
    }
    Assert-True ($expired -and $client.AuthenticationFailed) 'The total interactive sign in deadline was not enforced.'
}finally{$client.Dispose()}
Write-Host 'synthetic account selection: passed, exact hints and scope, unsupported method refused, no auth queue retention, real loopback CDP continuation with both response orders and rejection, delayed authentication beyond 30 seconds, total login deadline, no cloud access'
