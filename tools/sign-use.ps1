param(
  [Parameter(Mandatory = $true)]
  [string]$Device
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$signDir = Join-Path $root '.sign'
$source = Join-Path $signDir ($Device + '.json')
$target = Join-Path $signDir 'sign-config.json5'

if (-not (Test-Path $source)) {
  $available = @(Get-ChildItem $signDir -Filter '*.json' | ForEach-Object { $_.BaseName })
  Write-Host ("Unknown device: " + $Device)
  Write-Host ("Available: " + ($available -join ', '))
  exit 1
}

Copy-Item $source $target -Force
Write-Host ("Active signing config: " + $Device)
