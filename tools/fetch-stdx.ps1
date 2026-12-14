param(
  [string]$Version = '1.2.0.1'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$cache = Join-Path $root '.cache\stdx-release'
New-Item -ItemType Directory -Force $cache | Out-Null

$files = @(
  @{ Name = "cangjie-stdx-ohos-x64-$Version.zip"; Dest = 'ohos-x86_64'; Inner = 'linux_ohos_x86_64_cjnative' },
  @{ Name = "cangjie-stdx-ohos-aarch64-$Version.zip"; Dest = 'ohos-arm64'; Inner = 'linux_ohos_aarch64_cjnative' }
)

foreach ($f in $files) {
  $zip = Join-Path $cache $f.Name
  if (!(Test-Path $zip)) {
    Invoke-WebRequest -Uri "https://gitcode.com/Cangjie/cangjie_stdx/releases/download/v$Version/$($f.Name)" -OutFile $zip -UseBasicParsing
  }
  $extract = Join-Path $cache ($Version + '-' + $f.Dest)
  if (!(Test-Path $extract)) {
    Expand-Archive $zip -DestinationPath $extract -Force
  }
  $outDir = Join-Path $root ('third_party\stdx\' + $f.Dest)
  $stdxDir = Join-Path $outDir 'stdx'
  New-Item -ItemType Directory -Force $stdxDir | Out-Null
  Copy-Item (Join-Path $extract ($f.Inner + '\static\stdx\*')) $stdxDir -Force
  Copy-Item (Join-Path $extract ($f.Inner + '\package.json')) $outDir -Force
  Write-Host ("stdx staged: " + $stdxDir)
}
