param(
  [ValidateSet('start', 'stop', 'seed', 'status', 'failover')]
  [string]$Action = 'start',
  [int]$MasterPort = 6390,
  [int]$ReplicaPort = 6391,
  [int[]]$SentinelPorts = @(26379, 26380, 26381),
  [string]$MasterName = 'mymaster',
  [string]$Password = 'Plain@6379_S3cure!',
  [string]$ConfigBase = 'D:\tools\redis-8.12.2-config\sentinel',
  [string]$RedisHome = 'D:\tools\Redis-8.12.2\Redis-8.12.2-Windows-x64-msys2-with-Service'
)

# Local 1 master + 1 replica + 3 sentinels for engine sentinel regression.
$ErrorActionPreference = 'Stop'
$server = Join-Path $RedisHome 'redis-server.exe'
$cli = Join-Path $RedisHome 'redis-cli.exe'
if (-not (Test-Path $server)) {
  throw "Redis package not found under $RedisHome"
}

function To-CygwinPath([string]$path) {
  $normalized = $path -replace '\\', '/'
  if ($normalized -match '^([A-Za-z]):/(.*)$') {
    return '/cygdrive/' + $matches[1].ToLower() + '/' + $matches[2]
  }
  return $normalized
}

function Invoke-Cli([string[]]$cliArgs) {
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $output = & $cli @cliArgs 2>&1
  $ErrorActionPreference = $previous
  return ($output | Where-Object { $_ -notmatch 'Warning: Using a password' }) -join "`n"
}

function Write-DataConf([int]$port, [string]$extra) {
  $dir = Join-Path $ConfigBase $port.ToString()
  New-Item -ItemType Directory -Force $dir | Out-Null
  $lines = @(
    "port $port",
    'bind 0.0.0.0',
    'protected-mode no',
    'appendonly no',
    'save ""',
    ('dir ' + (To-CygwinPath $dir)),
    "dbfilename dump-$port.rdb",
    ('logfile "' + (To-CygwinPath $dir) + "/redis-$port.log`""),
    "requirepass $Password",
    "masterauth $Password"
  )
  if ($extra.Length -gt 0) { $lines += $extra }
  [System.IO.File]::WriteAllText((Join-Path $dir 'redis.conf'), ($lines -join "`n"),
    (New-Object System.Text.UTF8Encoding($false)))
  return (Join-Path $dir 'redis.conf')
}

function Write-SentinelConf([int]$port) {
  $dir = Join-Path $ConfigBase ("s$port")
  New-Item -ItemType Directory -Force $dir | Out-Null
  $lines = @(
    "port $port",
    'bind 0.0.0.0',
    'protected-mode no',
    ('dir ' + (To-CygwinPath $dir)),
    ('logfile "' + (To-CygwinPath $dir) + "/sentinel-$port.log`""),
    "sentinel monitor $MasterName 127.0.0.1 $MasterPort 2",
    "sentinel auth-pass $MasterName $Password",
    "sentinel down-after-milliseconds $MasterName 5000",
    "sentinel failover-timeout $MasterName 10000",
    'sentinel resolve-hostnames no',
    'sentinel announce-hostnames no'
  )
  [System.IO.File]::WriteAllText((Join-Path $dir 'sentinel.conf'), ($lines -join "`n"),
    (New-Object System.Text.UTF8Encoding($false)))
  return (Join-Path $dir 'sentinel.conf')
}

switch ($Action) {
  'start' {
    $masterConf = Write-DataConf $MasterPort ''
    $replicaConf = Write-DataConf $ReplicaPort "replicaof 127.0.0.1 $MasterPort"
    Start-Process $server -ArgumentList (To-CygwinPath $masterConf) -WorkingDirectory $RedisHome -WindowStyle Hidden | Out-Null
    Start-Process $server -ArgumentList (To-CygwinPath $replicaConf) -WorkingDirectory $RedisHome -WindowStyle Hidden | Out-Null
    Start-Sleep -Seconds 2
    foreach ($port in $SentinelPorts) {
      $conf = Write-SentinelConf $port
      Start-Process $server -ArgumentList ((To-CygwinPath $conf) + ' --sentinel') -WorkingDirectory $RedisHome -WindowStyle Hidden | Out-Null
    }
    Start-Sleep -Seconds 3
    if ((Invoke-Cli @('-p', $MasterPort.ToString(), '-a', $Password, 'ping')) -notmatch 'PONG') {
      throw 'master did not start'
    }
    $master = Invoke-Cli @('-p', $SentinelPorts[0].ToString(), 'sentinel', 'get-master-addr-by-name', $MasterName)
    Write-Host ('sentinel ready, current master: ' + ($master -replace "`n", ':'))
  }
  'seed' {
    foreach ($n in 1..3) {
      Invoke-Cli @('-p', $MasterPort.ToString(), '-a', $Password, 'set', "ui:sentinel:k$n", "v$n") | Out-Null
    }
    Write-Host 'sentinel seeded: ui:sentinel:k1..k3'
  }
  'failover' {
    Invoke-Cli @('-p', $SentinelPorts[0].ToString(), 'sentinel', 'failover', $MasterName) | Out-Null
    Start-Sleep -Seconds 8
    $master = Invoke-Cli @('-p', $SentinelPorts[0].ToString(), 'sentinel', 'get-master-addr-by-name', $MasterName)
    Write-Host ('after failover, current master: ' + ($master -replace "`n", ':'))
  }
  'stop' {
    Get-CimInstance Win32_Process -Filter "Name='redis-server.exe'" |
      Where-Object { $_.CommandLine -and $_.CommandLine -like "*$ConfigBase*" } |
      ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Write-Host 'sentinel stopped'
  }
  'status' {
    foreach ($port in $SentinelPorts) {
      Write-Host ("sentinel $port -> " + ((Invoke-Cli @('-p', $port.ToString(), 'sentinel', 'get-master-addr-by-name', $MasterName)) -replace "`n", ':'))
    }
  }
}
