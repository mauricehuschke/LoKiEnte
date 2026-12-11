#requires -Version 7.4
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $SourceRoot 'ModelPool.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-hybrid-'+[guid]::NewGuid().ToString('N'))
$script:checks=0;$script:loads=0;$script:inferences=0;$script:loaded=@();$script:catalog=@()
function Assert-Hybrid($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
function Assert-HybridFailure($Action,$Pattern){$failure=$null;try{& $Action|Out-Null}catch{$failure=$_};Assert-Hybrid ($failure -and $failure.Exception.Message -match $Pattern) "Expected failure: $Pattern"}
$script:link=[pscustomobject]@{status='online';issues=@();deviceIdentifier='client-device';peers=@([pscustomobject]@{deviceIdentifier='host-device';status='connected'})}
function Ensure-SmpServer {param($Pool,$LogDirectory)}
function Get-LocalNvidiaGpu {throw 'HybridClient must not query its local GPU'}
function Invoke-LrJson {
    param($LmsPath,$Arguments,$LogDirectory)
    switch($Arguments[0]){'link'{return $script:link};'ls'{return $script:catalog};'ps'{return $script:loaded};default{throw 'Unexpected CLI command'}}
}
function Invoke-LrModelCommand {
    param($LmsPath,[string[]]$Arguments,$LogDirectory,$TimeoutSeconds)
    if($Arguments[0] -cne 'load' -or $Arguments -notcontains '--exact' -or $Arguments -contains '--local'){throw 'Remote load must use the separate exact remote path'}
    $script:loads++
    $model=@($script:catalog|Where-Object {$_.path -ceq $Arguments[1]})[0]
    $script:loaded+=@([pscustomobject]@{identifier=$Arguments[$Arguments.IndexOf('--identifier')+1];path=$model.path;deviceIdentifier=$model.deviceIdentifier;contextLength=[int]$Arguments[$Arguments.IndexOf('--context-length')+1];parallel=1;queued=0;status='idle';selectedVariant=''})
}
function Invoke-LrApi {
    param($Uri,$Headers,$Method,$Body,$TimeoutSeconds)
    if($Uri -notlike '*/models/unload'){throw 'Unexpected API request'}
    $script:loaded=@($script:loaded|Where-Object {$_.identifier -cne $Body.instance_id})
    return [pscustomobject]@{instance_id=$Body.instance_id}
}
function Test-LrModelInference {
    param($ApiBaseUrl,$ModelId,$Headers)
    $script:inferences++
    return [pscustomobject]@{Chat='Passed';ToolCall='Passed';ToolResultRoundTrip='Passed'}
}
function Invoke-LrNative {param($FilePath,$Arguments,$LogDirectory,$TimeoutSeconds);if(($Arguments -join ' ') -cne 'link enable'){throw 'Unexpected Link mutation'}}
try{
    Initialize-ShadowOperatingMode -InstallRoot $root -Mode HybridClient
    $profiles=@('coder','review')|ForEach-Object {
        [pscustomobject]@{Alias=$_;Name="Example 7B Q4_K_M";ModelPath="test/$_/model.gguf";ModelKey="test/$_";ExpectedPath="test/$_/model.gguf";SelectedVariant='';ContextLength=8192;OutputLimit=2048;Interleaved='reasoning_content';GpuOffload='max';VerificationState='Verified';SmokeTests=@{Chat='Passed';ToolCall='Passed';ToolResultRoundTrip='Passed'}}
    }
    $manifest=@{schema=1;kind='lokiente-hybrid-host';mode='HybridRemote';deviceIdentifier='host-device';installationId=('a'*32);primaryAlias='coder';profiles=@($profiles)}
    $path=Join-Path $root 'host.json';[IO.File]::WriteAllText($path,($manifest|ConvertTo-Json -Depth 12))
    $script:catalog=@($profiles|ForEach-Object {[pscustomobject]@{path=$_.ModelPath;modelKey=$_.ModelKey;deviceIdentifier='host-device';type='llm';selectedVariant=''}})
    $pool=Configure-ShadowHybridClient -InstallRoot $root -LmsPath synthetic -ManifestPath $path -DeviceIdentifier host-device -Port 1234 -RouterPort 1235 -ApiTokenEnvironmentVariable ''
    Assert-Hybrid ($pool.Status -ceq 'Ready' -and $pool.VerificationStatus -ceq 'Verified' -and $script:inferences -eq 2) 'Each host role must pass real orchestration of chat/tool/round-trip checks before Ready.'
    Assert-Hybrid ($pool.Profiles[0].InstanceId -like 'Example-7B-Q4_K_M--via-*' -and $pool.Profiles[1].InstanceId -like 'Example-7B-Q4_K_M-instance-2--via-*') 'LM Link names identify the model independently of the Kilo role.'
    $result=Switch-ShadowLocalModel -InstallRoot $root -Alias review
    Assert-Hybrid ($result.DeviceIdentifier -ceq 'host-device' -and $result.Alias -ceq 'review' -and $script:loaded.Count -eq 1) 'The existing controller entry must dispatch HybridClient roles to the bound device and unload only its own prior role.'
    $before=$script:loads
    $duplicate=$script:catalog[0]|Select-Object *;$duplicate.deviceIdentifier=$null;$script:catalog+=@($duplicate)
    Assert-HybridFailure {Switch-ShadowLocalModel -InstallRoot $root -Alias coder} 'multiple devices'
    Assert-Hybrid ($script:loads -eq $before) 'A local duplicate must block before loading or local fallback.'
    $script:catalog=@($script:catalog|Where-Object {$null -ne $_.deviceIdentifier})
    $script:link.peers[0].status='disconnected'
    Assert-HybridFailure {Switch-ShadowLocalModel -InstallRoot $root -Alias coder} 'offline'
    Assert-Hybrid ($script:loads -eq $before) 'A disconnected bound host must not trigger another load.'
    $script:link.peers[0].status='connected'
    $script:loaded[0].status='busy'
    Assert-HybridFailure {Switch-ShadowLocalModel -InstallRoot $root -Alias coder} 'busy'
    $script:loaded[0].status='idle';$script:loaded[0].identifier='foreign-instance'
    Assert-HybridFailure {Switch-ShadowLocalModel -InstallRoot $root -Alias coder} 'foreign'
    Assert-Hybrid ($script:loaded[0].identifier -ceq 'foreign-instance') 'Foreign remote models must survive rejection.'
    Assert-HybridFailure {Read-ShadowHybridManifest -Path $path -DeviceIdentifier wrong-device} 'does not match'
    $badManifest=$manifest|ConvertTo-Json -Depth 12|ConvertFrom-Json
    $badManifest.profiles[0].OutputLimit=9000
    $badPath=Join-Path $root 'bad-host.json';[IO.File]::WriteAllText($badPath,($badManifest|ConvertTo-Json -Depth 12))
    Assert-HybridFailure {Read-ShadowHybridManifest -Path $badPath -DeviceIdentifier host-device} 'invalid or unverified'
    $readyLink=Enable-ShadowHybridLink -LmsPath synthetic -LogDirectory $root -Attempts 1
    Assert-Hybrid ($readyLink.status -ceq 'online') 'Client provisioning and restart can enable their configured Link without selecting local models.'
    Assert-HybridFailure {Assert-ShadowLinkDisabled -LmsPath synthetic -LogDirectory $root} 'LM Link is enabled'
    $script:link.status='offline';$script:link.issues=@('deviceDisabled')
    $null=Assert-ShadowLinkDisabled -LmsPath synthetic -LogDirectory $root
    Assert-Hybrid $true 'Local mode may proceed only after the shared Link is disabled and offline.'
    $script:link.issues=@('notLoggedIn')
    Assert-HybridFailure {Enable-ShadowHybridLink -LmsPath synthetic -LogDirectory $root -Attempts 1} 'sign-in'
    $script:link.issues=@()
    Assert-HybridFailure {Enable-ShadowHybridLink -LmsPath synthetic -LogDirectory $root -Attempts 1} 'deadline'
    # Host/Local view with LM Link kept enabled: lms ps also lists peer-hosted instances.
    $script:link=[pscustomobject]@{status='online';issues=@();deviceIdentifier='host-device';peers=@([pscustomobject]@{deviceIdentifier='peer-device';status='connected'})}
    $null=Assert-ShadowLinkLocalUse -LmsPath synthetic -LogDirectory $root
    Assert-Hybrid $true 'Local model work may proceed while a shared LM Link stays online.'
    $script:link.status='stopping'
    Assert-HybridFailure {Assert-ShadowLinkLocalUse -LmsPath synthetic -LogDirectory $root} 'still connecting or disconnecting'
    $script:link.status='online'
    $hostPool=[pscustomobject]@{LmsPath='synthetic';OperatingMode='HybridRemote';OwnerId='hostowner'}
    $hostOwner=[pscustomobject]@{OwnerId='hostowner';Entries=@([pscustomobject]@{InstanceId='shadow-hostowner-coder';ModelPath='host/coder.gguf';Verified=$true;Origin='verified-explicit-load'})}
    $peerInstance=[pscustomobject]@{identifier='qwen3.5-9b';path='peer/model.gguf';deviceIdentifier='peer-device';status='idle';queued=0}
    $ownedInstance=[pscustomobject]@{identifier='shadow-hostowner-coder';path='host/coder.gguf';deviceIdentifier=$null;status='idle';queued=0}
    $script:loaded=@($peerInstance,$ownedInstance)
    $owned=@(Get-SmpOwnedLoaded -Pool $hostPool -Owner $hostOwner -LogDirectory $root -IdleTimeoutSeconds 1)
    Assert-Hybrid ($owned.Count -eq 1 -and $owned[0].identifier -ceq 'shadow-hostowner-coder') 'A peer-hosted instance must be ignored while owned local instances remain controlled.'
    foreach($blocked in @(
        [pscustomobject]@{identifier='other';path='x.gguf';deviceIdentifier='unlisted-device';status='idle';queued=0},
        [pscustomobject]@{identifier='mine';path='x.gguf';deviceIdentifier='host-device';status='idle';queued=0},
        [pscustomobject]@{identifier='shadow-hostowner-coder';path='peer/coder.gguf';deviceIdentifier='peer-device';status='idle';queued=0},
        [pscustomobject]@{identifier='nodevice';path='x.gguf';status='idle';queued=0}
    )){
        $script:loaded=@($blocked,$ownedInstance)
        Assert-HybridFailure {Get-SmpOwnedLoaded -Pool $hostPool -Owner $hostOwner -LogDirectory $root -IdleTimeoutSeconds 1} 'not unambiguously local'
    }
    $script:link.peers=@()
    $script:loaded=@($peerInstance)
    Assert-HybridFailure {Get-SmpOwnedLoaded -Pool $hostPool -Owner $hostOwner -LogDirectory $root -IdleTimeoutSeconds 1} 'not unambiguously local'
    @{suite='Hybrid runtime orchestration';passed=$true;checks=$script:checks;limitations='CLI, HTTP and LM Link boundaries are synthetic. No real GPU, network, Kilo or LM Link acceptance.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-hybrid-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
