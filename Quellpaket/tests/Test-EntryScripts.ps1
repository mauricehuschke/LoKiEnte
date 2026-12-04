#requires -Version 7.4
param([Parameter(Mandatory)][string]$PackageRoot)
$ErrorActionPreference='Stop'
. (Join-Path $PackageRoot 'Quellpaket/Common.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ("loki-entry user's & [x]-"+[guid]::NewGuid().ToString('N'))
try{
    [void][IO.Directory]::CreateDirectory($root)
    foreach($name in @('Provision-Run.ps1','Project-Run.ps1')){Copy-Item -LiteralPath (Join-Path $PackageRoot $name) -Destination $root}
    [IO.File]::WriteAllText((Join-Path $root 'Provision-LoKiEnte.ps1'),@'
param($InstallRoot,[switch]$AuditOnly,$UpdatePolicy)
@{root=$InstallRoot;audit=[bool]$AuditOnly;policy=$UpdatePolicy;explicitPolicy=$PSBoundParameters.ContainsKey("UpdatePolicy")}|ConvertTo-Json -Compress
'@)
    $pwsh=(Get-Process -Id $PID).Path
    $runner=Join-Path $root 'Run-FromDirectory.ps1'
    [IO.File]::WriteAllText($runner,@'
param($WorkingPath,$HelperPath)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $WorkingPath
& $HelperPath
exit $LASTEXITCODE
'@)
    $result=Invoke-ShadowNative $pwsh @('-NoProfile','-File',$runner,'-WorkingPath',([IO.Path]::GetTempPath()),'-HelperPath',(Join-Path $root 'Provision-Run.ps1')) -WorkingDirectory ([IO.Path]::GetTempPath()) -Quiet
    $default=$result.StdOut|ConvertFrom-Json
    if([IO.Path]::GetFullPath($default.root).TrimEnd('\','/') -ine [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/') -or $default.explicitPolicy){throw "Provisioning must default to the working directory, independently of the helper location. Observed: $($result.StdOut); expected: $([IO.Path]::GetTempPath())"}
    $install=Join-Path $root "custom install"
    $result=Invoke-ShadowNative $pwsh @('-NoProfile','-File',(Join-Path $root 'Provision-Run.ps1'),'-InstallRoot',$install,'-AuditOnly','-UpdatePolicy','latest') -WorkingDirectory ([IO.Path]::GetTempPath()) -Quiet
    $data=$result.StdOut|ConvertFrom-Json
    if($data.root -cne $install -or -not $data.audit -or $data.policy -cne 'latest'){throw 'Update arguments not preserved'}
    [void][IO.Directory]::CreateDirectory((Join-Path $install 'app'))
    [IO.File]::WriteAllText((Join-Path $install 'app/Start-LocalAI.ps1'),@'
param($InstallRoot,$ProjectPath,[switch]$PauseOnError)
@{root=$InstallRoot;project=$ProjectPath;pause=[bool]$PauseOnError}|ConvertTo-Json -Compress
exit 7
'@)
    foreach($project in @('',"C:\example project's & [x]")){
        $argsList=@('-NoProfile','-File',(Join-Path $root 'Project-Run.ps1'),'-InstallRoot',$install)
        if($project){$argsList+=@('-ProjectPath',$project)}
        $result=Invoke-ShadowNative $pwsh $argsList -WorkingDirectory ([IO.Path]::GetTempPath()) -Quiet -AllowFailure
        $data=$result.StdOut|ConvertFrom-Json
        if($result.ExitCode -ne 7 -or $data.root -cne $install -or [string]$data.project -cne $project -or -not $data.pause){throw 'Launcher arguments/exit code lost'}
    }
    @{suite='Entry scripts and literal update target';checks=4;passed=$true}|ConvertTo-Json
}finally{
    $resolved=[IO.Path]::GetFullPath($root)
    if(-not $resolved.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolved) -notlike 'loki-entry*'){throw 'Unsafe cleanup'}
    if(Test-Path -LiteralPath $resolved){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
