# Shared Windows PowerShell 5.1 bootstrap and PowerShell 7 manifest preflight.
# Reads local files only; no Link/model/tool mutations.
Set-StrictMode -Version Latest

function Read-ShadowHybridManifest {
    param([string]$Path,[string]$DeviceIdentifier)
    if(-not $Path -or -not(Test-Path -LiteralPath $Path -PathType Leaf)){
        throw "Hybrid host manifest not found: $Path. First provision/start HybridRemote, then copy its hybrid-host.json beside Provision-LoKiEnte-HybridClient.ps1 or pass -RemoteManifestPath."
    }
    $manifest=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -ErrorAction Stop
    if(-not $manifest -or -not $manifest.PSObject.Properties['deviceIdentifier'] -or $manifest.deviceIdentifier -isnot [string] -or [string]::IsNullOrWhiteSpace($manifest.deviceIdentifier)){
        throw 'Hybrid host manifest has no valid LM Link device identifier.'
    }
    if(-not $DeviceIdentifier){$DeviceIdentifier=$manifest.deviceIdentifier}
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
        foreach($check in @('Chat','ToolCall','ToolResultRoundTrip')){if(-not $profile.PSObject.Properties['SmokeTests'] -or -not $profile.SmokeTests -or -not $profile.SmokeTests.PSObject.Properties[$check] -or $profile.SmokeTests.$check -cne 'Passed'){throw 'The host model has not passed its inference checks.'}}
    }
    if(-not $aliases.Contains('review') -or (-not $aliases.Contains('coder') -and (-not $aliases.Contains('coder-high') -or -not $aliases.Contains('coder-fast')))){
        throw 'The host manifest has no complete coding/review pool.'
    }
    if(($aliases.Contains('coder') -and ($aliases.Contains('coder-high') -or $aliases.Contains('coder-fast'))) -or
       $manifest.primaryAlias -cnotin @('coder','coder-high') -or -not $aliases.Contains([string]$manifest.primaryAlias) -or
       @($manifest.profiles.ContextLength|Select-Object -Unique).Count -ne 1){throw 'The host manifest has inconsistent role or context limits.'}
    return $manifest
}

function Resolve-ShadowHybridClientManifest {
    param([string]$ManifestPath,[string]$InstallerDirectory,[string]$SavedManifestPath,[string]$DeviceIdentifier)
    $adjacent=if($InstallerDirectory){Join-Path $InstallerDirectory 'hybrid-host.json'}else{$null}
    $candidate=if($ManifestPath){$ManifestPath}
        elseif($adjacent -and (Test-Path -LiteralPath $adjacent)){$adjacent}
        elseif($SavedManifestPath){$SavedManifestPath}
        else{throw 'HybridClient Configure needs hybrid-host.json. First provision and start HybridRemote, then place its exported file beside Provision-LoKiEnte-HybridClient.ps1 or pass -RemoteManifestPath.'}
    $resolved=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($candidate)
    $manifest=Read-ShadowHybridManifest -Path $resolved -DeviceIdentifier $DeviceIdentifier
    return [pscustomobject]@{ManifestPath=$resolved;DeviceIdentifier=$manifest.deviceIdentifier}
}
