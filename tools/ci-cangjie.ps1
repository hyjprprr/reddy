param(
  [switch]$BuildHap,
  [ValidateSet('arm64-v8a', 'x86_64')]
  [string]$Abi = 'arm64-v8a'
)

# CI 用仓颉环境准备脚本。
# - 优先使用 CANGJIE_SDK_HOME / DEVECO_CANGJIE_HOME 指向的 SDK；
# - 否则回落到 ~/.cangjie-sdk/26.0/cangjie；
# - 都没有且设置了 CANGJIE_SDK_URL 时下载并解压到 RUNNER_TEMP；
# - 校验 cjc 版本与 entry/cjpm.toml 的 cjc-version 一致（防止 ABI 混用）。
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Read-ExpectedVersion {
  $toml = Get-Content (Join-Path $root 'entry/cjpm.toml') -Raw
  $match = [regex]::Match($toml, 'cjc-version\s*=\s*"([^"]+)"')
  if (-not $match.Success) {
    throw 'entry/cjpm.toml 缺少 cjc-version'
  }
  return $match.Groups[1].Value
}

function Resolve-SdkHome {
  $candidates = @()
  if ($env:CANGJIE_SDK_HOME) { $candidates += $env:CANGJIE_SDK_HOME }
  if ($env:DEVECO_CANGJIE_HOME) { $candidates += $env:DEVECO_CANGJIE_HOME }
  $candidates += (Join-Path $env:USERPROFILE '.cangjie-sdk\26.0\cangjie')
  foreach ($candidate in $candidates) {
    if ($candidate -and (Test-Path (Join-Path $candidate 'build-tools\bin\cjc.exe'))) {
      return (Resolve-Path $candidate).Path
    }
  }
  if ($env:CANGJIE_SDK_URL) {
    $target = Join-Path $env:RUNNER_TEMP 'cangjie-sdk'
    if (-not (Test-Path (Join-Path $target 'build-tools\bin\cjc.exe'))) {
      $zip = Join-Path $env:RUNNER_TEMP 'cangjie-sdk.zip'
      Write-Host "下载仓颉 SDK：$env:CANGJIE_SDK_URL"
      Invoke-WebRequest -Uri $env:CANGJIE_SDK_URL -OutFile $zip -UseBasicParsing
      Expand-Archive -Path $zip -DestinationPath $target -Force
    }
    if (Test-Path (Join-Path $target 'build-tools\bin\cjc.exe')) {
      return $target
    }
  }
  return ''
}

$expected = Read-ExpectedVersion
$sdk = Resolve-SdkHome
if (-not $sdk) {
  Write-Host "::notice::未找到仓颉 SDK，跳过引擎单测。设置 CANGJIE_SDK_URL 可在 CI 下载。"
  exit 0
}

$env:DEVECO_CANGJIE_PATH = $sdk
$env:DEVECO_CANGJIE_PLUGIN_ENABLED = 'true'
$env:CANGJIE_HOME = Join-Path $sdk 'build-tools'
$env:PATH = "$env:CANGJIE_HOME\bin;$env:CANGJIE_HOME\tools\bin;" +
  "$env:CANGJIE_HOME\runtime\lib\windows_x86_64_cjnative;$env:PATH"

$version = (& "$env:CANGJIE_HOME\bin\cjc.exe" --version) -join ' '
Write-Host "仓颉编译器：$version"
$versionMatch = [regex]::Match($version, '(\d+\.\d+\.\d+(?:-[A-Za-z0-9.]+)?)')
if (-not $versionMatch.Success) {
  throw "无法解析 cjc 版本：$version"
}
$actual = $versionMatch.Groups[1].Value
$expectedNormalized = $expected.Split('-')[0]
if (-not $actual.StartsWith($expectedNormalized)) {
  throw "仓颉 SDK 版本不匹配：cjpm.toml 要求 $expected，实际 $actual。混用会触发 ABI 不兼容。"
}

Write-Host '运行引擎单测（cjpm test）……'
& (Join-Path $PSScriptRoot 'cj-test.ps1') -CangjieHome $sdk
if ($LASTEXITCODE -ne 0) {
  throw "引擎单测失败（exit $LASTEXITCODE）"
}

# 构建产物若携带仓库锁文件变化，说明依赖没有锁定，CI 必须报错。
git -C $root diff --exit-code -- engine/cjpm.lock entry/cjpm.lock 2>$null
if ($LASTEXITCODE -ne 0) {
  throw 'cjpm.lock 在构建后发生变化：依赖未锁定，请提交新的 lock 文件。'
}

if ($BuildHap) {
  $devecocli = Get-Command devecocli -ErrorAction SilentlyContinue
  if (-not $devecocli -or -not $env:DEVECO_HOME) {
    Write-Host '::notice::未安装 DevEco/devecocli，跳过 HAP 构建。'
    exit 0
  }
  Write-Host "构建 HAP（$Abi）……"
  & (Join-Path $PSScriptRoot 'build-abi.ps1') -Abi $Abi
  if ($LASTEXITCODE -ne 0) {
    throw "HAP 构建失败（exit $LASTEXITCODE）"
  }
}

Write-Host '仓颉 CI 校验通过。'
