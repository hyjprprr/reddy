param(
  [string]$CangjieHome = $env:DEVECO_CANGJIE_HOME
)

$ErrorActionPreference = 'Stop'
if (-not $CangjieHome -or -not (Test-Path $CangjieHome)) {
  $CangjieHome = Join-Path $env:USERPROFILE '.cangjie-sdk\26.0\cangjie'
}
if (-not (Test-Path $CangjieHome)) {
  throw "Cangjie SDK not found. Set DEVECO_CANGJIE_HOME or pass -CangjieHome."
}

$buildTools = Join-Path $CangjieHome 'build-tools'
$runtimeLib = Join-Path $buildTools 'runtime\lib\windows_x86_64_cjnative'
$env:CANGJIE_HOME = $buildTools
$env:PATH = "$buildTools\bin;$buildTools\tools\bin;$runtimeLib;$env:PATH"

$engineDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'engine'
Push-Location $engineDir
try {
  & cjpm test --no-color
  exit $LASTEXITCODE
} finally {
  Pop-Location
}
