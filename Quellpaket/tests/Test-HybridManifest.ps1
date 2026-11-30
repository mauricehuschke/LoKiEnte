#requires -Version 5.1
param([string]$RepositoryRoot=(Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $RepositoryRoot 'Quellpaket/HybridManifest.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('lokiente-manifest-'+[guid]::NewGuid().ToString('N'))
$checks=0
function Assert-Manifest($Value,$Message){if(-not $Value){throw $Message};$script:checks++}
function Assert-ManifestFailure($Action,$Pattern){$failure=$null;try{& $Action|Out-Null}catch{$failure=$_};Assert-Manifest ($failure -and $failure.Exception.Message -match $Pattern) "Expected failure: $Pattern; observed: $failure"}
function Write-HostFixture([string]$Path,[string]$Device='host-a'){
    $profiles=@('coder','review')|ForEach-Object {@{Alias=$_;Name=$_;ModelPath="test/$_.gguf";ModelKey="test/$_";ContextLength=8192;OutputLimit=2048;GpuOffload='max';VerificationState='Verified';SmokeTests=@{Chat='Passed';ToolCall='Passed';ToolResultRoundTrip='Passed'}}}
    $data=@{schema=1;kind='lokiente-hybrid-host';mode='HybridRemote';deviceIdentifier=$Device;installationId=('a'*32);primaryAlias='coder';profiles=@($profiles)}
    [IO.File]::WriteAllText($Path,($data|ConvertTo-Json -Depth 12))
}
try{
    $installerDirectory=Join-Path $root "installer user's & [x]"
    $emptyDirectory=Join-Path $root 'empty'
    [void][IO.Directory]::CreateDirectory($installerDirectory)
    [void][IO.Directory]::CreateDirectory($emptyDirectory)
    $adjacent=Join-Path $installerDirectory 'hybrid-host.json'
    $external=Join-Path $root 'external manifest.json'
    Write-HostFixture $adjacent;Write-HostFixture $external 'host-b'
    $sourceBytes=[IO.File]::ReadAllBytes($adjacent)
    $binding=Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory
    Assert-Manifest ($binding.ManifestPath -ieq $adjacent -and $binding.DeviceIdentifier -ceq 'host-a') 'Adjacent manifest must resolve independently of the current working/install directory and derive its device identifier.'
    $binding=Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory -ManifestPath $external
    Assert-Manifest ($binding.ManifestPath -ieq $external -and $binding.DeviceIdentifier -ceq 'host-b') 'Explicit manifest path must take precedence over an adjacent manifest.'
    Push-Location -LiteralPath $root
    try{$binding=Resolve-ShadowHybridClientManifest -ManifestPath '.\external manifest.json'}finally{Pop-Location}
    Assert-Manifest ($binding.ManifestPath -ieq $external) 'Explicit relative paths must resolve against the current PowerShell location.'
    $binding=Resolve-ShadowHybridClientManifest -InstallerDirectory $emptyDirectory -SavedManifestPath $external -DeviceIdentifier 'host-b'
    Assert-Manifest ($binding.DeviceIdentifier -ceq 'host-b') 'Updates without an adjacent file must retain a usable saved manifest path.'
    $binding=Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory -SavedManifestPath (Join-Path $root 'old missing.json') -DeviceIdentifier 'host-a'
    Assert-Manifest ($binding.ManifestPath -ieq $adjacent) 'A fresh adjacent manifest must override a stale saved path for the same bound host.'
    Assert-ManifestFailure {Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory -ManifestPath (Join-Path $root 'missing.json')} 'manifest not found'
    Assert-ManifestFailure {Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory -DeviceIdentifier 'host-b'} 'does not match'
    Assert-ManifestFailure {Resolve-ShadowHybridClientManifest -InstallerDirectory $emptyDirectory} 'First provision and start HybridRemote'
    [IO.File]::WriteAllText($adjacent,'{"schema":1,"deviceIdentifier":"host-a","kind":"wrong"}')
    Assert-ManifestFailure {Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory -SavedManifestPath $external} 'does not match'
    [IO.File]::WriteAllText($adjacent,'invalid JSON')
    Assert-ManifestFailure {Resolve-ShadowHybridClientManifest -InstallerDirectory $installerDirectory -SavedManifestPath $external} 'JSON|Invalid|Unexpected|conversion'
    [IO.File]::WriteAllBytes($adjacent,$sourceBytes)
    $invalid=Get-Content -LiteralPath $adjacent -Raw|ConvertFrom-Json
    $invalid.profiles[0].OutputLimit=9000
    $invalidPath=Join-Path $root 'invalid profile.json';[IO.File]::WriteAllText($invalidPath,($invalid|ConvertTo-Json -Depth 12))
    Assert-ManifestFailure {Resolve-ShadowHybridClientManifest -ManifestPath $invalidPath} 'invalid or unverified'

    # Run the actual generated bootstrap selection block; only substitute its
    # script directory to keep the fixture outside the checkout.
    $tokens=$null;$errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $RepositoryRoot 'Provision-LoKiEnte-HybridClient.ps1'),[ref]$tokens,[ref]$errors)
    if($errors.Count){throw 'Generated client parser failure'}
    $nodes=@($ast.FindAll({param($node) $node -is [Management.Automation.Language.IfStatementAst] -and $node.Extent.Text.StartsWith("if(`$operatingMode -eq 'HybridClient' -and `$ModelAction -eq 'Configure'){") -and $node.Extent.Text.Contains('Resolve-ShadowHybridClientManifest')},$true))
    if($nodes.Count -ne 1){throw 'Expected one actual bootstrap manifest selection block.'}
    $actual=[scriptblock]::Create($nodes[0].Extent.Text.Replace('$PSScriptRoot','$InstallerDirectory').Replace('$PSBoundParameters','$InvocationArguments'))
    function Invoke-ActualBinding {
        param([string]$RemoteManifestPath,[string]$RemoteDeviceIdentifier,[hashtable]$Previous=@{},[string]$ModelAction='Configure')
        $operatingMode='HybridClient';$previousOptions=$Previous
        $InvocationArguments=$PSBoundParameters
        . $actual
        return @{ManifestPath=$RemoteManifestPath;DeviceIdentifier=$RemoteDeviceIdentifier}
    }
    $binding=Invoke-ActualBinding -Previous @{RemoteManifestPath=(Join-Path $root 'old missing.json');RemoteDeviceIdentifier='host-a'}
    Assert-Manifest ($binding.ManifestPath -ieq $adjacent -and $binding.DeviceIdentifier -ceq 'host-a') 'Actual bootstrap must prefer the adjacent update file while retaining the saved host binding.'
    Assert-ManifestFailure {Invoke-ActualBinding -Previous @{RemoteDeviceIdentifier='host-b'}} 'does not match'
    $binding=Invoke-ActualBinding -RemoteManifestPath $external -RemoteDeviceIdentifier 'host-b' -Previous @{RemoteDeviceIdentifier='host-a'}
    Assert-Manifest ($binding.ManifestPath -ieq $external -and $binding.DeviceIdentifier -ceq 'host-b') 'An explicit path and device must allow an intentional host selection.'
    Assert-ManifestFailure {Invoke-ActualBinding -RemoteManifestPath ''} 'cannot be empty'
    $null=Invoke-ActualBinding -ModelAction Keep
    Assert-Manifest $true 'Keep must not require a new manifest or initialize remote models.'
    $setupAst=[Management.Automation.Language.Parser]::ParseFile((Join-Path $RepositoryRoot 'Quellpaket/Setup.ps1'),[ref]$tokens,[ref]$errors)
    if($errors.Count){throw 'Setup parser failure'}
    $setupNode=@($setupAst.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.IfStatementAst] -and $_.Extent.Text.StartsWith("if(`$OperatingMode -eq 'HybridClient' -and `$ModelAction -eq 'Configure'){")})
    if($setupNode.Count -ne 1){throw 'Expected one direct setup manifest preflight.'}
    $actualSetup=[scriptblock]::Create($setupNode[0].Extent.Text.Replace('$PSBoundParameters','$InvocationArguments'))
    function Invoke-ActualSetupBinding {
        param([string]$RemoteManifestPath,[string]$RemoteDeviceIdentifier)
        $InvocationArguments=$PSBoundParameters
        $OperatingMode='HybridClient';$ModelAction='Configure';$InstallRoot=$installerDirectory
        . $actualSetup
        return @{ManifestPath=$RemoteManifestPath;DeviceIdentifier=$RemoteDeviceIdentifier}
    }
    $optionsPath=Join-Path $installerDirectory 'provisioning-options.json'
    [IO.File]::WriteAllText($optionsPath,'{"RemoteDeviceIdentifier":"host-a"}')
    $binding=Invoke-ActualSetupBinding
    Assert-Manifest ($binding.ManifestPath -ieq $adjacent -and $binding.DeviceIdentifier -ceq 'host-a') 'Direct setup must derive the adjacent manifest and retain the saved device binding.'
    Assert-ManifestFailure {Invoke-ActualSetupBinding -RemoteManifestPath $external} 'does not match'
    $binding=Invoke-ActualSetupBinding -RemoteManifestPath $external -RemoteDeviceIdentifier 'host-b'
    Assert-Manifest ($binding.DeviceIdentifier -ceq 'host-b') 'Direct setup permits an intentional explicit device change.'
    Assert-Manifest ([Convert]::ToBase64String([IO.File]::ReadAllBytes($adjacent)) -ceq [Convert]::ToBase64String($sourceBytes)) 'Manifest discovery must preserve the transferred file.'
    @{suite='Hybrid manifest discovery and bootstrap binding';passed=$true;checks=$checks;powerShell=$PSVersionTable.PSVersion.ToString();limitations='Synthetic local manifests and actual bootstrap selection; no LM Link or two-PC acceptance.'}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root);$tempBase=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($tempBase,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'lokiente-manifest-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
