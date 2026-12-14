# 一次刷新：抓一遍信源 → 本地模型补中文和方向 → 归档清理（7 天）→ 该出周报/月报就出。
# 计划任务每 30 分钟调它一次；也可以手动跑。
#
#   .\ops\refresh.ps1                 常规刷新（采集 + 中文 + 生命周期 + 报告）
#   .\ops\refresh.ps1 -SkipCollect    不动信源，只补中文、做归档和报告
#   .\ops\refresh.ps1 -SkipModel      只采集+归档，不调模型（模型更新时用）
#
# 周报：每周一生成上周（周一 00:00 → 本周一 00:00）。
# 月报：每月 1 日生成上月；上月归档数据不满 28 天会自己跳过（库里用 --force 可越过）。
param(
  [switch]$SkipCollect,
  [switch]$SkipModel
)
$ErrorActionPreference = "Stop"

if (Test-Path -LiteralPath (Join-Path $PSScriptRoot "paths.ps1")) { . (Join-Path $PSScriptRoot "paths.ps1") }
else {
  $Root = Split-Path -Parent $PSScriptRoot
  $Node = "node"
  $PgBin = "C:\Program Files\PostgreSQL\17\bin"
  $PgData = Join-Path $Root "..\pgdata"
  $PgPort = 5432
  $PgDb = "globalpulse"
  $PgUser = "postgres"
  $OllamaExe = "ollama"
  $OllamaModels = Join-Path $Root "..\ollama-models"
  $MihomoHome = Join-Path $Root "tools\vpn"
  $Mihomo = Join-Path $MihomoHome "mihomo.exe"
  $VpnPort = 7891
  $LogDir = Split-Path -Parent $Root
}

$env:EGRESS_PROXY_URL = "http://127.0.0.1:$VpnPort"
$env:NO_PROXY = "127.0.0.1,localhost"

Set-Location $Root
$RefreshLog = Join-Path $LogDir "refresh.log"
$CollectLog = Join-Path $LogDir "collect.log"
$LocalizeLog = Join-Path $LogDir "localize.log"
$MaintainLog = Join-Path $LogDir "maintain.log"
$ReportLog = Join-Path $LogDir "report.log"

# 同一时刻只允许一份刷新在跑：采集和本地化都会抢日志与模型，撞一起只会互相打断。
$lock = Join-Path $LogDir "refresh.lock"
if (Test-Path -LiteralPath $lock) {
  $age = (Get-Date) - (Get-Item -LiteralPath $lock).LastWriteTime
  if ($age.TotalMinutes -lt 20) { exit 0 }
}
Set-Content -LiteralPath $lock -Value (Get-Date -Format o)

function Log([string]$Text) {
  # 不用 Add-Content：Windows PowerShell 5.1 默认按 ANSI 落盘，中文会变乱码。
  $stamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
  [System.IO.File]::AppendAllText($RefreshLog, "[$stamp] $Text`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

try {
  Log "refresh start"

  # 端口不在就先拉起（机器重启后计划任务也能自愈）。
  if (-not (Get-NetTCPConnection -LocalPort $PgPort -State Listen -ErrorAction SilentlyContinue)) {
    & "$PgBin\pg_ctl.exe" -D $PgData -l "$PgData\pg.log" start | Out-Null
    Start-Sleep -Seconds 5
  }
  if (-not (Get-NetTCPConnection -LocalPort $VpnPort -State Listen -ErrorAction SilentlyContinue)) {
    $vpnConfig = Join-Path $MihomoHome "config.yaml"
    if (Test-Path -LiteralPath $vpnConfig) {
      Start-Process -FilePath $Mihomo -ArgumentList '-d', $MihomoHome `
        -WindowStyle Hidden -RedirectStandardOutput (Join-Path $LogDir "mihomo.log") -RedirectStandardError (Join-Path $LogDir "mihomo.err")
      Start-Sleep -Seconds 6
    }
    else {
      Log "没有 tools\vpn\config.yaml：境外信源会直连（多半失败）。复制 config.example.yaml 填自己的节点。"
    }
  }
  if (-not $SkipModel -and -not (Get-NetTCPConnection -LocalPort 11434 -State Listen -ErrorAction SilentlyContinue)) {
    $env:OLLAMA_MODELS = $OllamaModels
    $env:OLLAMA_HOST = "127.0.0.1:11434"
    Start-Process -FilePath $OllamaExe -ArgumentList 'serve' `
      -WindowStyle Hidden -RedirectStandardOutput (Join-Path $LogDir "ollama-serve.log") -RedirectStandardError (Join-Path $LogDir "ollama-serve.err")
    Start-Sleep -Seconds 12
  }

  if (-not $SkipCollect) {
    # 信源清单直接从库里取，省得另存一份会过期的名单。
    $ids = (& "$PgBin\psql.exe" -h 127.0.0.1 -p $PgPort -U $PgUser -d $PgDb -t -A -c "select id from sources where enabled order by id") -split "`r?`n" | Where-Object { $_ }
    Log "采集 $($ids.Count) 个信源"
    & $Node --env-file=.env scripts/collect.ts @ids *>> $CollectLog
  }

  if (-not $SkipModel) {
    # 只处理最近 30 小时没翻译过的，避免每轮重复算。
    & $Node --env-file=.env scripts/localize.ts --hours 30 --limit 120 *>> $LocalizeLog
  }

  # 生命周期：满 7 天的稿件压成快照（标题/摘要/方向/国家/原文链接）后从 articles 删掉。
  & $Node --env-file=.env scripts/maintain.ts *>> $MaintainLog
  Log "归档清理完成"

  # 周报：周一；月报：每月 1 日。生成失败只记日志，不拖垮下一轮刷新。
  $today = Get-Date
  if ($today.DayOfWeek -eq [System.DayOfWeek]::Monday) {
    & $Node --env-file=.env scripts/report.ts --kind weekly *>> $ReportLog
    if ($LASTEXITCODE -eq 0) { Log "周报已生成" } else { Log "周报生成失败（exit $LASTEXITCODE）" }
  }
  if ($today.Day -eq 1) {
    & $Node --env-file=.env scripts/report.ts --kind monthly *>> $ReportLog
    if ($LASTEXITCODE -eq 0) { Log "月报已生成" } else { Log "月报生成失败（exit $LASTEXITCODE）" }
  }

  Log "refresh done"
}
catch {
  Log "refresh failed: $($_.Exception.Message)"
  throw
}
finally { Remove-Item -LiteralPath $lock -Force -ErrorAction SilentlyContinue }