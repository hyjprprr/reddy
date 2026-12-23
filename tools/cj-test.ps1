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

$root = Split-Path -Parent $PSScriptRoot
$targets = @(
  @{ Name = 'reddy_engine'; Dir = (Join-Path $root 'engine') },
  @{ Name = 'reddy_logic (entry host/ui core)'; Dir = (Join-Path $root 'entry/logic') }
)

$failed = $false
foreach ($target in $targets) {
  Write-Host "=== cjpm test: $($target.Name) ===" -ForegroundColor Cyan
  Push-Location $target.Dir
  try {
    & cjpm test --no-color
    if ($LASTEXITCODE -ne 0) {
      $failed = $true
    }
  } finally {
    Pop-Location
  }
}

if ($failed) {
  Write-Host 'One or more cjpm test targets failed.' -ForegroundColor Red
  exit 1
}
Write-Host 'All cjpm test targets passed.' -ForegroundColor Green
exit 0
