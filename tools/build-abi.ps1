# 按 ABI 构建 HAP 并归档。
# 用法：
#   powershell -File tools/build-abi.ps1                # 默认 arm64-v8a（真机/发布）
#   powershell -File tools/build-abi.ps1 -Abi x86_64    # 模拟器/开发（设备已有系统 cjsdk）
#   powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime
#                                                       # 缺系统 cjsdk 的模拟器（如 MateBook Pro 2in1）
# 构建时临时收窄 entry/build-profile.json5 的 cangjieOptions.abiFilters，
# 结束后恢复原配置，保证仓库默认只保留 arm64。
# -EmulatorRuntime 会从本机 phone 模拟器 system.img 抽取 cjsdk 兼容库，缓存到
# .cache/emulator-cjsdk/x86_64，构建时暂放到 entry/libs/x86_64/runtime，
# 结束后删除；只产出 dist/reddy-<version>-x86_64-emulator.hap，不用于发布。
param(
    [ValidateSet('arm64-v8a', 'x86_64')]
    [string]$Abi = 'arm64-v8a',
    [switch]$EmulatorRuntime,
    [string]$PhoneSystemImage = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$profilePath = Join-Path $root 'entry/build-profile.json5'
$distDir = Join-Path $root 'dist'

if ($EmulatorRuntime -and $Abi -ne 'x86_64') {
    throw '-EmulatorRuntime 仅支持 -Abi x86_64（供缺少系统 cjsdk 的模拟器使用）'
}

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
if ($EmulatorRuntime) {
    Write-Host '将把 phone 镜像的仓颉兼容库打入 x86_64 包（仅模拟器调试，不发布）。' -ForegroundColor Yellow
}

function Resolve-PhoneSystemImage {
    if ($PhoneSystemImage) {
        if (-not (Test-Path -LiteralPath $PhoneSystemImage)) {
            throw "指定的 phone 镜像不存在：$PhoneSystemImage"
        }
        return (Resolve-Path -LiteralPath $PhoneSystemImage).Path
    }
    if ($env:REDDY_PHONE_SYSTEM_IMAGE -and (Test-Path -LiteralPath $env:REDDY_PHONE_SYSTEM_IMAGE)) {
        return (Resolve-Path -LiteralPath $env:REDDY_PHONE_SYSTEM_IMAGE).Path
    }
    $candidates = @()
    $emuConfig = Join-Path $env:LOCALAPPDATA 'Huawei\Emulator26.0\.emu_config'
    if (Test-Path -LiteralPath $emuConfig) {
        $cfg = Get-Content -LiteralPath $emuConfig -Raw
        $m = [regex]::Match($cfg, '(?m)^imagePath:(.+)$')
        if ($m.Success) {
            $imageRoot = $m.Groups[1].Value.Trim()
            $candidates += (Join-Path $imageRoot 'system-image/HarmonyOS-7.0.0/phone_all_x86/system.img')
            $candidates += (Join-Path $imageRoot 'system-image\HarmonyOS-7.0.0\phone_all_x86\system.img')
        }
    }
    $candidates += 'D:\sdk\system-image\HarmonyOS-7.0.0\phone_all_x86\system.img'
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) {
            return (Resolve-Path -LiteralPath $c).Path
        }
    }
    throw '未找到 phone 模拟器 system.img；请用 -PhoneSystemImage 指定，或设置环境变量 REDDY_PHONE_SYSTEM_IMAGE。'
}

$cacheDir = Join-Path $root '.cache/emulator-cjsdk/x86_64'
$stageRuntime = Join-Path $root 'entry/libs/x86_64/runtime'
$runtimeMarkers = @(
    'libcangjie-runtime.so',
    'libohos.data.preferences.so',
    'libkit.ArkUI.so',
    'libutf16string.z.so'
)

function Test-RuntimeCache {
    foreach ($f in $runtimeMarkers) {
        if (-not (Test-Path -LiteralPath (Join-Path $cacheDir $f))) {
            return $false
        }
    }
    return $true
}

if ($EmulatorRuntime) {
    if (-not (Test-RuntimeCache)) {
        $image = Resolve-PhoneSystemImage
        Write-Host "抽取仓颉兼容库：$image"
        & node (Join-Path $PSScriptRoot 'stage-emulator-cjsdk.mjs') --image $image --out $cacheDir
        if ($LASTEXITCODE -ne 0) {
            throw "抽取模拟器仓颉兼容库失败（exit $LASTEXITCODE）"
        }
    } else {
        Write-Host "复用缓存中的仓颉兼容库：$cacheDir"
    }
}

$original = [IO.File]::ReadAllText($profilePath)
$otherAbi = if ($Abi -eq 'arm64-v8a') { 'x86_64' } else { 'arm64-v8a' }
$parkedLib = Join-Path $root ".parked-libs/$otherAbi"
$patched = [regex]::Replace($original, '"abiFilters"\s*:\s*\[[^\]]*\]',
    '"abiFilters": [' + [Environment]::NewLine + '        "' + $Abi + '"' + [Environment]::NewLine + '      ]')
if ($patched -eq $original) {
    throw 'entry/build-profile.json5 中未找到 cangjieOptions.abiFilters'
}

$runtimeStaged = $false
try {
    [IO.File]::WriteAllText($profilePath, $patched)
    $otherLibDir = Join-Path $root "entry/libs/$otherAbi"
    if (Test-Path -LiteralPath $otherLibDir) {
        if (Test-Path -LiteralPath $parkedLib) {
            Remove-Item -LiteralPath $parkedLib -Recurse -Force
        }
        New-Item -ItemType Directory -Force -Path (Join-Path $root '.parked-libs') | Out-Null
        Move-Item -LiteralPath $otherLibDir -Destination $parkedLib
    }
    # hvigor 增量构建会把上一次双 ABI 产物留在 intermediates，打包阶段又把它们收进来；
    # 构建前清掉非目标 ABI 的中间库，保证 signed / unsigned 两个产物都只含目标架构。
    $intermediateRoots = @(
        'entry/build/default/intermediates/cj/extend_libs/default',
        'entry/build/default/intermediates/libs/default',
        'entry/build/default/intermediates/stripped_native_libs/default'
    )
    foreach ($rel in $intermediateRoots) {
        $stale = Join-Path $root (Join-Path $rel $otherAbi)
        if (Test-Path -LiteralPath $stale) {
            Remove-Item -LiteralPath $stale -Recurse -Force
        }
    }
    if ($EmulatorRuntime) {
        if (Test-Path -LiteralPath $stageRuntime) {
            Remove-Item -LiteralPath $stageRuntime -Recurse -Force
        }
        Copy-Item -LiteralPath $cacheDir -Destination $stageRuntime -Recurse -Force
        $runtimeStaged = $true
    }
    Write-Host "构建 $Abi ……"
    & devecocli build
    if ($LASTEXITCODE -ne 0) {
        throw "HAP 构建失败（exit $LASTEXITCODE）"
    }
} finally {
    [IO.File]::WriteAllText($profilePath, $original)
    if ($runtimeStaged -and (Test-Path -LiteralPath $stageRuntime)) {
        Remove-Item -LiteralPath $stageRuntime -Recurse -Force
    }
    if (Test-Path -LiteralPath $parkedLib) {
        $otherLibDir = Join-Path $root "entry/libs/$otherAbi"
        if (Test-Path -LiteralPath $otherLibDir) {
            Remove-Item -LiteralPath $otherLibDir -Recurse -Force
        }
        Move-Item -LiteralPath $parkedLib -Destination $otherLibDir
    }
}

$outputs = Join-Path $root 'entry/build/default/outputs/default'
$signed = Join-Path $outputs 'entry-default-signed.hap'
$unsigned = Join-Path $outputs 'entry-default-unsigned.hap'
$source = if (Test-Path -LiteralPath $signed) { $signed } else { $unsigned }
if (-not (Test-Path -LiteralPath $source)) {
    throw "未找到 HAP 产物：$outputs"
}

New-Item -ItemType Directory -Force -Path $distDir | Out-Null
$archiveName = if ($EmulatorRuntime) { "reddy-$version-$Abi-emulator.hap" } else { "reddy-$version-$Abi.hap" }
$archive = Join-Path $distDir $archiveName
Copy-Item -LiteralPath $source -Destination $archive -Force
Write-Host "已归档：$archive"

# 未签名包同样归档，供 GitHub Release 直接使用（避免误拿原始双 ABI 产物发布）。
$unsignedArchive = $null
if (-not $EmulatorRuntime -and (Test-Path -LiteralPath $unsigned)) {
    $unsignedArchive = Join-Path $distDir "reddy-$version-$Abi-unsigned.hap"
    Copy-Item -LiteralPath $unsigned -Destination $unsignedArchive -Force
    Write-Host "已归档未签名包：$unsignedArchive"
}

# 校验产物只含目标架构的仓颉/原生库，避免把两份架构混进发布包。
Add-Type -AssemblyName System.IO.Compression.FileSystem
foreach ($candidate in @($archive, $unsignedArchive)) {
    if (-not $candidate -or -not (Test-Path -LiteralPath $candidate)) { continue }
    $zip = [IO.Compression.ZipFile]::OpenRead($candidate)
    try {
        $leaks = @()
        foreach ($entry in $zip.Entries) {
            if ($entry.FullName -match '/(x86_64|arm64-v8a)/' -and $entry.FullName -match "/$otherAbi/") {
                $leaks += $entry.FullName
            }
        }
        if ($leaks.Count -gt 0) {
            throw "产物 $(Split-Path -Leaf $candidate) 包含非目标架构文件：$($leaks -join ', ')"
        }
        Write-Host "$(Split-Path -Leaf $candidate) 架构校验通过：不含 $otherAbi 库。"
    } finally {
        $zip.Dispose()
    }
}
$zip = [IO.Compression.ZipFile]::OpenRead($archive)
try {
    if ($EmulatorRuntime) {
        $required = @(
            'libs/x86_64/runtime/libcangjie-runtime.so',
            'libs/x86_64/runtime/libohos.data.preferences.so',
            'libs/x86_64/runtime/libutf16string.z.so'
        )
        foreach ($req in $required) {
            $found = $false
            foreach ($entry in $zip.Entries) {
                if ($entry.FullName -eq $req) {
                    $found = $true
                    break
                }
            }
            if (-not $found) {
                throw "模拟器兼容包缺少：$req"
            }
        }
        Write-Host '模拟器运行时校验通过：已含 cjsdk 兼容库。'
    }
} finally {
    $zip.Dispose()
}
