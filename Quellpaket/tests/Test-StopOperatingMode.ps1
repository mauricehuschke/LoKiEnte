#requires -Version 7.4
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'ModelPool.ps1')
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $SourceRoot 'Stop-LoKiEnte.ps1'),[ref]$tokens,[ref]$errors)
if($errors.Count){throw 'Stop entry parser failure'}
$main=@($ast.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]})[0]
$body=[scriptblock]::Create(($main.Body.Statements|ForEach-Object {$_.Extent.Text}) -join "`n")
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-mode-stop-'+[guid]::NewGuid().ToString('N'))
$script:enter=(Get-Command Enter-ShadowOperatingMode).ScriptBlock
$script:events=[Collections.Generic.List[string]]::new();$checks=0
function Get-ShadowModeProcesses {return @()}
function Enter-ShadowOperatingMode {param($InstallRoot,$Mode,[switch]$Stopping);& $script:enter -InstallRoot $InstallRoot -Mode $Mode -Stopping:$Stopping -CoordinationRoot (Join-Path $root 'coordination')}
function Assert-ShadowAcceptanceProfileClosed {param($InstallRoot,$CodePath);if($script:editorOpen){throw 'Editor still open'}}
function Stop-ShadowModelRouter {param($InstallRoot,$Pool,$NodePath,$PowerShellPath);$script:events.Add('router-stop')}
function Get-ShadowRemoteOwnedLoaded {param($Pool,$InstallRoot,$LogDirectory);if($script:foreign){throw 'Foreign instance'};return @([pscustomobject]@{identifier='owned-model'})}
function Remove-ShadowRemoteInstance {param($Pool,$InstallRoot,$InstanceId,$LogDirectory);if($InstanceId -cne 'owned-model'){throw 'Wrong unload target'};$script:events.Add('owned-unload')}
function Stop-ShadowEmbeddingModel {param($InstallRoot,$Pool);$script:events.Add('cpu-stop')}
function Resolve-LocalLmsCommand {return 'synthetic-lms'}
$script:psResult=@();$script:linkStatus=[pscustomobject]@{status='offline';issues=@('deviceDisabled');peers=@()}
function Invoke-LrJson {param($LmsPath,$Arguments,$LogDirectory);if($Arguments[0] -ceq 'ps'){return $script:psResult};return $script:linkStatus}
function Invoke-LrNative {param($FilePath,$Arguments,$LogDirectory,$TimeoutSeconds);if(($Arguments -join ' ') -cne 'link disable'){throw 'Unexpected native mutation'};$script:events.Add('link-disable')}
function Write-ShadowMessage {param($Message,$Level)}
function Assert-Stop($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
try{
    $InstallRoot=Join-Path $root 'client'
    Initialize-ShadowOperatingMode -InstallRoot $InstallRoot -Mode HybridClient
    $chain=@{codeExecutable='synthetic-code';nodeExecutable='synthetic-node';powerShellExecutable='synthetic-pwsh'}
    [IO.File]::WriteAllText((Join-Path $InstallRoot 'toolchain.json'),($chain|ConvertTo-Json))
    $runtime=Join-Path $InstallRoot 'runtime';[void][IO.Directory]::CreateDirectory($runtime)
    $poolPath=Join-Path $runtime 'model-pool.json'
    [IO.File]::WriteAllText($poolPath,'{"LmsPath":"synthetic-lms"}')
    foreach($scenario in @('editor','foreign','owned','owned-disable-link','incomplete','peer-instance','unknown-device')){
        $lease=$null;$stopped=$false;$script:events.Clear()
        $script:editorOpen=$scenario -ceq 'editor';$script:foreign=$scenario -ceq 'foreign'
        $DisableLmLink=$scenario -ceq 'owned-disable-link'
        $script:psResult=@();$script:linkStatus=[pscustomobject]@{status='offline';issues=@('deviceDisabled');peers=@()}
        if($scenario -cin @('peer-instance','unknown-device')){
            # Shape observed from lms ps/link status on a host with LM Link enabled.
            $script:linkStatus=[pscustomobject]@{status='online';issues=@();deviceIdentifier='host-device';peers=@([pscustomobject]@{deviceIdentifier='peer-device';status='connected'})}
            $device=if($scenario -ceq 'peer-instance'){'peer-device'}else{'unlisted-device'}
            $script:psResult=@([pscustomobject]@{identifier='qwen3.5-9b';path='peer/model.gguf';deviceIdentifier=$device;status='idle';queued=0})
        }
        if($scenario -ceq 'incomplete'){Remove-Item -LiteralPath $poolPath}
        $failure=$null
        try{. $body}catch{$failure=$_}
        finally{Exit-ShadowOperatingMode -Lease $lease -ClearLinkActive:$stopped}
        switch($scenario){
            'editor'{Assert-Stop ($failure -and $events.Count -eq 0 -and -not $stopped) 'Open managed windows must block router, model and Link changes.'}
            'foreign'{Assert-Stop ($failure -and ($events -join ',') -ceq 'router-stop,cpu-stop' -and -not $stopped) 'Foreign/busy model evidence must prevent remote unload, Link disable and successful release.'}
            'owned'{Assert-Stop (-not $failure -and $stopped -and ($events -join ',') -ceq 'router-stop,cpu-stop,owned-unload') 'Stop must unload only the owned targets and leave the shared LM Link unchanged by default.'}
            'owned-disable-link'{Assert-Stop (-not $failure -and $stopped -and ($events -join ',') -ceq 'router-stop,cpu-stop,owned-unload,link-disable') '-DisableLmLink must disable Link only after owned targets were unloaded.'}
            'incomplete'{Assert-Stop (-not $failure -and $stopped -and $events.Count -eq 0) 'An interrupted first configuration with no loaded models must retain a usable stop path.'}
            'peer-instance'{Assert-Stop (-not $failure -and $stopped -and $events.Count -eq 0) 'An instance hosted by another connected LM Link peer must neither block stop nor be unloaded.'}
            'unknown-device'{Assert-Stop ($failure -and $failure.Exception.Message -match 'no verified ownership' -and -not $stopped) 'An instance on a device that is not a listed peer must still block stop.'}
        }
    }
    @{suite='Operating-mode stop lifecycle';passed=$true;checks=$checks;limitations='Real entry body, files and machine-coordination mutex; editor/router/model/Link boundaries are synthetic.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-mode-stop-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
