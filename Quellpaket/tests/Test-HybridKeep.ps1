#requires -Version 7.4
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'ModelPool.ps1');. (Join-Path $SourceRoot 'Indexing.ps1');. (Join-Path $SourceRoot 'Router.ps1')
$tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $SourceRoot 'Setup.ps1'),[ref]$tokens,[ref]$errors)
if($errors.Count){throw 'Setup parse failure'}
$main=@($ast.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]})[0]
$node=@($main.Body.Statements|Where-Object {$_.Extent.Text.StartsWith("if(`$OperatingMode -eq 'HybridClient'){") -and $_.Extent.Text.Contains('Configure-ShadowHybridClient')})
if($node.Count -ne 1){throw 'Missing actual HybridClient setup branch'}
$actual=[scriptblock]::Create($node[0].Extent.Text)
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-hybrid-keep-'+[guid]::NewGuid().ToString('N'))
$checks=0;$script:config=$null
function Resolve-ShadowSetupLms {throw 'Keep contacted LM Studio'}
function Enable-ShadowHybridLink {throw 'Keep enabled LM Link'}
function Set-ShadowOperatingModeLinkActive {throw 'Keep changed the Link reservation'}
function Start-ShadowModelRouter {throw 'Keep started a router'}
function Install-ShadowSelectedModels {throw 'Keep downloaded models'}
function New-ShadowAgentConfiguration {param($InstallRoot,$ModelCatalog,$MainModel,$ApiBaseUrl,$ApiTokenEnvironmentVariable,$EmbeddingModelId,$EmbeddingApiBaseUrl);$script:config=@{endpoint=$ApiBaseUrl;embedding=$EmbeddingModelId};return @{Config=@{}}}
function Assert-KeepCase($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
try{
    $InstallRoot=$root;$OperatingMode='HybridClient';$ModelAction='Keep';$IndexingMode='Automatic';$report=@{warnings=@()};$toolchain=@{}
    [void][IO.Directory]::CreateDirectory((Join-Path $root 'runtime'))
    $pool=[pscustomobject]@{SchemaVersion=2;Status='Ready';OperatingMode='HybridClient';VerificationStatus='Verified';PrimaryAlias='coder';BackendApiBaseUrl='http://127.0.0.1:1234/v1';RouterApiBaseUrl='http://127.0.0.1:1235/v1';ApiTokenEnvironmentVariable='';ContextLength=8192;Profiles=@()}
    foreach($alias in @('coder','review')){$pool.Profiles+=@(@{Alias=$alias;InstanceId="owned-$alias";ModelPath="$alias.gguf";Name=$alias;RouteId="shadow-$alias";ContextLength=8192;OutputLimit=2048})}
    [IO.File]::WriteAllText((Join-Path $root 'runtime/model-pool.json'),($pool|ConvertTo-Json -Depth 10))
    [IO.File]::WriteAllText((Join-Path $root 'runtime/embedding-status.json'),'{"result":{"Status":"Ready","InstanceId":"owned-cpu"}}')
    . $actual
    Assert-KeepCase ($report.smokeTests -ceq 'NotRun' -and $report.router.Status -ceq 'NotStarted') 'Client Keep reuses saved evidence without enabling Link, starting models/router or downloading files.'
    Assert-KeepCase ($script:config.endpoint -ceq $pool.RouterApiBaseUrl -and $script:config.embedding -ceq 'owned-cpu') 'Client Keep preserves its saved route and CPU indexing configuration.'
    $ModelAction='Configure';$RemoteManifestPath=Join-Path $root 'invalid.json';$RemoteDeviceIdentifier='host'
    [IO.File]::WriteAllText($RemoteManifestPath,'{"schema":1,"kind":"wrong"}')
    $failure=$null;try{. $actual}catch{$failure=$_}
    Assert-KeepCase ($failure -and $failure.Exception.Message -notmatch 'Keep ') 'Invalid client Configure input must fail before Link/model/controller mutations.'
    @{suite='Hybrid client Keep and preflight';passed=$true;checks=$checks;limitations='Actual setup branch with real saved files and explicit native-operation rejection boundaries.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-hybrid-keep-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
