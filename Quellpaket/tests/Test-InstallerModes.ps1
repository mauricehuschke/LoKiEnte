#requires -Version 7.4
param([string]$RepositoryRoot=(Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
. (Join-Path $RepositoryRoot 'Quellpaket/Common.ps1')
$checks=0;$payloadHash=$null
$testRoot=Join-Path ([IO.Path]::GetTempPath()) ('loki-installer-location-'+[guid]::NewGuid().ToString('N'))
try{
    $probeDirectory=Join-Path $testRoot 'download'
    $workingDirectory=Join-Path $testRoot "install user's & [x]"
    $explicitDirectory=Join-Path $testRoot 'explicit target'
    [void][IO.Directory]::CreateDirectory($probeDirectory)
    [void][IO.Directory]::CreateDirectory($workingDirectory)
    $runner=Join-Path $probeDirectory 'Run-FromDirectory.ps1'
    # Windows PowerShell may fall back to System32 when its inherited native
    # directory contains wildcard characters. Select the user's PS location literally.
    [IO.File]::WriteAllText($runner,@'
param($WorkingPath,$InstallerPath,[string]$ExplicitRoot)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $WorkingPath
if($ExplicitRoot){& $InstallerPath -InstallRoot $ExplicitRoot}else{& $InstallerPath}
'@)
foreach($role in @('Local','HybridRemote','HybridClient')){
    $name=if($role -ceq 'Local'){'Provision-LoKiEnte.ps1'}else{"Provision-LoKiEnte-$role.ps1"}
    $file=Join-Path $RepositoryRoot $name
    $scriptText=[IO.File]::ReadAllText($file)
    $tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile($file,[ref]$tokens,[ref]$errors)
    if($errors.Count){throw "Invalid installer syntax: $name"};$checks++
    if($scriptText -notmatch ("(?m)^\`$operatingMode='"+[regex]::Escape($role)+"'\r?$") -or $ast.ParamBlock.Parameters.Name.VariablePath.UserPath -contains 'OperatingMode'){throw 'Standalone installers must fix their operating role rather than expose a role switch.'};$checks++
    # Execute the actual parameter/default initialization, stopping before any
    # bootstrap/guard/tool work. The download and working folders deliberately differ.
    $initializationEnd=$scriptText.IndexOf('$script:bootstrapStartedUtc=')
    if($initializationEnd -lt 0){throw 'Installer initialization boundary is missing.'}
    $probe=Join-Path $probeDirectory $name
    [IO.File]::WriteAllText($probe,$scriptText.Substring(0,$initializationEnd)+"`n@{root=`$InstallRoot;role=`$operatingMode}|ConvertTo-Json -Compress`n",[Text.UTF8Encoding]::new($true))
    foreach($engine in @('powershell.exe',(Get-Process -Id $PID).Path)){
        foreach($explicit in @($false,$true)){
            $probeArguments=@('-NoProfile','-ExecutionPolicy','Bypass','-File',$runner,'-WorkingPath',$workingDirectory,'-InstallerPath',$probe)
            if($explicit){$probeArguments+=@('-ExplicitRoot',$explicitDirectory)}
            $result=Invoke-ShadowNative $engine $probeArguments -WorkingDirectory $workingDirectory -Quiet
            $observed=$result.StdOut|ConvertFrom-Json
            $expected=if($explicit){$explicitDirectory}else{$workingDirectory}
            if($observed.root -ine $expected -or $observed.role -cne $role){throw "Wrong installation destination for $name under $engine (explicit=$explicit): $($result.StdOut)"};$checks++
        }
    }
    $checksum=(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    if(([IO.File]::ReadAllText($file+'.sha256')).Trim() -cne "$checksum  $name"){throw "Installer checksum mismatch: $name"};$checks++
    $match=[regex]::Match($scriptText,"(?ms)^\`$payloadBase64=@'\r?\n(.*?)\r?\n'@")
    $bytes=[Convert]::FromBase64String($match.Groups[1].Value)
    $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
    if($scriptText -notmatch ("(?m)^\`$payloadSha256='"+$hash+"'\r?$") -or ($payloadHash -and $payloadHash -cne $hash)){throw 'All installers must embed the same verified source payload.'};$payloadHash=$hash;$checks++
    $memory=[IO.MemoryStream]::new($bytes,$false);$zip=[IO.Compression.ZipArchive]::new($memory,[IO.Compression.ZipArchiveMode]::Read)
    try{
        foreach($entry in $zip.Entries){
            $input=$entry.Open();$copy=[IO.MemoryStream]::new()
            try{$input.CopyTo($copy);$packed=$copy.ToArray()}finally{$input.Dispose();$copy.Dispose()}
            $source=[IO.File]::ReadAllBytes((Join-Path (Join-Path $RepositoryRoot 'Quellpaket') $entry.FullName))
            if([Convert]::ToBase64String($source) -cne [Convert]::ToBase64String($packed)){throw "Payload differs from source: $($entry.FullName)"}
        }
        $checks++
    }finally{$zip.Dispose();$memory.Dispose()}
    $guard=[regex]::Match($scriptText,'(?ms)^# BEGIN OPERATING MODE GUARD\r?\n(.*?)\r?\n# END OPERATING MODE GUARD').Groups[1].Value.Replace("`r`n","`n")
    $source=[IO.File]::ReadAllText((Join-Path $RepositoryRoot 'Quellpaket/OperatingMode.ps1')).Replace("`r`n","`n")
    if($guard -cne $source){throw 'Bootstrap and runtime must use the same exclusion code.'};$checks++
    $manifestGuard=[regex]::Match($scriptText,'(?ms)^# BEGIN HYBRID MANIFEST PREFLIGHT\r?\n(.*?)\r?\n# END HYBRID MANIFEST PREFLIGHT').Groups[1].Value.Replace("`r`n","`n")
    $manifestSource=[IO.File]::ReadAllText((Join-Path $RepositoryRoot 'Quellpaket/HybridManifest.ps1')).Replace("`r`n","`n")
    if($manifestGuard -cne $manifestSource){throw 'Bootstrap and runtime must use the same manifest preflight.'};$checks++
}
}finally{
    $resolved=[IO.Path]::GetFullPath($testRoot)
    $tempBase=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if(-not $resolved.StartsWith($tempBase,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'loki-installer-location-*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
@{suite='Three standalone operating-mode installers';passed=$true;checks=$checks;limitations='Payload, role, checksum and actual working-directory defaults/overrides under Windows PowerShell 5.1 and PowerShell 7; does not install tools or exercise LM Link.'}|ConvertTo-Json
