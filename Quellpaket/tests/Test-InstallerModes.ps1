#requires -Version 7.4
param([string]$RepositoryRoot=(Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
$checks=0;$payloadHash=$null
foreach($role in @('Local','HybridRemote','HybridClient')){
    $name=if($role -ceq 'Local'){'Provision-LoKiEnte.ps1'}else{"Provision-LoKiEnte-$role.ps1"}
    $file=Join-Path $RepositoryRoot $name
    $scriptText=[IO.File]::ReadAllText($file)
    $tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile($file,[ref]$tokens,[ref]$errors)
    if($errors.Count){throw "Invalid installer syntax: $name"};$checks++
    if($scriptText -notmatch ("(?m)^\`$operatingMode='"+[regex]::Escape($role)+"'\r?$") -or $ast.ParamBlock.Parameters.Name.VariablePath.UserPath -contains 'OperatingMode'){throw 'Standalone installers must fix their operating role rather than expose a role switch.'};$checks++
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
}
@{suite='Three standalone operating-mode installers';passed=$true;checks=$checks;limitations='Payload, role, parser and checksum verification; does not install tools or exercise LM Link.'}|ConvertTo-Json
