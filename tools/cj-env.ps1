$CjRoot = Join-Path $env:USERPROFILE '.cangjie-sdk\26.0\cangjie'
$env:DEVECO_CANGJIE_PATH = $CjRoot
$env:DEVECO_CANGJIE_PLUGIN_ENABLED = 'true'
$env:CANGJIE_HOME = Join-Path $CjRoot 'build-tools'
$env:PATH = "$CjRoot\build-tools\runtime\lib\windows_x86_64_cjnative;$CjRoot\build-tools\bin;$CjRoot\build-tools\tools\bin;$env:PATH"
Write-Host "Cangjie SDK: $CjRoot"
