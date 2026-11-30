#requires -Version 7.4
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'ModelPool.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-hybrid-host-'+[guid]::NewGuid().ToString('N'))
$checks=0;$script:stops=0;$script:enables=0;$script:foreign=$false
function Assert-HostCase($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
function Assert-ShadowAcceptanceProfileClosed {param($InstallRoot,$CodePath)}
function Stop-ShadowModelRouter {param($InstallRoot,$Pool,$NodePath,$PowerShellPath);$script:stops++}
function Stop-ShadowEmbeddingModel {param($InstallRoot,$Pool)}
function Get-SmpOwnedLoaded {param($Pool,$Owner,$LogDirectory,$IdleTimeoutSeconds);if($script:foreign){throw 'A client instance is in use'};return @()}
function Invoke-LrNative {param($FilePath,$Arguments,$LogDirectory,$TimeoutSeconds);if(($Arguments -join ' ') -cne 'link enable'){throw 'Unexpected operation'};$script:enables++;$script:link.status='online';$script:link.issues=@()}
function Invoke-LrJson {param($LmsPath,$Arguments,$LogDirectory);if(($Arguments -join ' ') -cne 'link status --json'){throw 'Unexpected read'};return $script:link}
try{
    Initialize-ShadowOperatingMode -InstallRoot $root -Mode HybridRemote
    $script:link=[pscustomobject]@{status='offline';issues=@('deviceDisabled');deviceIdentifier='host-device';peers=@()}
    $pool=[pscustomobject]@{SchemaVersion=2;Status='Ready';VerificationStatus='Verified';OwnerId=('a'*24);PrimaryAlias='coder';LmsPath='synthetic';BackendApiBaseUrl='http://127.0.0.1:1234/v1';RouterApiBaseUrl='http://127.0.0.1:1235/v1';Profiles=@()}
    foreach($alias in @('coder','review')){
        $pool.Profiles+=@([pscustomobject]@{Alias=$alias;Name=$alias;RouteId="shadow-$alias";InstanceId="owned-$alias";ModelPath="test/$alias.gguf";ModelKey="test/$alias";ExpectedPath="test/$alias.gguf";ContextLength=8192;OutputLimit=2048;VerificationState='Verified';SmokeTests=@{Chat='Passed';ToolCall='Passed';ToolResultRoundTrip='Passed'};Estimate=@{GpuOffload='0.8'}})
    }
    $chain=@{nodeExecutable='synthetic';powerShellExecutable='synthetic';codeExecutable='synthetic'}
    $null=Start-ShadowHybridHost -InstallRoot $root -Pool $pool -Toolchain $chain
    Assert-HostCase ($script:enables -eq 1 -and $script:stops -eq 1 -and (Test-Path -LiteralPath (Join-Path $root 'hybrid-host.json'))) 'Initial host start publishes a device-bound, verified manifest after cleanup and Link activation.'
    $script:foreign=$true
    $null=Start-ShadowHybridHost -InstallRoot $root -Pool $pool -Toolchain $chain
    Assert-HostCase ($script:enables -eq 1 -and $script:stops -eq 1) 'Repeated host startup must not stop or unload active clients.'
    $pool.Profiles[0].ContextLength=16384
    $failure=$null;try{Start-ShadowHybridHost -InstallRoot $root -Pool $pool -Toolchain $chain|Out-Null}catch{$failure=$_}
    Assert-HostCase ($failure -and $failure.Exception.Message -match 'manifest changed' -and $script:stops -eq 1) 'An active host configuration change requires an explicit stop before any destructive cleanup.'
    @{suite='Hybrid host lifecycle';passed=$true;checks=$checks;limitations='Real mode/manifest/state files; LM Link and model/editor boundaries are synthetic.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-hybrid-host-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
