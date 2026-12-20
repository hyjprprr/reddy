# Reddy Cangjie UI build wrapper
# Why this exists: hvigor only enables the Cangjie plugin when the env vars are set
# BEFORE project evaluation, and the schema rejects `cangjieOptions` otherwise.
param(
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
Push-Location $project
try {
  devecocli build
  if ($LASTEXITCODE -ne 0) {
    throw "devecocli build failed: $LASTEXITCODE"
  }
  if ($Install) {
    devecocli run --skip-build --device $Device
  }
} finally {
  Pop-Location
}
