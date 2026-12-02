#requires -Version 7.4
[CmdletBinding()]
param([string]$SourceRoot=(Split-Path -Parent $PSScriptRoot))
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
. (Join-Path $SourceRoot 'ModelSelection.ps1')

# Read the published LFS pointer and four bytes from the actual download URL.
# Cap every response in case the server ignores the requested range.
$client=[Net.Http.HttpClient]::new()
$client.Timeout=[TimeSpan]::FromSeconds(30)
$client.MaxResponseContentBufferSize=4096
try {
    $models=@(Get-ShadowModelCatalog | Where-Object {$_.Id -in 'inkling-2-mini','nanbeige43-33b'})
    if($models.Count -ne 2){throw 'Both catalog models are required.'}
    foreach($model in $models){
        foreach($file in $model.Files){
            $url=Get-ShadowModelDownloadUrl -Model $model -File $file
            Write-Host "Checking $url"
            $pointer=$client.GetStringAsync($url.Replace('/resolve/','/raw/')).GetAwaiter().GetResult()
            $lines=$pointer.TrimEnd() -split '\r?\n'
            if($lines -cnotcontains "oid sha256:$($file.Sha256)" -or $lines -cnotcontains "size $($file.Size)"){
                throw "Published file size or SHA-256 differs for $($file.Name)"
            }
            $request=[Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get,$url)
            try{
                $request.Headers.Range=[Net.Http.Headers.RangeHeaderValue]::new(0,3)
                $response=$client.SendAsync($request).GetAwaiter().GetResult()
                try{
                    $range=$response.Content.Headers.ContentRange
                    if([int]$response.StatusCode -ne 206 -or $null -eq $range -or $range.Unit -ine 'bytes' -or
                       $range.From -ne 0 -or $range.To -ne 3 -or $range.Length -ne $file.Size){
                        throw "Expected a four-byte range from a $($file.Size)-byte file. Received HTTP $([int]$response.StatusCode) and range '$range'."
                    }
                    $header=$response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                    if([Text.Encoding]::ASCII.GetString($header) -cne 'GGUF'){throw "Invalid GGUF header for $($file.Name)"}
                    [pscustomobject]@{File=$file.Name;Revision=$model.Revision;Bytes=$range.Length;Sha256=$file.Sha256;HttpStatus=206;Header='GGUF'}
                }finally{$response.Dispose()}
            }finally{$request.Dispose()}
        }
    }
}finally{$client.Dispose()}
