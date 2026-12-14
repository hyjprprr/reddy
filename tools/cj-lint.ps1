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
$env:PATH = "$buildTools\tools\bin;$buildTools\tools\lib;$buildTools\bin;$runtimeLib;$env:PATH"

$root = Split-Path -Parent $PSScriptRoot
$targets = @(
  (Join-Path $root 'engine\src'),
  (Join-Path $root 'entry\src\main\cangjie')
)

foreach ($target in $targets) {
  Write-Host ("cjfmt: " + $target)
  & cjfmt -d $target
  if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
  }
}

$report = Join-Path $env:TEMP 'cjlint-report.json'
$mandatory = 0
$total = 0
foreach ($target in $targets) {
  Write-Host ("cjlint: " + $target)
  & cjlint -f $target -m $buildTools -r json -o $report
  if (-not (Test-Path $report)) {
    continue
  }
  $items = Get-Content $report -Raw | ConvertFrom-Json
  if ($null -ne $items) {
    $total += $items.Count
    $mandatory += @($items | Where-Object { $_.defectLevel -ne 'SUGGESTIONS' }).Count
  }
  Remove-Item $report -Force
}

Write-Host ("cjlint total=$total mandatory=$mandatory")
if ($mandatory -gt 0) {
  Write-Error "cjlint reported $mandatory mandatory defect(s)"
  exit 1
}
