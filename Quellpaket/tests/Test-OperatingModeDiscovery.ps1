#requires -Version 5.1
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'OperatingMode.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-mode-discovery-'+[guid]::NewGuid().ToString('N'))
$script:inventory=@();$script:refresh=@();$script:failRefresh=$false;$checks=0
function Get-CimInstance {
    param($ClassName,$Filter,$OperationTimeoutSec,$ErrorAction)
    if($Filter -match 'ProcessId = (\d+)'){
        if($script:failRefresh){throw 'Synthetic process query denied'}
        $requestedId=[int]$Matches[1]
        return $script:refresh | Where-Object {$_.ProcessId -eq $requestedId -and $Filter.Contains("Name = '$($_.Name)'")}
    }
    return $script:inventory | Where-Object {$Filter.Contains("Name = '$($_.Name)'")}
}
function Assert-Discovery($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
function Set-Discovery($Command,$Name='node.exe'){
    $script:inventory=@([pscustomobject]@{Name=$Name;ProcessId=$PID;SessionId=1;CreationDate=(Get-Process -Id $PID).StartTime;CommandLine=$Command})
    $script:refresh=$script:inventory
}
try{
    Initialize-ShadowOperatingMode -InstallRoot $root -Mode HybridRemote
    [IO.File]::WriteAllText((Join-Path $root 'shadow-local-ai-install.json'),'{"product":"ShadowLocalAI"}')
    Set-Discovery ('"C:\Program Files\Microsoft VS Code\Code.exe" --user-data-dir "'+$root+'\vscode-data" --new-window "C:\Example project"') 'Code.exe'
    $result=@(Get-ShadowModeProcesses)
    Assert-Discovery ($result.Count -eq 1 -and $result[0].mode -ceq 'HybridRemote' -and $result[0].installRoot -ieq $root -and (Test-ShadowModeProcess $result[0])) 'Real Windows argv parsing must identify the managed profile and a live native process identity.'
    Set-Discovery ('node.exe "'+$root+'\app\ModelRouter.mjs" --config "'+$root+'\runtime\model-pool.json"')
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 1) 'A surviving managed router must block another mode even after registry loss.'
    Set-Discovery ('"'+$root+'\tooling\desktop-runner\LoKiEnte.exe"') 'LoKiEnte.exe'
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'A desktop launcher which has not acquired a mode must not make two racing starts reject each other.'
    Set-Discovery ('"'+$root+'\tooling\desktop-runner\LoKiEnte.exe" --editor "'+$root+'\runtime\launch-requests\fixture.json"') 'LoKiEnte.exe'
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 1) 'An editor collector remains part of the active installation.'
    Set-Discovery 'node.exe C:\unrelated\ModelRouter.mjs'
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'Unrelated similarly named scripts are not adopted as LoKiEnte processes.'
    foreach($shellName in @('powershell.exe','pwsh.exe')){
        Set-Discovery $null $shellName
        Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'Unrelated shells are outside legacy router/editor discovery.'
    }
    Set-Discovery $null
    $script:refresh=@()
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'A process which has exited by the second query must not block.'
    $script:refresh=@($script:inventory[0].PSObject.Copy())
    $script:refresh[0].Name='unrelated.exe'
    Assert-Discovery (@(Get-ShadowModeProcesses).Count -eq 0) 'A PID reused by another executable must not keep the original candidate alive.'
    $script:refresh[0].Name='node.exe'
    $script:refresh[0].CommandLine='node.exe "'+$root+'\app\ModelRouter.mjs"'
    $recovered=@(Get-ShadowModeProcesses)
    Assert-Discovery ($recovered.Count -eq 1 -and $recovered[0].installRoot -ieq $root) 'A readable managed router on retry must still be detected.'
    Set-Discovery $null
    $blocked=$false;try{Get-ShadowModeProcesses|Out-Null}catch{$blocked=$_.Exception.Message -match "node\.exe.*PID $PID"}
    Assert-Discovery $blocked 'A live unreadable candidate must block with its name and PID.'
    $script:failRefresh=$true
    $blocked=$false;try{Get-ShadowModeProcesses|Out-Null}catch{$blocked=$_.Exception.Message -match 'Synthetic process query denied'}
    Assert-Discovery $blocked 'A failed second query must not be interpreted as process exit.'
    $identity=[pscustomobject]@{pid=$PID;createdUtcTicks=((Get-Process -Id $PID).StartTime.ToUniversalTime().AddSeconds(-1).Ticks.ToString())}
    Assert-Discovery (-not(Test-ShadowModeProcess $identity)) 'A live PID with a different creation time cannot retain a stale reservation.'
    @{suite='Operating-mode process discovery';passed=$true;checks=$checks;limitations='Real Windows argv/native process handles; CIM inventory is synthetic.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-mode-discovery-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
