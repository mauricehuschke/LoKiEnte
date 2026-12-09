#requires -Version 7.4
[CmdletBinding()]
param([string]$InstallRoot=(Split-Path -Parent $PSScriptRoot),[switch]$DisableLmLink)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
foreach($file in @('Common.ps1','Runtime.ps1','ModelPool.ps1','Indexing.ps1','Router.ps1','DesktopRunner.ps1')){. (Join-Path $PSScriptRoot $file)}
Initialize-ShadowToolchainLogging -InstallRoot $InstallRoot
$lease=$null;$stopped=$false
try{
    $mode=Get-ShadowOperatingMode $InstallRoot
    $lease=Enter-ShadowOperatingMode -InstallRoot $InstallRoot -Mode $mode -Stopping
    $chain=Get-Content -LiteralPath (Join-Path $InstallRoot 'toolchain.json') -Raw|ConvertFrom-Json
    Assert-ShadowAcceptanceProfileClosed -InstallRoot $InstallRoot -CodePath $chain.codeExecutable
    $logs=Join-Path $InstallRoot 'runtime/link-logs'
    $poolPath=Join-Path $InstallRoot 'runtime/model-pool.json'
    if(Test-Path -LiteralPath $poolPath){
        $pool=Get-Content -LiteralPath $poolPath -Raw|ConvertFrom-Json
        Stop-ShadowModelRouter -InstallRoot $InstallRoot -Pool $pool -NodePath $chain.nodeExecutable -PowerShellPath $chain.powerShellExecutable
        if($mode -eq 'HybridClient'){
            Stop-ShadowEmbeddingModel -InstallRoot $InstallRoot -Pool $pool
            foreach($instance in @(Get-ShadowRemoteOwnedLoaded -Pool $pool -InstallRoot $InstallRoot -LogDirectory $logs)){
                Remove-ShadowRemoteInstance -Pool $pool -InstallRoot $InstallRoot -InstanceId $instance.identifier -LogDirectory $logs
            }
        }else{
            $owner=Get-SmpOwner -InstallRoot $InstallRoot
            foreach($instance in @(Get-SmpOwnedLoaded -Pool $pool -Owner $owner -LogDirectory $logs -IdleTimeoutSeconds 1)){
                Remove-SmpOwnedInstance -Pool $pool -Owner $owner -InstanceId $instance.identifier -LogDirectory $logs
            }
            Stop-ShadowEmbeddingModel -InstallRoot $InstallRoot -Pool $pool
        }
        $lms=$pool.LmsPath
    }elseif(Test-Path -LiteralPath (Join-Path $InstallRoot 'runtime/runtime-state.json')){
        $runtime=Get-Content -LiteralPath (Join-Path $InstallRoot 'runtime/runtime-state.json') -Raw|ConvertFrom-Json
        $lms=$runtime.LmsPath
        $loaded=@(Select-ShadowLocalLoaded -Loaded @(Invoke-LrJson -LmsPath $lms -Arguments @('ps','--json') -LogDirectory $logs) -LmsPath $lms -LogDirectory $logs)
        if(@($loaded|Where-Object {$_.identifier -cne $runtime.ModelId -or $null -ne (Get-LrProperty $_ 'deviceIdentifier' '__unknown__') -or $_.path -cne $runtime.ModelPath -or $_.status -cne 'idle' -or (Get-LrProperty $_ 'queued' -1) -ne 0}).Count){throw 'Foreign, busy or unverified model instances remain loaded. No mode switch is allowed.'}
        if($loaded.Count){
            $root=$runtime.ApiBaseUrl -replace '/v1/?$',''
            $result=Invoke-LrApi -Uri "$root/api/v1/models/unload" -Headers (Get-LrApiHeaders $runtime.ApiTokenEnvironmentVariable) -Method POST -Body @{instance_id=$runtime.ModelId} -TimeoutSeconds 120
            if((Get-LrProperty $result 'instance_id') -cne $runtime.ModelId){throw 'Single-model unload was not confirmed.'}
            $remaining=@(Select-ShadowLocalLoaded -Loaded @(Invoke-LrJson -LmsPath $lms -Arguments @('ps','--json') -LogDirectory $logs) -LmsPath $lms -LogDirectory $logs)
            if($remaining.Count){throw 'Loaded instances remain visible after single-model stop. No mode switch is allowed.'}
        }
    }else{
        $lms=Resolve-LocalLmsCommand
        $loaded=@(Select-ShadowLocalLoaded -Loaded @(Invoke-LrJson -LmsPath $lms -Arguments @('ps','--json') -LogDirectory $logs) -LmsPath $lms -LogDirectory $logs)
        if($loaded.Count){throw 'Model configuration is incomplete and loaded instances have no verified ownership. They remain unchanged; inspect LM Studio before retrying.'}
    }
    # LM Link is shared by other LM Studio uses; leave it unchanged unless requested.
    if($mode -ne 'Local' -and $DisableLmLink){
        $null=Invoke-LrNative -FilePath $lms -Arguments @('link','disable') -LogDirectory $logs -TimeoutSeconds 30
        $null=Assert-ShadowLinkDisabled -LmsPath $lms -LogDirectory $logs
    }
    $stopped=$true
    Write-ShadowMessage "$mode stopped. Another installed operating mode can now start." 'OK'
}catch{
    Write-ShadowToolchainEvent -Component 'Operating mode' -Level ERROR -Message $_.Exception.Message
    Write-Error -Message $_.Exception.Message -ErrorAction Continue
    exit 1
}finally{Exit-ShadowOperatingMode -Lease $lease -ClearLinkActive:$stopped}
