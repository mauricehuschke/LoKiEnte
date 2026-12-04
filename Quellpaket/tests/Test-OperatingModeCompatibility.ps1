#requires -Version 5.1
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'OperatingMode.ps1')
function Get-ShadowModeProcesses {return @()}
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-mode-compat-'+[guid]::NewGuid().ToString('N'))
try{
    $install=Join-Path $root 'local';$state=Join-Path $root 'coordination'
    Initialize-ShadowOperatingMode -InstallRoot $install -Mode Local
    $lease=Enter-ShadowOperatingMode -InstallRoot $install -Mode Local -CoordinationRoot $state
    Exit-ShadowOperatingMode $lease
    # Exercise replacement of an existing state file under .NET Framework too.
    $lease=Enter-ShadowOperatingMode -InstallRoot $install -Mode Local -CoordinationRoot $state
    Exit-ShadowOperatingMode $lease
    @{suite='Bootstrap operating-mode compatibility';passed=$true;powerShell=$PSVersionTable.PSVersion.ToString();checks=4;limitations='Real locks/JSON/atomic replacement; process discovery is substituted.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-mode-compat-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
