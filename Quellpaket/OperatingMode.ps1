# Shared by Windows PowerShell 5.1 bootstrap and PowerShell 7 runtime.
# All installations on this machine coordinate before touching tools or models.
Set-StrictMode -Version Latest

function Assert-ShadowModePath {
    param([string]$Path)
    $cursor=[IO.Path]::GetFullPath($Path)
    while($cursor){
        if(Test-Path -LiteralPath $cursor){
            $item=Get-Item -LiteralPath $cursor -Force -ErrorAction Stop
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Operating-mode paths cannot contain links: $cursor"}
        }
        $parent=[IO.Directory]::GetParent($cursor)
        $cursor=if($parent){$parent.FullName}else{$null}
    }
}

function Get-ShadowOperatingMode {
    param([Parameter(Mandatory)][string]$InstallRoot)
    $file=Join-Path $InstallRoot 'installation-mode.json'
    Assert-ShadowModePath $file
    if(-not(Test-Path -LiteralPath $file -PathType Leaf)){return 'Local'}
    $identity=Get-Content -LiteralPath $file -Raw|ConvertFrom-Json -ErrorAction Stop
    if($identity.schema -ne 1 -or $identity.mode -cnotin @('Local','HybridRemote','HybridClient') -or $identity.installationId -cnotmatch '^[a-f0-9]{32}$'){
        throw 'Invalid installation mode identity. Existing files remain unchanged.'
    }
    return [string]$identity.mode
}

function Assert-ShadowOperatingMode {
    param([string]$InstallRoot,[ValidateSet('Local','HybridRemote','HybridClient')][string]$Mode)
    $identity=Join-Path $InstallRoot 'installation-mode.json'
    $legacy=Join-Path $InstallRoot 'shadow-local-ai-install.json'
    if(((Test-Path -LiteralPath $identity) -or (Test-Path -LiteralPath $legacy)) -and (Get-ShadowOperatingMode $InstallRoot) -cne $Mode){
        throw "This directory belongs to another operating mode. Use a separate installation directory for $Mode."
    }
}

function Initialize-ShadowOperatingMode {
    param([string]$InstallRoot,[ValidateSet('Local','HybridRemote','HybridClient')][string]$Mode)
    Assert-ShadowOperatingMode -InstallRoot $InstallRoot -Mode $Mode
    $file=Join-Path $InstallRoot 'installation-mode.json'
    Assert-ShadowModePath $file
    if(-not(Test-Path -LiteralPath $file)){
        [void][IO.Directory]::CreateDirectory($InstallRoot)
        $identity=@{schema=1;mode=$Mode;installationId=[guid]::NewGuid().ToString('N')}
        [IO.File]::WriteAllText($file,($identity|ConvertTo-Json),[Text.UTF8Encoding]::new($false))
    }
}

function ConvertFrom-ShadowModeCommandLine {
    param([string]$CommandLine)
    if(-not('LoKiEnte.ModeArguments' -as [type])){
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace LoKiEnte {
    public static class ModeArguments {
        [DllImport("shell32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
        private static extern IntPtr CommandLineToArgvW(string commandLine, out int count);
        [DllImport("kernel32.dll")] private static extern IntPtr LocalFree(IntPtr memory);
        public static string[] Parse(string commandLine) {
            int count; IntPtr memory=CommandLineToArgvW(commandLine, out count);
            if(memory==IntPtr.Zero) throw new Win32Exception();
            try {
                var result=new string[count];
                for(int i=0;i<count;i++) result[i]=Marshal.PtrToStringUni(Marshal.ReadIntPtr(memory,i*IntPtr.Size));
                return result;
            } finally { LocalFree(memory); }
        }
    }
}
'@
    }
    return [LoKiEnte.ModeArguments]::Parse($CommandLine)
}

function Get-ShadowModeProcesses {
    # Find surviving routers and editors even without a coordination record.
    # PowerShell provisioning and runtime operations hold their own registered leases.
    $filter="Name = 'node.exe' OR Name = 'Code.exe' OR Name = 'LoKiEnte.exe'"
    foreach($process in @(Get-CimInstance Win32_Process -Filter $filter -OperationTimeoutSec 10 -ErrorAction Stop)){
        if([string]::IsNullOrWhiteSpace($process.CommandLine)){
            $processId=[uint32]$process.ProcessId
            $process=Get-CimInstance Win32_Process -Filter "ProcessId = $processId AND ($filter)" -OperationTimeoutSec 10 -ErrorAction Stop
            if($null -eq $process){continue}
            if([string]::IsNullOrWhiteSpace($process.CommandLine)){
                throw "Cannot inspect process $($process.Name) (PID $processId, session $($process.SessionId)) for operating-mode conflicts: Windows did not return its command line on retry. Check this process on this PC and retry. No new mode started."
            }
        }
        $arguments=@(ConvertFrom-ShadowModeCommandLine $process.CommandLine)
        $roots=@()
        $component='Router'
        for($i=0;$i -lt $arguments.Count;$i++){
            $arg=$arguments[$i]
            if($arg -ceq '--user-data-dir' -and $i+1 -lt $arguments.Count -and [IO.Path]::GetFileName($arguments[$i+1].TrimEnd('\','/')) -ieq 'vscode-data'){
                $roots+=@(Split-Path -Parent $arguments[$i+1])
                $component='Editor'
            }elseif($arg -match '(?i)[\\/]app[\\/]ModelRouter\.mjs$'){
                $roots+=@(Split-Path -Parent (Split-Path -Parent $arg))
            }elseif($arg -match '(?i)[\\/]tooling[\\/]desktop-runner[\\/]LoKiEnte\.exe$' -and $arguments -ccontains '--editor'){
                $roots+=@(Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $arg)))
                $component='Editor'
            }
        }
        foreach($root in @($roots|Select-Object -Unique)){
            if([IO.Path]::IsPathRooted($root) -and (Test-Path -LiteralPath (Join-Path $root 'shadow-local-ai-install.json') -PathType Leaf)){
                try{$handle=[Diagnostics.Process]::GetProcessById([int]$process.ProcessId)}catch [ArgumentException]{continue}
                try{
                    if($handle.HasExited){continue}
                    $created=$handle.StartTime.ToUniversalTime()
                    if([math]::Abs(($created-$process.CreationDate.ToUniversalTime()).TotalMilliseconds) -gt 1){throw 'Process identity changed during operating-mode inspection.'}
                    # CIM timestamps have microsecond precision; persist the
                    # same native StartTime representation used for liveness.
                    [pscustomobject]@{installRoot=[IO.Path]::GetFullPath($root).TrimEnd('\','/');mode=(Get-ShadowOperatingMode $root);pid=[int]$process.ProcessId;createdUtcTicks=$created.Ticks.ToString();token='runtime';kind='Runtime';component=$component}
                }finally{$handle.Dispose()}
            }
        }
    }
}

function Test-ShadowModeProcess {
    param($Participant)
    if($Participant.pid -le 0 -or [string]$Participant.createdUtcTicks -notmatch '^\d+$'){throw 'Invalid operating-mode process identity.'}
    try{$process=[Diagnostics.Process]::GetProcessById([int]$Participant.pid)}catch [ArgumentException]{return $false}
    try{return (-not $process.HasExited -and $process.StartTime.ToUniversalTime().Ticks.ToString() -ceq [string]$Participant.createdUtcTicks)}
    finally{$process.Dispose()}
}

function Invoke-ShadowModeTransaction {
    param([Parameter(Mandatory)][scriptblock]$Action,[string]$CoordinationRoot)
    if(-not $CoordinationRoot){$CoordinationRoot=Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'LoKiEnte/coordination'}
    $CoordinationRoot=[IO.Path]::GetFullPath($CoordinationRoot)
    Assert-ShadowModePath $CoordinationRoot
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$digest=([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($CoordinationRoot.ToUpperInvariant())))).Replace('-','')}finally{$sha.Dispose()}
    $mutex=[Threading.Mutex]::new($false,('Global\LoKiEnte.OperatingMode.'+$digest))
    $acquired=$false
    try{
        try{$acquired=$mutex.WaitOne(10000)}catch [Threading.AbandonedMutexException]{$acquired=$true}
        if(-not $acquired){throw 'Operating-mode coordination is busy. Retry after the current start or stop finishes.'}
        [void][IO.Directory]::CreateDirectory($CoordinationRoot)
        $file=Join-Path $CoordinationRoot 'sessions.json';Assert-ShadowModePath $file
        $state=if(Test-Path -LiteralPath $file){Get-Content -LiteralPath $file -Raw|ConvertFrom-Json -ErrorAction Stop}else{[pscustomobject]@{schema=1;sessions=@()}}
        if($state.schema -ne 1 -or $state.sessions -isnot [array]){throw 'Invalid machine operating-mode state. No mode started; inspect the coordination file.'}
        $live=@()
        foreach($session in $state.sessions){
            if($session.mode -cnotin @('Local','HybridRemote','HybridClient') -or -not [IO.Path]::IsPathRooted($session.installRoot) -or $session.persistent -isnot [bool] -or $session.participants -isnot [array]){throw 'Invalid machine session identity.'}
            $session.participants=@($session.participants|Where-Object {Test-ShadowModeProcess $_})
            if($session.persistent -or $session.participants.Count){$live+=@($session)}
        }
        $state.sessions=@($live)
        $result=& $Action $state
        $temporary=Join-Path $CoordinationRoot ([guid]::NewGuid().ToString('N')+'.tmp')
        try{
            [IO.File]::WriteAllText($temporary,($state|ConvertTo-Json -Depth 10),[Text.UTF8Encoding]::new($false))
            if(Test-Path -LiteralPath $file){[IO.File]::Replace($temporary,$file,[NullString]::Value)}else{[IO.File]::Move($temporary,$file)}
        }finally{if(Test-Path -LiteralPath $temporary){Remove-Item -LiteralPath $temporary -Force}}
        return $result
    }finally{if($acquired){$mutex.ReleaseMutex()};$mutex.Dispose()}
}

function Enter-ShadowOperatingMode {
    param([Parameter(Mandatory)][string]$InstallRoot,[ValidateSet('Local','HybridRemote','HybridClient')][string]$Mode=(Get-ShadowOperatingMode $InstallRoot),[string]$CoordinationRoot,[switch]$Stopping,[switch]$Provisioning)
    $InstallRoot=[IO.Path]::GetFullPath($InstallRoot).TrimEnd('\','/')
    Assert-ShadowOperatingMode -InstallRoot $InstallRoot -Mode $Mode
    $token=[guid]::NewGuid().ToString('N')
    $participant=[pscustomobject]@{pid=$PID;createdUtcTicks=(Get-Process -Id $PID).StartTime.ToUniversalTime().Ticks.ToString();token=$token;kind=$(if($Stopping){'Stopping'}else{'Operation'})}
    Invoke-ShadowModeTransaction -CoordinationRoot $CoordinationRoot -Action {
        param($state)
        $processes=@(Get-ShadowModeProcesses)
        if($Provisioning -and @($processes|Where-Object {$_.installRoot -ieq $InstallRoot -and $_.component -ceq 'Editor'}).Count){throw 'Close this installation''s managed editor windows before provisioning. No package or tool changes were started.'}
        foreach($existing in @($state.sessions)+$processes){
            if($existing.installRoot -ine $InstallRoot -or $existing.mode -cne $Mode){
                $conflict=[InvalidOperationException]::new("Another LoKiEnte operating mode is active: $($existing.mode) at $($existing.installRoot). Close its windows and run its app/Stop-LoKiEnte.ps1 before switching.")
                $conflict.Data['ShadowOperatingModeConflict']=$true
                throw $conflict
            }
        }
        $session=@($state.sessions|Where-Object {$_.installRoot -ieq $InstallRoot})
        if(-not $session.Count){
            $session=@([pscustomobject]@{installRoot=$InstallRoot;mode=$Mode;persistent=$false;participants=@()})
            $state.sessions+=@($session[0])
        }
        if($session.Count -ne 1){throw 'Ambiguous operating-mode session.'}
        if(@($session[0].participants|Where-Object {$_.kind -ceq 'Stopping' -or ($Stopping -and $_.kind -ceq 'Operation' -and $_.pid -ne $PID)}).Count){
            throw 'This installation is starting, provisioning, switching a model or stopping. Retry after that operation finishes.'
        }
        $session[0].participants+=@($participant)
        return [pscustomobject]@{installRoot=$InstallRoot;mode=$Mode;token=$token;coordinationRoot=$CoordinationRoot}
    }
}

function Set-ShadowOperatingModeLinkActive {
    param([Parameter(Mandatory)]$Lease)
    $null=Invoke-ShadowModeTransaction -CoordinationRoot $Lease.coordinationRoot -Action {
        param($state)
        $sessions=@($state.sessions|Where-Object {$_.installRoot -ieq $Lease.installRoot -and $_.mode -ceq $Lease.mode -and @($_.participants|Where-Object {$_.token -ceq $Lease.token}).Count})
        if($sessions.Count -ne 1){throw 'No owned operating-mode reservation exists for enabling LM Link.'}
        $sessions[0].persistent=$true
    }
}

function Exit-ShadowOperatingMode {
    param([AllowNull()]$Lease,[switch]$KeepLinkActive,[switch]$ClearLinkActive)
    if(-not $Lease){return}
    $null=Invoke-ShadowModeTransaction -CoordinationRoot $Lease.coordinationRoot -Action {
        param($state)
        $session=@($state.sessions|Where-Object {$_.installRoot -ieq $Lease.installRoot -and $_.mode -ceq $Lease.mode})
        if($session.Count -ne 1){throw 'The operating-mode reservation disappeared; inspect machine coordination.'}
        $session[0].participants=@($session[0].participants|Where-Object {$_.token -cne $Lease.token -and $_.token -cne 'runtime'})
        foreach($process in @(Get-ShadowModeProcesses|Where-Object {$_.installRoot -ieq $Lease.installRoot -and $_.pid -ne $PID})){
            $session[0].participants+=@($process)
        }
        if($KeepLinkActive){$session[0].persistent=$true}
        if($ClearLinkActive){$session[0].persistent=$false}
    }
}
