# 按 ABI 构建 HAP 并归档。
# 用法：
#   powershell -File tools/build-abi.ps1                # 默认 arm64-v8a（真机/发布）
#   powershell -File tools/build-abi.ps1 -Abi x86_64    # 模拟器/开发
# 构建时临时收窄 entry/build-profile.json5 的 cangjieOptions.abiFilters，
# 结束后恢复原配置，保证仓库默认只保留 arm64。
param(
    [ValidateSet('arm64-v8a', 'x86_64')]
    [string]$Abi = 'arm64-v8a'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$profilePath = Join-Path $root 'entry/build-profile.json5'
$distDir = Join-Path $root 'dist'

$appJson = Get-Content (Join-Path $root 'AppScope/app.json5') -Raw
$versionMatch = [regex]::Match($appJson, '"versionName"\s*:\s*"([^"]+)"')
if (-not $versionMatch.Success) {
    throw '无法从 AppScope/app.json5 读取 versionName'
}
$version = $versionMatch.Groups[1].Value

if ($Abi -eq 'arm64-v8a') {
    Write-Host '未指定 -Abi 时默认构建 arm64-v8a（发布只用该产物）。' -ForegroundColor Cyan
} else {
    Write-Host 'x86_64 仅用于模拟器开发，不用于发布。' -ForegroundColor Yellow
}

$original = [IO.File]::ReadAllText($profilePath)
$otherAbi = if ($Abi -eq 'arm64-v8a') { 'x86_64' } else { 'arm64-v8a' }
$parkedLib = Join-Path $root ".parked-libs/$otherAbi"
$patched = [regex]::Replace($original, '"abiFilters"\s*:\s*\[[^\]]*\]',
    '"abiFilters": [' + [Environment]::NewLine + '        "' + $Abi + '"' + [Environment]::NewLine + '      ]')
if ($patched -eq $original) {
    throw 'entry/build-profile.json5 中未找到 cangjieOptions.abiFilters'
}

try {
    [IO.File]::WriteAllText($profilePath, $patched)
    $otherLibDir = Join-Path $root "entry/libs/$otherAbi"
    if (Test-Path $otherLibDir) {
        New-Item -ItemType Directory -Force -Path (Join-Path $root ".parked-libs") | Out-Null
        Move-Item -LiteralPath $otherLibDir -Destination $parkedLib
    }
    Write-Host "构建 $Abi ……"
    & devecocli build
    if ($LASTEXITCODE -ne 0) {
        throw "HAP 构建失败（exit $LASTEXITCODE）"
    }
} finally {
    [IO.File]::WriteAllText($profilePath, $original)
    if (Test-Path $parkedLib) {
        Move-Item -LiteralPath $parkedLib -Destination (Join-Path $root "entry/libs/$otherAbi")
    }
}

$outputs = Join-Path $root 'entry/build/default/outputs/default'
$signed = Join-Path $outputs 'entry-default-signed.hap'
$unsigned = Join-Path $outputs 'entry-default-unsigned.hap'
$source = if (Test-Path $signed) { $signed } else { $unsigned }
if (-not (Test-Path $source)) {
    throw "未找到 HAP 产物：$outputs"
}

New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$archive = Join-Path $distDir ("reddy-$version-$Abi.hap")
Copy-Item -LiteralPath $source -Destination $archive -Force
Write-Host "已归档：$archive"

# 校验产物只含目标架构的仓颉/原生库，避免把两份架构混进发布包。
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($archive)
try {
    $other = $otherAbi
    $leaks = @()
    foreach ($entry in $zip.Entries) {
        if ($entry.FullName -match '/(x86_64|arm64-v8a)/' -and $entry.FullName -match "/$other/") {
            $leaks += $entry.FullName
        }
    }
    if ($leaks.Count -gt 0) {
        throw "产物包含非目标架构文件：$($leaks -join ', ')"
    }
    Write-Host "架构校验通过：不含 $other 库。"
} finally {
    $zip.Dispose()
}
