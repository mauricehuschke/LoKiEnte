# LM Link adapter. The local model controller keeps its strict --local contract.
# CLI contract: lmstudio-ai/lms src/subcommands/{load,list,link/status}.ts.
Set-StrictMode -Version Latest

function Enable-ShadowHybridLink {
    param([string]$LmsPath,[string]$LogDirectory,[ValidateRange(1,60)][int]$Attempts=15)
    $null=Invoke-LrNative -FilePath $LmsPath -Arguments @('link','enable') -LogDirectory $LogDirectory -TimeoutSeconds 30
    for($attempt=0;$attempt -lt $Attempts;$attempt++){
        $status=Get-ShadowLinkStatus -LmsPath $LmsPath -LogDirectory $LogDirectory
        if($status.status -ceq 'online' -and -not $status.issues.Count){return $status}
        if($status.issues.Count){
            $error=[InvalidOperationException]::new('LM Link needs account sign-in, device access or a compatible LM Studio version. Complete LM Link setup in LM Studio and retry. No model fallback was started.')
            $error.Data['ShadowHybridFailure']='remote_offline';throw $error
        }
        if($attempt+1 -lt $Attempts){Start-Sleep -Milliseconds 500}
    }
    $error=[InvalidOperationException]::new('LM Link did not become online before its connection deadline. Check the connection and retry; no local fallback was started.')
    $error.Data['ShadowHybridFailure']='remote_offline';throw $error
}

function Connect-ShadowHybridClient {
    param([string]$InstallRoot,$Pool)
    $lease=Enter-ShadowOperatingMode -InstallRoot $InstallRoot -Mode HybridClient
    try{
        Set-ShadowOperatingModeLinkActive -Lease $lease
        $logs=Join-Path $InstallRoot 'runtime/link-logs'
        $status=Enable-ShadowHybridLink -LmsPath $Pool.LmsPath -LogDirectory $logs
        $null=Assert-ShadowLinkPeer -Status $status -DeviceIdentifier $Pool.RemoteDeviceIdentifier
        foreach($profile in $Pool.Profiles){$null=Assert-ShadowRemoteProfile -Pool $Pool -Profile $profile -LogDirectory $logs}
        return $status
    }finally{Exit-ShadowOperatingMode -Lease $lease}
}

function Get-ShadowLinkStatus {
    param([string]$LmsPath,[string]$LogDirectory)
    $status=Invoke-LrJson -LmsPath $LmsPath -Arguments @('link','status','--json') -LogDirectory $LogDirectory
    if(-not $status.PSObject.Properties['issues'] -or -not $status.PSObject.Properties['peers'] -or $status.issues -isnot [array] -or $status.peers -isnot [array] -or
       (Get-LrProperty $status 'status') -cnotin @('offline','starting','stopping','online')){
        throw 'Unsupported LM Link status format. No model or device will be selected.'
    }
    return $status
}

function Assert-ShadowLinkDisabled {
    param([string]$LmsPath,[string]$LogDirectory)
    $status=Get-ShadowLinkStatus -LmsPath $LmsPath -LogDirectory $LogDirectory
    if($status.issues -cnotcontains 'deviceDisabled' -or $status.status -cne 'offline'){
        throw 'LM Link is enabled or still disconnecting. Stop the Hybrid mode or explicitly disable LM Link before starting local model work.'
    }
    return $status
}

function Assert-ShadowLinkPeer {
    param($Status,[string]$DeviceIdentifier)
    if(-not $DeviceIdentifier -or $DeviceIdentifier -ceq [string](Get-LrProperty $Status 'deviceIdentifier')){throw 'HybridClient requires an explicit remote LM Link device identifier.'}
    $peers=@($Status.peers|Where-Object {$_.deviceIdentifier -ceq $DeviceIdentifier})
    if($Status.status -cne 'online' -or $Status.issues.Count -or $peers.Count -ne 1 -or $peers[0].status -cne 'connected'){
        $error=[InvalidOperationException]::new('The bound LM Link device is offline, disconnected or ambiguous. No local fallback is allowed.')
        $error.Data['ShadowHybridFailure']='remote_offline';throw $error
    }
    return $peers[0]
}

function Read-ShadowHybridManifest {
    param([string]$Path,[string]$DeviceIdentifier)
    $manifest=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -ErrorAction Stop
    if($manifest.schema -ne 1 -or $manifest.kind -cne 'lokiente-hybrid-host' -or $manifest.mode -cne 'HybridRemote' -or
       -not $DeviceIdentifier -or $manifest.deviceIdentifier -cne $DeviceIdentifier -or $manifest.installationId -cnotmatch '^[a-f0-9]{32}$' -or $manifest.profiles -isnot [array]){
        throw 'Hybrid host manifest does not match the selected LM Link device.'
    }
    $aliases=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($profile in $manifest.profiles){
        if($profile.Alias -cnotin @('coder','coder-high','coder-fast','review','fast') -or -not $aliases.Add([string]$profile.Alias) -or
           -not $profile.ModelPath -or -not $profile.ModelKey -or ($profile.ContextLength -isnot [long] -and $profile.ContextLength -isnot [int]) -or
           ($profile.OutputLimit -isnot [long] -and $profile.OutputLimit -isnot [int]) -or
           $profile.ContextLength -lt 8192 -or $profile.ContextLength -gt 65536 -or $profile.OutputLimit -lt 1 -or $profile.OutputLimit -ge $profile.ContextLength -or
           $profile.VerificationState -cne 'Verified' -or $profile.GpuOffload -cnotin @('max','0.8','0.6')){
            throw 'The host manifest contains an invalid or unverified model profile.'
        }
        foreach($check in @('Chat','ToolCall','ToolResultRoundTrip')){if((Get-LrProperty $profile.SmokeTests $check) -cne 'Passed'){throw 'The host model has not passed its inference checks.'}}
    }
    if(-not $aliases.Contains('review') -or (-not $aliases.Contains('coder') -and (-not $aliases.Contains('coder-high') -or -not $aliases.Contains('coder-fast')))){
        throw 'The host manifest has no complete coding/review pool.'
    }
    if(($aliases.Contains('coder') -and ($aliases.Contains('coder-high') -or $aliases.Contains('coder-fast'))) -or
       $manifest.primaryAlias -cnotin @('coder','coder-high') -or -not $aliases.Contains([string]$manifest.primaryAlias) -or
       @($manifest.profiles.ContextLength|Select-Object -Unique).Count -ne 1){throw 'The host manifest has inconsistent role or context limits.'}
    return $manifest
}

function Get-ShadowHybridHostProfiles {
    param($Pool)
    foreach($profile in $Pool.Profiles){
        [ordered]@{Alias=$profile.Alias;Name=$profile.Name;ModelPath=$profile.ModelPath;ModelKey=$profile.ModelKey;ExpectedPath=$profile.ExpectedPath
            SelectedVariant=(Get-LrProperty $profile 'SelectedVariant' '');ContextLength=$profile.ContextLength;OutputLimit=$profile.OutputLimit
            Interleaved=(Get-LrProperty $profile 'Interleaved' 'reasoning_content');GpuOffload=(Get-LrProperty (Get-LrProperty $profile 'Estimate') 'GpuOffload' 'max');VerificationState=$profile.VerificationState;SmokeTests=$profile.SmokeTests}
    }
}

function Export-ShadowHybridManifest {
    param([string]$InstallRoot,$Pool,$LinkStatus)
    if($Pool.VerificationStatus -cne 'Verified' -or $LinkStatus.status -cne 'online' -or $LinkStatus.issues.Count -or -not $LinkStatus.deviceIdentifier){
        throw 'A host manifest requires verified models and an online LM Link identity.'
    }
    $manifest=[ordered]@{
        schema=1;kind='lokiente-hybrid-host';mode='HybridRemote';deviceIdentifier=$LinkStatus.deviceIdentifier
        installationId=(Get-Content -LiteralPath (Join-Path $InstallRoot 'installation-mode.json') -Raw|ConvertFrom-Json).installationId
        exportedUtc=[DateTime]::UtcNow.ToString('o');primaryAlias=$Pool.PrimaryAlias
        profiles=@(Get-ShadowHybridHostProfiles -Pool $Pool)
    }
    $path=Join-Path $InstallRoot 'hybrid-host.json'
    $null=Write-ShadowManagedFile -Path $path -Content ($manifest|ConvertTo-Json -Depth 12) -BackupRoot (Join-Path $InstallRoot 'backups/hybrid')
    return $path
}

function Start-ShadowHybridHost {
    param([string]$InstallRoot,$Pool,$Toolchain)
    Assert-SmpPool -Pool $Pool -RequireReady
    if($Pool.VerificationStatus -cne 'Verified'){throw 'HybridRemote requires all host models to have passed verification.'}
    $logs=Join-Path $InstallRoot 'runtime/link-logs'
    Assert-ShadowAcceptanceProfileClosed -InstallRoot $InstallRoot -CodePath $Toolchain.codeExecutable
    $statePath=Join-Path $InstallRoot 'runtime/hybrid-host-state.json'
    if(Test-Path -LiteralPath $statePath){
        $saved=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json
        $status=Get-ShadowLinkStatus -LmsPath $Pool.LmsPath -LogDirectory $logs
        $identity=Get-Content -LiteralPath (Join-Path $InstallRoot 'installation-mode.json') -Raw|ConvertFrom-Json
        if($saved.schema -eq 1 -and $saved.installationId -ceq $identity.installationId -and $saved.deviceIdentifier -ceq $status.deviceIdentifier -and
           $status.status -ceq 'online' -and -not $status.issues.Count -and (Test-Path -LiteralPath (Join-Path $InstallRoot 'hybrid-host.json'))){
            $manifest=Read-ShadowHybridManifest -Path (Join-Path $InstallRoot 'hybrid-host.json') -DeviceIdentifier $status.deviceIdentifier
            if(($manifest.profiles|ConvertTo-Json -Depth 12 -Compress) -cne ($saved.profiles|ConvertTo-Json -Depth 12 -Compress) -or
               (@(Get-ShadowHybridHostProfiles -Pool $Pool)|ConvertTo-Json -Depth 12 -Compress) -cne ($saved.profiles|ConvertTo-Json -Depth 12 -Compress)){
                throw 'The active host manifest changed. Stop the host before reconfiguring it.'
            }
            Write-ShadowMessage 'HybridRemote is already active. Connected clients and loaded models remain in use.' 'OK'
            return $status
        }
    }
    Stop-ShadowModelRouter -InstallRoot $InstallRoot -Pool $Pool -NodePath $Toolchain.nodeExecutable -PowerShellPath $Toolchain.powerShellExecutable
    Stop-ShadowEmbeddingModel -InstallRoot $InstallRoot -Pool $Pool
    $owner=Get-SmpOwner -InstallRoot $InstallRoot
    # Leave GPU memory for the remote client's exclusively owned instances.
    foreach($loaded in @(Get-SmpOwnedLoaded -Pool $Pool -Owner $owner -LogDirectory $logs -IdleTimeoutSeconds 1)){
        Remove-SmpOwnedInstance -Pool $Pool -Owner $owner -InstanceId $loaded.identifier -LogDirectory $logs
    }
    $status=Enable-ShadowHybridLink -LmsPath $Pool.LmsPath -LogDirectory $logs
    $path=Export-ShadowHybridManifest -InstallRoot $InstallRoot -Pool $Pool -LinkStatus $status
    $manifest=Read-ShadowHybridManifest -Path $path -DeviceIdentifier $status.deviceIdentifier
    $null=Write-ShadowManagedFile -Path $statePath -Content (@{schema=1;installationId=$manifest.installationId;deviceIdentifier=$status.deviceIdentifier;profiles=$manifest.profiles}|ConvertTo-Json -Depth 12)
    Write-ShadowMessage "HybridRemote is active. Bind the client to device $($status.deviceIdentifier) using $path. Stop with app/Stop-LoKiEnte.ps1 before changing modes." 'OK'
    return $status
}

function Assert-ShadowRemoteProfile {
    param($Pool,$Profile,[string]$LogDirectory)
    $status=Get-ShadowLinkStatus -LmsPath $Pool.LmsPath -LogDirectory $LogDirectory
    $null=Assert-ShadowLinkPeer -Status $status -DeviceIdentifier $Pool.RemoteDeviceIdentifier
    $models=@(Invoke-LrJson -LmsPath $Pool.LmsPath -Arguments @('ls','--llm','--json') -LogDirectory $LogDirectory)
    # --exact resolves the FIRST matching path, even across devices. Do not
    # invoke it when a local copy or a second remote copy can win resolution.
    $matching=@($models|Where-Object {(Get-LrProperty $_ 'path') -ceq $Profile.ModelPath})
    if($matching.Count -ne 1 -or (Get-LrProperty $matching[0] 'deviceIdentifier' '__unknown__') -cne $Pool.RemoteDeviceIdentifier -or
       (Get-LrProperty $matching[0] 'modelKey') -cne $Profile.ModelKey -or (Get-LrProperty $matching[0] 'type') -cne 'llm' -or
       [string](Get-LrProperty $matching[0] 'selectedVariant' '') -cne [string](Get-LrProperty $Profile 'SelectedVariant' '')){
        $error=[InvalidOperationException]::new('The exact remote model file is missing, changed or available on multiple devices. No approximate selection or local fallback is allowed.')
        $error.Data['ShadowHybridFailure']='remote_binding';throw $error
    }
    return $matching[0]
}

function Get-ShadowRemoteOwnedLoaded {
    param($Pool,[Parameter(Mandatory)][string]$InstallRoot,[string]$LogDirectory)
    $owner=Get-SmpOwner -InstallRoot $InstallRoot
    if($owner.OwnerId -cne $Pool.OwnerId){throw 'The remote pool does not match this installation owner.'}
    $loaded=@(Invoke-LrJson -LmsPath $Pool.LmsPath -Arguments @('ps','--json') -LogDirectory $LogDirectory)
    foreach($instance in $loaded){
        # Ignore other remote peers. Local instances and foreign instances on
        # the bound host block us; never unload somebody else's model.
        $device=Get-LrProperty $instance 'deviceIdentifier' '__unknown__'
        if($device -cne $Pool.RemoteDeviceIdentifier){
            if($null -eq $device -and (Test-ShadowOwnedClientEmbedding -Pool $Pool -Owner $owner -Instance $instance)){continue}
            if(@($Pool.Profiles|Where-Object {$_.InstanceId -ceq $instance.identifier}).Count){throw 'A managed model identifier appeared on the wrong device. No model was changed.'}
            if($null -eq $device -or $device -ceq '__unknown__'){throw 'A local or unidentified model is loaded. HybridClient will not use or unload it.'}
            continue
        }
        $profile=@($Pool.Profiles|Where-Object {$_.InstanceId -ceq $instance.identifier -and $_.ModelPath -ceq $instance.path})
        $owned=@($owner.Entries|Where-Object {$_.InstanceId -ceq $instance.identifier -and $_.ModelPath -ceq $instance.path -and $_.Origin -cin @('pending-explicit-load','verified-explicit-load')})
        if($profile.Count -ne 1 -or $owned.Count -ne 1 -or $instance.status -cne 'idle' -or [int](Get-LrProperty $instance 'queued' -1) -ne 0){
            $error=[InvalidOperationException]::new('The bound host has a busy, foreign or unverified instance. Finish its work before switching models.')
            $error.Data['ShadowHybridFailure']='remote_busy';throw $error
        }
        if([string](Get-LrProperty $instance 'selectedVariant' '') -cne [string](Get-LrProperty $profile[0] 'SelectedVariant' '')){throw 'The remote instance variant changed.'}
        $instance
    }
}

function Test-ShadowOwnedClientEmbedding {
    param($Pool,$Owner,$Instance)
    if((Get-LrProperty $Pool 'OperatingMode') -cne 'HybridClient' -or (Get-LrProperty $Instance 'type') -cne 'embedding' -or
       $null -ne (Get-LrProperty $Instance 'deviceIdentifier' '__unknown__') -or
       (Get-LrProperty $Instance 'identifier') -cne ('shadow-'+$Owner.OwnerId+'-embedding')){return $false}
    return (@($Owner.Entries|Where-Object {$_.InstanceId -ceq $Instance.identifier -and $_.ModelPath -ceq $Instance.path -and $_.Verified -eq $true -and $_.Origin -ceq 'verified-cpu-embedding' -and $_.GpuOffload -ceq 'off'}).Count -eq 1)
}

function Remove-ShadowRemoteInstance {
    param($Pool,[Parameter(Mandatory)][string]$InstallRoot,[string]$InstanceId,[string]$LogDirectory)
    $loaded=@(Get-ShadowRemoteOwnedLoaded -Pool $Pool -InstallRoot $InstallRoot -LogDirectory $LogDirectory|Where-Object {$_.identifier -ceq $InstanceId})
    if(-not $loaded.Count){return}
    if($loaded.Count -ne 1){throw 'Remote unload identity is ambiguous.'}
    $root=$Pool.BackendApiBaseUrl -replace '/v1/?$',''
    $response=Invoke-LrApi -Uri "$root/api/v1/models/unload" -Headers (Get-LrApiHeaders $Pool.ApiTokenEnvironmentVariable) -Method POST -Body @{instance_id=$InstanceId} -TimeoutSeconds 120
    if((Get-LrProperty $response 'instance_id') -cne $InstanceId){throw 'The remote unload was not confirmed.'}
    $remaining=@(Invoke-LrJson -LmsPath $Pool.LmsPath -Arguments @('ps','--json') -LogDirectory $LogDirectory|Where-Object {$_.identifier -ceq $InstanceId})
    if($remaining.Count){throw 'The remote instance remains loaded after unloading.'}
}

function Switch-ShadowRemoteModel {
    param([string]$InstallRoot,[string]$Alias,[switch]$Verify)
    $lock=Enter-SmpLock -InstallRoot $InstallRoot
    try{
        $pool=Get-Content -LiteralPath (Join-Path $InstallRoot 'runtime/model-pool.json') -Raw|ConvertFrom-Json
        if((Get-ShadowOperatingMode $InstallRoot) -cne 'HybridClient' -or (Get-LrProperty $pool 'OperatingMode') -cne 'HybridClient'){throw 'Remote model control requires a HybridClient installation and pool.'}
        Assert-SmpPool -Pool $pool
        $profiles=@($pool.Profiles|Where-Object {$_.Alias -ceq $Alias})
        if($profiles.Count -ne 1){throw 'Unknown or ambiguous remote model role.'}
        $profile=$profiles[0];$logs=Join-Path $InstallRoot 'runtime/link-logs'
        Ensure-SmpServer -Pool $pool -LogDirectory $logs
        $owner=Get-SmpOwner -InstallRoot $InstallRoot
        Restore-SmpPendingOwnership -InstallRoot $InstallRoot -Pool $pool -Owner $owner -LogDirectory $logs
        $null=Assert-ShadowRemoteProfile -Pool $pool -Profile $profile -LogDirectory $logs
        $loaded=@(Get-ShadowRemoteOwnedLoaded -Pool $pool -InstallRoot $InstallRoot -LogDirectory $logs)
        foreach($instance in $loaded|Where-Object {$_.identifier -cne $profile.InstanceId}){
            Remove-ShadowRemoteInstance -Pool $pool -InstallRoot $InstallRoot -InstanceId $instance.identifier -LogDirectory $logs
        }
        if(-not @($loaded|Where-Object {$_.identifier -ceq $profile.InstanceId}).Count){
            $owner=Get-SmpOwner -InstallRoot $InstallRoot
            Save-SmpOwnership -InstallRoot $InstallRoot -Owner $owner -InstanceId $profile.InstanceId -ModelPath $profile.ModelPath -Pending
            $null=Invoke-LrModelCommand -LmsPath $pool.LmsPath -Arguments @('load',$profile.ModelPath,'--exact','--context-length',"$($profile.ContextLength)",'--parallel','1','--gpu',$profile.GpuOffload,'--identifier',$profile.InstanceId,'--yes') -LogDirectory $logs -TimeoutSeconds 900
        }
        $actual=@(Get-ShadowRemoteOwnedLoaded -Pool $pool -InstallRoot $InstallRoot -LogDirectory $logs|Where-Object {$_.identifier -ceq $profile.InstanceId})
        if($actual.Count -ne 1 -or $actual[0].contextLength -ne $profile.ContextLength -or $actual[0].parallel -ne 1){throw 'Loaded remote instance does not match the requested device, model, context and parallelism.'}
        $owner=Get-SmpOwner -InstallRoot $InstallRoot
        Save-SmpOwnership -InstallRoot $InstallRoot -Owner $owner -InstanceId $profile.InstanceId -ModelPath $profile.ModelPath
        if($Verify){
            $profile.SmokeTests=Test-LrModelInference -ApiBaseUrl $pool.BackendApiBaseUrl -ModelId $profile.InstanceId -Headers (Get-LrApiHeaders $pool.ApiTokenEnvironmentVariable)
            foreach($check in @('Chat','ToolCall','ToolResultRoundTrip')){if((Get-LrProperty $profile.SmokeTests $check) -cne 'Passed'){throw 'Remote inference check failed.'}}
            $profile.VerificationState='Verified'
            Write-SmpJson -Path (Join-Path $InstallRoot 'runtime/model-pool.json') -Value $pool -InstallRoot $InstallRoot
        }elseif($profile.VerificationState -cne 'Verified'){throw 'The remote model has not passed inference verification.'}
        return [pscustomobject]@{Status='Ready';Alias=$Alias;ModelId=$profile.InstanceId;ContextLength=$profile.ContextLength;Parallel=1;VerificationState=$profile.VerificationState;DeviceIdentifier=$pool.RemoteDeviceIdentifier}
    }finally{$lock.Dispose()}
}

function Configure-ShadowHybridClient {
    param([string]$InstallRoot,[string]$LmsPath,[string]$ManifestPath,[string]$DeviceIdentifier,[int]$Port,[int]$RouterPort,[string]$ApiTokenEnvironmentVariable)
    $manifest=Read-ShadowHybridManifest -Path $ManifestPath -DeviceIdentifier $DeviceIdentifier
    $owner=Get-SmpOwner -InstallRoot $InstallRoot
    $pool=[pscustomobject]@{
        SchemaVersion=2;Status='Provisioning';OwnerId=$owner.OwnerId;PrimaryAlias=$manifest.primaryAlias;OperatingMode='HybridClient'
        RemoteDeviceIdentifier=$DeviceIdentifier;HostInstallationId=$manifest.installationId;VerificationStatus='Pending'
        BackendApiBaseUrl="http://127.0.0.1:$Port/v1";RouterApiBaseUrl="http://127.0.0.1:$RouterPort/v1"
        LmsPath=$LmsPath;ApiTokenEnvironmentVariable=$ApiTokenEnvironmentVariable;AllowPartialGpuOffload=$false;Profiles=@();ContextLength=8192
    }
    foreach($profile in $manifest.profiles){
        $copy=$profile|ConvertTo-Json -Depth 10|ConvertFrom-Json
        $copy|Add-Member -NotePropertyName RouteId -NotePropertyValue ('shadow-'+$copy.Alias)
        $copy|Add-Member -NotePropertyName InstanceId -NotePropertyValue ('shadow-'+$owner.OwnerId+'-'+$copy.Alias)
        $copy|Add-Member -NotePropertyName Parallel -NotePropertyValue 1
        $copy|Add-Member -NotePropertyName Estimate -NotePropertyValue $null
        $copy.VerificationState='Pending';$copy.SmokeTests=$null
        $pool.Profiles+=@($copy)
    }
    Assert-SmpPool -Pool $pool
    $logs=Join-Path $InstallRoot 'runtime/link-logs'
    Ensure-SmpServer -Pool $pool -LogDirectory $logs
    # Check every binding before any remote model is loaded or unloaded.
    foreach($profile in $pool.Profiles){$null=Assert-ShadowRemoteProfile -Pool $pool -Profile $profile -LogDirectory $logs}
    Write-SmpJson -Path (Join-Path $InstallRoot 'runtime/model-pool.json') -Value $pool -InstallRoot $InstallRoot
    foreach($profile in $pool.Profiles){$null=Switch-ShadowRemoteModel -InstallRoot $InstallRoot -Alias $profile.Alias -Verify}
    $pool=Get-Content -LiteralPath (Join-Path $InstallRoot 'runtime/model-pool.json') -Raw|ConvertFrom-Json
    $pool.Status='Ready';$pool.VerificationStatus='Verified';$pool.ContextLength=[int](($pool.Profiles|Measure-Object ContextLength -Minimum).Minimum)
    Write-SmpJson -Path (Join-Path $InstallRoot 'runtime/model-pool.json') -Value $pool -InstallRoot $InstallRoot
    $null=Switch-ShadowRemoteModel -InstallRoot $InstallRoot -Alias $pool.PrimaryAlias
    return $pool
}
