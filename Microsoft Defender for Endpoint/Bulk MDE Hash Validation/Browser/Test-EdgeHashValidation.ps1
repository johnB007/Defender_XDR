#Requires -Version 7.0
# Synthetic local tests only. No Edge launch, cloud authentication or API calls.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$entry = Join-Path $PSScriptRoot 'Invoke-EdgeHashValidation.ps1'
$tokens = $null
$errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($entry, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw 'Launcher PowerShell syntax is invalid.' }
function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
# Load only local helper definitions through their parsed AST. Do not execute main.
$helpers = $ast.FindAll({
    param($node)
    $node -is [Management.Automation.Language.FunctionDefinitionAst]
}, $true)
foreach ($helper in $helpers) {
    . ([scriptblock]::Create($helper.Extent.Text))
}
Add-Type -Path (Join-Path $PSScriptRoot 'ExplorerCdp.cs')
Initialize-CdpType
Assert-True ($null -ne ('MdeHashExplorer.CdpClient' -as [type])) 'CDP transport did not compile.'
$commands = $ast.FindAll({
    param($node)
    $node -is [Management.Automation.Language.CommandAst]
}, $true) | ForEach-Object { $_.GetCommandName() }
Assert-True ($ast.Extent.Text -notmatch 'Fetch\.enable.*login|Network\.getCookies|Storage\.getCookies') 'Authentication interception is prohibited.'
Assert-True ($ast.Extent.Text -notmatch 'get-access-token|Network\.getCookies|Storage\.getCookies|Authorization\s*=|Remove-Mde|DELETE /api') 'Prohibited credential or mutation operation found.'
$folder = Join-Path $PSScriptRoot ('.synthetic-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($folder) | Out-Null
try {
    $input = Join-Path $folder 'input.csv'
    $existing = Join-Path $folder 'existing.csv'
    $checkpoint = Join-Path $folder 'checkpoint.csv'
    [IO.File]::WriteAllText($input, "Indicator Value,Action,Notes`r`n" + ('a' * 40) + ',Block,"synthetic, original"')
    [IO.File]::WriteAllText($existing, 'Existing output must not change')
    $before = [Convert]::ToBase64String([IO.File]::ReadAllBytes($input))
    $existingBefore = [Convert]::ToBase64String([IO.File]::ReadAllBytes($existing))
    $pwsh = (Get-Process -Id $PID).Path
    foreach ($output in @($input, (Join-Path $folder '.\input.csv'), $existing)) {
        $result = & $pwsh -NoLogo -NoProfile -File $entry -InputPath $input -OutputPath $output `
            -Cloud DoD -TenantId '00000000-0000-0000-0000-000000000000' `
            -UserPrincipalName 'synthetic@example.invalid' 2>&1
        Assert-True ($LASTEXITCODE -eq 1) 'Unsafe output preflight did not fail.'
        Assert-True (($result -join ' ') -match 'OutputPath') 'Output preflight did not explain refusal.'
        Assert-True ([Convert]::ToBase64String([IO.File]::ReadAllBytes($input)) -ceq $before) 'Source CSV changed.'
        Assert-True ([Convert]::ToBase64String([IO.File]::ReadAllBytes($existing)) -ceq $existingBefore) 'Existing output CSV changed.'
    }
    $stream = [IO.FileStream]::new($checkpoint, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    try {
        $initial = [string][char]0xFEFF + '"Hash","LookupStatus"' + "`r`n" + '"synthetic","NotProcessed"'
        Write-ReportCheckpoint $stream $initial
        $final = [string][char]0xFEFF + '"Hash","LookupStatus"' + "`r`n" + '"synthetic","Found"'
        Write-ReportCheckpoint $stream $final
    } finally { $stream.Dispose() }
    Assert-True ([IO.File]::ReadAllText($checkpoint) -eq $final.TrimStart([char]0xFEFF)) 'Checkpoint CSV bytes were not retained correctly.'
    Assert-True ([Convert]::ToBase64String([IO.File]::ReadAllBytes($input)) -ceq $before) 'Source changed during checkpoint.'
    Write-Host 'synthetic launcher: passed, syntax valid, CDP compiled, three overwrite refusals, checkpoints verified, source unchanged'
} finally {
    [IO.Directory]::Delete($folder, $true)
}
