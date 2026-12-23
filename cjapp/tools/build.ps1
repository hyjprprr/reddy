# Reddy Cangjie UI build wrapper
# Why this exists: hvigor only enables the Cangjie plugin when the env vars are set
# BEFORE project evaluation, and the schema rejects `cangjieOptions` otherwise.
#
# 单架构打包：`entry/build-profile.json5` 里的 `cangjieOptions.abiFilters` 决定 HAP 内
# 打进哪几个 ABI 的 .so。发布包只能有一个架构（8.2 要校验包内不含另一架构），所以这里
# 按 -Abi 临时改写该字段，构建结束再原样还原，避免把开发期的双架构配置带进版本库。
param(
  [ValidateSet('arm64', 'x86_64', 'all')]
  [string]$Abi = 'arm64',
  [switch]$Install,
  [string]$Device = "192.168.31.50:37655"
)

$ErrorActionPreference = 'Stop'

$cjRoot = Join-Path $env:USERPROFILE '.cangjie-sdk\26.0\cangjie'
if (-not (Test-Path $cjRoot)) {
  throw "Cangjie SDK not found: $cjRoot"
}

$env:DEVECO_CANGJIE_PATH = $cjRoot
$env:DEVECO_CANGJIE_PLUGIN_ENABLED = 'true'
$env:CANGJIE_HOME = Join-Path $cjRoot 'build-tools'
$env:DEVECO_HOME = 'D:\Program Files\Huawei\DevEco Studio'

$project = Split-Path -Parent $PSScriptRoot

# ---------------------------------------------------------------------------
# 签名前置校验：签名材料只从 local.properties 注入（不入库）。缺失时直接报错并给指引，
# 不产出「构建成功但装不上」的无签名包。
# ---------------------------------------------------------------------------
$localProps = Join-Path $project 'local.properties'
if (-not (Test-Path $localProps)) {
  throw "local.properties not found: $localProps`n在 DevEco Studio 里 File > Project Structure > Signing Configs 勾选自动签名后重新打开工程，会生成该文件。"
}

$propsText = [IO.File]::ReadAllText($localProps)
$requiredSigningKeys = @(
  'signing.certpath',
  'signing.profile',
  'signing.storeFile',
  'signing.keyAlias',
  'signing.storePassword',
  'signing.keyPassword'
)
$missing = @()
foreach ($key in $requiredSigningKeys) {
  if ($propsText -notmatch "(?m)^\s*$([regex]::Escape($key))\s*=\s*\S+") {
    $missing += $key
  }
}
if ($missing.Count -gt 0) {
  throw ("local.properties 缺少签名材料：{0}`n在 DevEco Studio 里 File > Project Structure > Signing Configs 勾选自动签名（或手工填入证书/csr 后重新签名），再重试。" -f ($missing -join ', '))
}

$abiFilters = switch ($Abi) {
  'arm64' { @('arm64-v8a') }
  'x86_64' { @('x86_64') }
  default { @('arm64-v8a', 'x86_64') }
}
$abiDir = switch ($Abi) {
  'arm64' { 'arm64-v8a' }
  'x86_64' { 'x86_64' }
  default { 'all' }
}

# ---------------------------------------------------------------------------
# 同步 OpenSSL 运行库：cjapp 的 TLS 走 stdx + OpenSSL，HAP 必须自带
# libssl/libcrypto（真机与模拟器系统库不提供）。库文件在仓根 `entry/libs/<abi>`，
# 这里按架构拷到 `cjapp/entry/libs/<abi>`；该目录不入库，构建前自动生成。
# ---------------------------------------------------------------------------
$repoRoot = Split-Path -Parent $project
$opensslLibs = @('libcrypto.so', 'libcrypto_openssl.z.so', 'libssl_openssl.z.so')
foreach ($dir in $abiFilters) {
  $srcDir = Join-Path $repoRoot (Join-Path 'entry/libs' $dir)
  if (-not (Test-Path $srcDir)) {
    continue
  }
  $dstDir = Join-Path $project (Join-Path 'entry/libs' $dir)
  New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
  foreach ($lib in $opensslLibs) {
    $from = Join-Path $srcDir $lib
    if (Test-Path $from) {
      Copy-Item -Path $from -Destination (Join-Path $dstDir $lib) -Force
    }
  }
}

$profilePath = Join-Path $project 'entry\build-profile.json5'
$profileText = [IO.File]::ReadAllText($profilePath)
$abiJson = ($abiFilters | ForEach-Object { '        "{0}"' -f $_ }) -join ",`n"
$abiRx = [regex]'(?s)("abiFilters"\s*:\s*\[)(.*?)(\])'
$patched = $abiRx.Replace($profileText, { param($m) $m.Groups[1].Value + "`n" + $abiJson + "`n      " + $m.Groups[3].Value }, 1)
if (-not $abiRx.IsMatch($profileText)) {
  throw "entry/build-profile.json5 里找不到 cangjieOptions.abiFilters，无法按 -Abi 切换架构。"
}

Push-Location $project
try {
  [IO.File]::WriteAllText($profilePath, $patched, (New-Object System.Text.UTF8Encoding($false)))
  devecocli build
  if ($LASTEXITCODE -ne 0) {
    throw "devecocli build failed: $LASTEXITCODE"
  }
} finally {
  [IO.File]::WriteAllText($profilePath, $profileText, (New-Object System.Text.UTF8Encoding($false)))
  Pop-Location
}

# ---------------------------------------------------------------------------
# 产物归档：cjapp/build/out/<abi>/，并打印 SHA-256（用于发布记录与对比基线）。
# ---------------------------------------------------------------------------
$outputs = Join-Path $project 'entry\build\default\outputs\default'
$signed = Join-Path $outputs 'entry-default-signed.hap'
if (-not (Test-Path $signed)) {
  throw "未找到签名产物：$signed"
}

$outDir = Join-Path $project (Join-Path 'build\out' $abiDir)
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
$target = Join-Path $outDir 'entry-default-signed.hap'
Copy-Item -Path $signed -Destination $target -Force
$hash = (Get-FileHash -Path $target -Algorithm SHA256).Hash

Write-Host ""
Write-Host "Build artifacts ($Abi):"
Write-Host "  HAP    : $target"
Write-Host "  SHA256 : $hash"
Write-Host "  ABI    : $($abiFilters -join ', ')"
Write-Host ""

if ($Install) {
  Push-Location $project
  try {
    devecocli run --skip-build --device $Device
  } finally {
    Pop-Location
  }
}
