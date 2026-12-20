param([Parameter(Mandatory=$true)][string]$RequestFile, [string]$ResponseFile)
$ErrorActionPreference = 'Stop'
$executable = Join-Path $PSScriptRoot 'JANUS.exe'
if (-not (Test-Path -LiteralPath $executable)) { throw '请将 janus.ps1 与 JANUS.exe 放在同一目录。' }
$requestPath = (Resolve-Path -LiteralPath $RequestFile).Path
$temporary = -not $ResponseFile
if ($temporary) { $ResponseFile = Join-Path ([IO.Path]::GetTempPath()) ('janus-api-' + [Guid]::NewGuid().ToString('N') + '.json') }
$responsePath = [IO.Path]::GetFullPath($ResponseFile)
try {
    $process = Start-Process -FilePath $executable -ArgumentList @('--api', ('"' + $requestPath + '"'), '--response', ('"' + $responsePath + '"')) -WindowStyle Hidden -Wait -PassThru
    if (-not (Test-Path -LiteralPath $responsePath)) { throw "未生成接口结果，退出码：$($process.ExitCode)" }
    Get-Content -LiteralPath $responsePath -Raw -Encoding utf8
    $code = $process.ExitCode
} finally { if ($temporary -and (Test-Path -LiteralPath $responsePath)) { Remove-Item -LiteralPath $responsePath } }
exit $code
