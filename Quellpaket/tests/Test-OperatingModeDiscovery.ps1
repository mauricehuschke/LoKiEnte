#requires -Version 7.4
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'OperatingMode.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-mode-discovery-'+[guid]::NewGuid().ToString('N'))
$script:inventory=@();$checks=0
function Get-CimInstance {param($ClassName,$Filter,$OperationTimeoutSec,$ErrorAction);return $script:inventory}
function Assert-Discovery($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
function Set-Discovery($Command){
    $script:inventory=@([pscustomobject]@{ProcessId=$PID;CreationDate=(Get-Process -Id $PID).StartTime;CommandLine=$Command})
}
try{
    Initialize-ShadowOperatingMode -InstallRoot $root -Mode HybridRemote
    [IO.File]::WriteAllText((Join-Path $root 'shadow-local-ai-install.json'),'{"product":"ShadowLocalAI"}')
    Set-Discovery ('"C:\Program Files\Microsoft VS Code\Code.exe" --user-data-dir "'+$root+'\vscode-data" --new-window "C:\Example project"')
    $result=@(Get-ShadowModeProcesses)
    Assert-Discovery ($result.Count -eq 1 -and $result[0].mode -ceq 'HybridRemote' -and $result[0].installRoot -ieq $root -and (Test-ShadowModeProcess $result[0])) 'Real Windows argv parsing must identify the managed profile and a live native process identity.'
    Set-Discovery ('node.exe "'+$root+'\app\ModelRouter.mjs" --config "'+$root+'\runtime\model-pool.json"')
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 1) 'A surviving managed router must block another mode even after registry loss.'
    Set-Discovery ('"'+$root+'\tooling\desktop-runner\LoKiEnte.exe"')
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'A desktop launcher which has not acquired a mode must not make two racing starts reject each other.'
    Set-Discovery ('"'+$root+'\tooling\desktop-runner\LoKiEnte.exe" --editor "'+$root+'\runtime\launch-requests\fixture.json"')
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 1) 'An editor collector remains part of the active installation.'
    Set-Discovery 'node.exe C:\unrelated\ModelRouter.mjs'
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'Unrelated similarly named scripts are not adopted as LoKiEnte processes.'
    Set-Discovery $null
    $blocked=$false;try{Get-ShadowModeProcesses|Out-Null}catch{$blocked=$_.Exception.Message -match 'Cannot inspect'}
    Assert-Discovery $blocked 'Unavailable process evidence must prevent a successful conflict check.'
    $identity=[pscustomobject]@{pid=$PID;createdUtcTicks=((Get-Process -Id $PID).StartTime.ToUniversalTime().AddSeconds(-1).Ticks.ToString())}
    Assert-Discovery (-not(Test-ShadowModeProcess $identity)) 'A live PID with a different creation time cannot retain a stale reservation.'
    @{suite='Operating-mode process discovery';passed=$true;checks=$checks;limitations='Real Windows argv/native process handles; CIM inventory is synthetic.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-mode-discovery-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
