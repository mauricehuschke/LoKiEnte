#requires -Version 7.4
[CmdletBinding()]
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot),[string]$TestRoot,[switch]$Worker,[string]$Mode='Local',[string]$ReadyPath,[string]$ReleasePath)
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'OperatingMode.ps1')
# Only Windows process discovery is substituted. Locks, files, process creation,
# PID/start-time validation and inter-process races use the real implementation.
$script:observed=@()
function Get-ShadowModeProcesses {return $script:observed}
if($Worker){
    $lease=$null
    try{
        Initialize-ShadowOperatingMode -InstallRoot (Join-Path $TestRoot $Mode) -Mode $Mode
        $lease=Enter-ShadowOperatingMode -InstallRoot (Join-Path $TestRoot $Mode) -Mode $Mode -CoordinationRoot (Join-Path $TestRoot 'coordination')
        [IO.File]::WriteAllText($ReadyPath,'ACQUIRED')
        $clock=[Diagnostics.Stopwatch]::StartNew()
        while(-not(Test-Path -LiteralPath $ReleasePath)){
            if($clock.Elapsed.TotalSeconds -gt 25){throw 'Test worker timed out'}
            Start-Sleep -Milliseconds 50
        }
    }catch{[IO.File]::WriteAllText($ReadyPath,('BLOCKED: '+$_.Exception.Message));exit 2}
    finally{Exit-ShadowOperatingMode $lease}
    exit 0
}
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-modes-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$checks=0;$workers=[Collections.Generic.List[object]]::new()
function Assert-Mode($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
function Assert-ModeFailure($Action,$Pattern){$errorRecord=$null;try{& $Action|Out-Null}catch{$errorRecord=$_};Assert-Mode ($errorRecord -and $errorRecord.Exception.Message -match $Pattern) "Expected failure: $Pattern"}
function Start-ModeWorker($Role){
    $id=[guid]::NewGuid().ToString('N');$ready=Join-Path $root ($id+'.ready');$release=Join-Path $root ($id+'.release')
    $start=[Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path);$start.UseShellExecute=$false;$start.CreateNoWindow=$true
    foreach($arg in @('-NoProfile','-File',$PSCommandPath,'-SourceRoot',$SourceRoot,'-Worker','-TestRoot',$root,'-Mode',$Role,'-ReadyPath',$ready,'-ReleasePath',$release)){$start.ArgumentList.Add($arg)}
    $process=[Diagnostics.Process]::Start($start)
    $entry=@{process=$process;ready=$ready;release=$release};$workers.Add($entry);return $entry
}
function Wait-ModeWorker($Entry){
    $clock=[Diagnostics.Stopwatch]::StartNew()
    while(-not(Test-Path -LiteralPath $Entry.ready)){if($clock.Elapsed.TotalSeconds -gt 15){throw 'Test readiness timeout'};Start-Sleep -Milliseconds 30}
    return [IO.File]::ReadAllText($Entry.ready)
}
try{
    $first=Start-ModeWorker Local
    Assert-Mode ((Wait-ModeWorker $first) -ceq 'ACQUIRED') 'First mode must acquire the machine reservation.'
    $second=Start-ModeWorker HybridRemote
    Assert-Mode ((Wait-ModeWorker $second) -like 'BLOCKED:*Another LoKiEnte*') 'Another installation/mode must be rejected while the first process lives.'
    [IO.File]::WriteAllText($first.release,'release');Assert-Mode ($first.process.WaitForExit(10000)) 'Normal exit must complete.'
    $third=Start-ModeWorker HybridClient
    $thirdResult=Wait-ModeWorker $third
    Assert-Mode ($thirdResult -ceq 'ACQUIRED') "A completed mode must allow the next one: $thirdResult"
    $third.process.Kill();Assert-Mode ($third.process.WaitForExit(10000)) 'Bound test process must terminate.'
    $a=Start-ModeWorker Local;$b=Start-ModeWorker HybridRemote
    $outcomes=@((Wait-ModeWorker $a),(Wait-ModeWorker $b))
    Assert-Mode (@($outcomes|Where-Object {$_ -ceq 'ACQUIRED'}).Count -eq 1 -and @($outcomes|Where-Object {$_ -like 'BLOCKED:*'}).Count -eq 1) 'Two racing starts after a crash must have exactly one winner.'
    foreach($entry in @($a,$b)){[IO.File]::WriteAllText($entry.release,'release');$null=$entry.process.WaitForExit(10000)}
    $coordination=Join-Path $root 'coordination';$localRoot=Join-Path $root 'Local'
    $lease=Enter-ShadowOperatingMode -InstallRoot $localRoot -CoordinationRoot $coordination
    Set-ShadowOperatingModeLinkActive -Lease $lease
    Exit-ShadowOperatingMode $lease
    Assert-ModeFailure {Enter-ShadowOperatingMode -InstallRoot (Join-Path $root 'HybridRemote') -Mode HybridRemote -CoordinationRoot $coordination} 'Another LoKiEnte'
    $lease=Enter-ShadowOperatingMode -InstallRoot $localRoot -CoordinationRoot $coordination
    Exit-ShadowOperatingMode $lease -ClearLinkActive
    Assert-ModeFailure {Initialize-ShadowOperatingMode -InstallRoot $localRoot -Mode HybridClient} 'separate installation'
    $script:observed=@([pscustomobject]@{installRoot=$localRoot;mode='Local';pid=$PID;component='Editor'})
    Assert-ModeFailure {Enter-ShadowOperatingMode -InstallRoot $localRoot -CoordinationRoot $coordination -Provisioning} 'Close this installation'
    $script:observed=@()
    $file=Join-Path $coordination 'sessions.json';[IO.File]::WriteAllText($file,'{broken')
    Assert-ModeFailure {Enter-ShadowOperatingMode -InstallRoot $localRoot -CoordinationRoot $coordination} 'JSON'
    Assert-Mode ([IO.File]::ReadAllText($file) -ceq '{broken') 'Corrupt coordination state must be retained, never replaced by a successful start.'
    @{suite='Operating mode exclusion';passed=$true;checks=$checks;limitations='Real Windows locks/process races and crash recovery; Windows process inventory is substituted.'}|ConvertTo-Json
}finally{
    foreach($entry in $workers){try{if(-not $entry.process.HasExited){$entry.process.Kill();$null=$entry.process.WaitForExit(5000)}}finally{$entry.process.Dispose()}}
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-modes-*'){throw 'Unsafe cleanup'}
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
