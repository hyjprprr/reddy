param(
  [ValidateSet('start', 'stop', 'seed', 'status')]
  [string]$Action = 'start',
  [int[]]$Ports = @(7001, 7002, 7003),
  [string]$Password = 'Plain@6379_S3cure!',
  [string]$ConfigBase = 'D:\tools\redis-8.12.2-config\cluster',
  [string]$RedisHome = 'D:\tools\Redis-8.12.2\Redis-8.12.2-Windows-x64-msys2-with-Service'
)

# Local Redis 8.x 3-master cluster for engine cluster regression.
# The nodes advertise 127.0.0.1:<port>, so keep device rport ports identical.
$ErrorActionPreference = 'Stop'
$server = Join-Path $RedisHome 'redis-server.exe'
$cli = Join-Path $RedisHome 'redis-cli.exe'
if (-not (Test-Path $server) -or -not (Test-Path $cli)) {
  throw "Redis package not found under $RedisHome"
}

function To-CygwinPath([string]$path) {
  $normalized = $path -replace '\\', '/'
  if ($normalized -match '^([A-Za-z]):/(.*)$') {
    return '/cygdrive/' + $matches[1].ToLower() + '/' + $matches[2]
  }
  return $normalized
}

function Invoke-Redis([int]$port, [string[]]$cliArgs) {
  $all = @('-p', $port.ToString(), '-a', $Password) + $cliArgs
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $output = & $cli @all 2>&1
  $ErrorActionPreference = $previous
  return ($output | Where-Object { $_ -notmatch 'Warning: Using a password' }) -join "`n"
}

switch ($Action) {
  'start' {
    New-Item -ItemType Directory -Force $ConfigBase | Out-Null
    foreach ($port in $Ports) {
      $dir = Join-Path $ConfigBase $port.ToString()
      New-Item -ItemType Directory -Force $dir | Out-Null
      $lines = @(
        "port $port",
        'bind 0.0.0.0',
        'protected-mode no',
        'cluster-enabled yes',
        'cluster-bus-port-protected-mode no',
        "cluster-config-file nodes-$port.conf",
        'cluster-node-timeout 5000',
        'appendonly no',
        'save ""',
        ('dir ' + (To-CygwinPath $dir)),
        "dbfilename dump-$port.rdb",
        ('logfile "' + (To-CygwinPath $dir) + "/redis-$port.log`"")
      )
      if ($Password.Length -gt 0) {
        $lines += "requirepass $Password"
        $lines += "masterauth $Password"
      }
      [System.IO.File]::WriteAllText((Join-Path $dir 'redis.conf'), ($lines -join "`n"),
        (New-Object System.Text.UTF8Encoding($false)))
      Start-Process $server -ArgumentList (To-CygwinPath (Join-Path $dir 'redis.conf')) `
        -WorkingDirectory $RedisHome -WindowStyle Hidden | Out-Null
    }
    Start-Sleep -Seconds 3
    foreach ($port in $Ports) {
      if ((Invoke-Redis $port @('ping')) -notmatch 'PONG') {
        throw "node $port did not start"
      }
    }
    $state = Invoke-Redis $Ports[0] @('cluster', 'info')
    if ($state -notmatch 'cluster_state:ok') {
      $hosts = $Ports | ForEach-Object { "127.0.0.1:$_" }
      & $cli -a $Password --cluster create @hosts --cluster-replicas 0 --cluster-yes | Out-Null
      Start-Sleep -Seconds 3
    }
    Write-Host ('cluster ready: ' + ($Ports -join ','))
  }
  'seed' {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $i = 1
    foreach ($port in $Ports) {
      foreach ($n in 1..6) {
        if ((($n + $port) % $Ports.Count) -eq ($i - 1)) {
          & $cli -c -p $port -a $Password set "ui:cluster:k$n" "v$n" 2>$null | Out-Null
        }
      }
      $i += 1
    }
    # Ensure every key exists regardless of the shard mapping above.
    foreach ($n in 1..6) {
      & $cli -c -p $Ports[0] -a $Password set "ui:cluster:k$n" "v$n" 2>$null | Out-Null
    }
    & $cli -c -p $Ports[0] -a $Password hset ui:cluster:hash f1 v1 f2 v2 2>$null | Out-Null
    & $cli -c -p $Ports[0] -a $Password rpush ui:cluster:list a b c 2>$null | Out-Null
    $ErrorActionPreference = $previous
    Write-Host 'cluster seeded: ui:cluster:k1..k6 + hash + list'
  }
  'stop' {
    Get-CimInstance Win32_Process -Filter "Name='redis-server.exe'" |
      Where-Object { $_.CommandLine -and $_.CommandLine -like "*$ConfigBase*" } |
      ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Write-Host 'cluster stopped'
  }
  'status' {
    Write-Host (Invoke-Redis $Ports[0] @('cluster', 'info'))
  }
}
