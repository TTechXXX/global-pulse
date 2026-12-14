# 共享函数：CLI（app.ps1）和控制台窗口（console.ps1）都用这一份，避免两处逻辑不一致。
# 注意：本文件必须带 UTF-8 BOM，否则 Windows PowerShell 5.1 会把中文读成乱码。

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }

$Script:Local = $PSScriptRoot
$Script:Root = Split-Path -Parent $Script:Local
$Script:Config = Get-Content (Join-Path $Script:Local "config.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$Script:Run = Join-Path $Script:Local "run"
$Script:EnvFile = Join-Path $Script:Root ".env"
New-Item -ItemType Directory -Force $Script:Run | Out-Null

function Get-NodePath {
  if ($Script:Config.node -and (Test-Path $Script:Config.node)) { return $Script:Config.node }
  $cmd = Get-Command node -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  throw "找不到 node.exe：请在 local\config.json 里填 node 的路径。"
}

function Test-Port([int]$port, [int]$timeoutMs = 400) {
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $task = $client.ConnectAsync("127.0.0.1", $port)
    if (-not $task.Wait($timeoutMs)) { return $false }
    return $client.Connected
  } catch { return $false } finally { $client.Dispose() }
}

function Read-EnvMap {
  $map = @{}
  if (Test-Path $Script:EnvFile) {
    foreach ($line in Get-Content $Script:EnvFile -Encoding UTF8) {
      if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
      $name, $value = $line -split '=', 2
      $map[$name.Trim()] = $value
    }
  }
  return $map
}

function Write-EnvMap($values) {
  $map = Read-EnvMap
  foreach ($k in $values.Keys) { $map[$k] = $values[$k] }
  $order = @("DATABASE_URL","SITE_URL","API_BASE_URL","API_PORT","ADMIN_PASSWORD","AIHOT_DATA_DIR","EGRESS_PROXY_URL","COLLECT_ENABLED","MODEL_CALLS_ENABLED","LLM_BASE_URL","LLM_API_KEY","LLM_MODEL","LLM_EXTRA_JSON")
  $lines = New-Object System.Collections.Generic.List[string]
  foreach ($k in $order) { if ($map.ContainsKey($k)) { $lines.Add("$k=$($map[$k])") } }
  foreach ($k in $map.Keys) { if ($order -notcontains $k) { $lines.Add("$k=$($map[$k])") } }
  [System.IO.File]::WriteAllText($Script:EnvFile, ($lines -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Test-ModelKey([string]$baseUrl, [string]$key) {
  $uri = "$($baseUrl.TrimEnd('/'))/models"
  $null = Invoke-RestMethod -Uri $uri -Headers @{ Authorization = "Bearer $key" } -TimeoutSec 20
}

function Start-Database {
  if (Test-Port $Script:Config.postgres.port) { return }
  $pgCtl = Join-Path $Script:Config.postgres.bin "pg_ctl.exe"
  $ready = Join-Path $Script:Config.postgres.bin "pg_isready.exe"
  if (-not (Test-Path $pgCtl)) { throw "找不到 pg_ctl.exe：请在 local\config.json 里填 postgres.bin。" }
  $log = Join-Path $Script:Run "postgres.log"
  Start-Process -FilePath $pgCtl -WindowStyle Hidden `
    -ArgumentList @("-D", "`"$($Script:Config.postgres.data)`"", "-l", "`"$log`"", "-o", "`"-p $($Script:Config.postgres.port)`"", "start") `
    -RedirectStandardOutput (Join-Path $Script:Run "pg.out.log") -RedirectStandardError (Join-Path $Script:Run "pg.err.log") | Out-Null
  for ($i = 0; $i -lt 40; $i++) {
    if (Test-Path $ready) { & $ready -h 127.0.0.1 -p $Script:Config.postgres.port *> $null; if ($LASTEXITCODE -eq 0) { return } }
    elseif (Test-Port $Script:Config.postgres.port) { return }
    Start-Sleep -Milliseconds 500
  }
  throw "PostgreSQL 没起来，看 local\run\pg.err.log"
}

function Invoke-Sql([string]$sqlText) {
  $psql = Join-Path $Script:Config.postgres.bin "psql.exe"
  $env:PGCONNECT_TIMEOUT = "10"
  return (& $psql -w -h 127.0.0.1 -p $Script:Config.postgres.port -U $Script:Config.postgres.user -d $Script:Config.postgres.database -tAc $sqlText 2>&1 | Out-String).Trim()
}

function Initialize-Database {
  $psql = Join-Path $Script:Config.postgres.bin "psql.exe"
  $db = $Script:Config.postgres.database
  $exists = (& $psql -w -h 127.0.0.1 -p $Script:Config.postgres.port -U $Script:Config.postgres.user -tAc "select 1 from pg_database where datname='$db'" 2>&1 | Out-String).Trim()
  if ($exists -ne "1") {
    & $psql -w -h 127.0.0.1 -p $Script:Config.postgres.port -U $Script:Config.postgres.user -c "create database $db" *> $null
  }
}

function Invoke-Migrations {
  $node = Get-NodePath
  Push-Location $Script:Root
  try {
    & $node --env-file=.env scripts/migrate.ts *> (Join-Path $Script:Run "migrate.log")
    if ($LASTEXITCODE -ne 0) { throw "数据库迁移失败，看 local\run\migrate.log" }
    & $node --env-file=.env scripts/seed.ts *> (Join-Path $Script:Run "seed.log")
    if ($LASTEXITCODE -ne 0) { throw "导入信源失败，看 local\run\seed.log" }
  } finally { Pop-Location }
}

function Ensure-WebBuilt {
  if (Test-Path (Join-Path $Script:Root "apps\web\build\server\index.js")) { return }
  Push-Location $Script:Root
  try {
    & $Script:Config.npm run build -w "@aihot/web" *> (Join-Path $Script:Run "build.log")
    if ($LASTEXITCODE -ne 0) { throw "构建网页失败，看 local\run\build.log" }
  } finally { Pop-Location }
}

function Get-ServicePids {
  $file = Join-Path $Script:Run "pids.json"
  if (Test-Path $file) { return (Get-Content $file -Raw | ConvertFrom-Json) }
  return [pscustomobject]@{}
}

function Save-ServicePid([string]$name, [int]$value) {
  $pids = Get-ServicePids
  $pids | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force
  $pids | ConvertTo-Json | Set-Content (Join-Path $Script:Run "pids.json") -Encoding UTF8
}

function Start-ApiWeb {
  $node = Get-NodePath
  if (-not (Test-Port $Script:Config.apiPort)) {
    $p = Start-Process -FilePath $node -ArgumentList @("--env-file=.env", "apps/api/src/main.ts") -WorkingDirectory $Script:Root -WindowStyle Hidden -PassThru `
      -RedirectStandardOutput (Join-Path $Script:Run "api.log") -RedirectStandardError (Join-Path $Script:Run "api.err.log")
    Save-ServicePid "api" $p.Id
  }
  if (-not (Test-Port $Script:Config.webPort)) {
    $p = Start-Process -FilePath $node -ArgumentList @("--env-file=../../.env", "server.ts") -WorkingDirectory (Join-Path $Script:Root "apps\web") -WindowStyle Hidden -PassThru `
      -RedirectStandardOutput (Join-Path $Script:Run "web.log") -RedirectStandardError (Join-Path $Script:Run "web.err.log")
    Save-ServicePid "web" $p.Id
  }
  for ($i = 0; $i -lt 90; $i++) {
    if ((Test-Port $Script:Config.apiPort) -and (Test-Port $Script:Config.webPort)) { return }
    Start-Sleep -Milliseconds 500
  }
  throw "接口或网页没起来，看 local\run\api.err.log 与 web.err.log"
}

function Stop-ApiWeb {
  $pids = Get-ServicePids
  foreach ($name in @("api", "web")) {
    $procId = $pids.$name
    if ($procId -and (Get-Process -Id $procId -ErrorAction SilentlyContinue)) { Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue }
  }
  Remove-Item (Join-Path $Script:Run "pids.json") -Force -ErrorAction SilentlyContinue
}

function Start-Site([scriptblock]$log = $null) {
  $say = { param($m) if ($log) { & $log $m } }
  & $say "检查数据库…"; Start-Database
  & $say "检查数据库结构…"; Initialize-Database; Invoke-Migrations
  & $say "检查网页构建…"; Ensure-WebBuilt
  & $say "启动接口与网页…"; Start-ApiWeb
  & $say "已就绪：$($Script:Config.site)"
}

function Invoke-Daily([int]$count, [scriptblock]$log = $null) {
  $say = { param($m) if ($log) { & $log $m } }
  if ($count -le 0) { $count = [int]$Script:Config.papersPerRun }
  Start-Site -log $log
  $node = Get-NodePath
  $out = Join-Path $Script:Run "daily.log"
  Remove-Item $out -Force -ErrorAction SilentlyContinue
  & $say "处理最多 $count 条…（日志 local\run\daily.log）"
  $env:MODEL_CALLS_ENABLED = "true"
  $env:COLLECT_ENABLED = "false"
  Push-Location $Script:Root
  try {
    & $node --env-file=.env local/daily.ts --count $count *> $out
    if ($LASTEXITCODE -ne 0) { throw "日报生成失败，看 local\run\daily.log" }
  } finally { Pop-Location; Remove-Item Env:\MODEL_CALLS_ENABLED -ErrorAction SilentlyContinue }
  return (Get-Content $out -Encoding UTF8)
}

function Get-Stats {
  $articles = Invoke-Sql "select count(*) from articles"
  $selected = Invoke-Sql "select count(*) from publications where selected"
  $stories = Invoke-Sql "select count(*) from stories"
  $reports = Invoke-Sql "select count(*) from reports"
  $tokens = Invoke-Sql "select coalesce(sum((usage->>'total_tokens')::bigint),0) from receipts where status='completed'"
  $calls = Invoke-Sql "select count(*) from receipts where status='completed'"
  return [pscustomobject]@{ articles = $articles; selected = $selected; stories = $stories; reports = $reports; tokens = $tokens; calls = $calls }
}