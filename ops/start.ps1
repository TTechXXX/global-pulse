# 一键起停「环球热点」：PostgreSQL → mihomo（梯子） → Ollama（本地模型） → API → Web。
# 每个组件先看端口，已经在跑就跳过，所以重复调用是安全的。
#
#   .\ops\start.ps1          全部拉起
#   .\ops\status.ps1         看谁在跑
#   .\ops\stop.ps1           全部停掉
#   .\ops\refresh.ps1        采集 + 中文处理 + 归档清理 + 周报月报（计划任务每 30 分钟调一次）
#
# 路径和端口不写死在这里：先读 ops\paths.ps1（安装脚本生成），没有就用仓库相邻目录的默认值。
$ErrorActionPreference = "Stop"

$here = $PSScriptRoot
if (Test-Path -LiteralPath (Join-Path $here "paths.ps1")) { . (Join-Path $here "paths.ps1") }
else {
  $Root = Split-Path -Parent $here
  $Node = "node"
  $PgBin = "C:\Program Files\PostgreSQL\17\bin"
  $PgData = Join-Path $Root "..\pgdata"
  $PgPort = 5432
  $OllamaExe = "ollama"
  $OllamaModels = Join-Path $Root "..\ollama-models"
  $MihomoHome = Join-Path $Root "tools\vpn"
  $Mihomo = Join-Path $MihomoHome "mihomo.exe"
  $VpnPort = 7891
  $ApiPort = 3001
  $WebPort = 3000
  $LogDir = Split-Path -Parent $Root
}

function Test-Port([int]$Port) {
  [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
}

function Wait-Port([int]$Port, [int]$Seconds, [string]$Name) {
  for ($i = 0; $i -lt $Seconds; $i++) {
    if (Test-Port $Port) { Write-Host "  $Name 就绪（$Port）"; return $true }
    Start-Sleep -Seconds 1
  }
  Write-Host "  [警告] $Name 在 $Seconds 秒内没起来（$Port），看 $LogDir 下的日志"
  return $false
}

Write-Host "1/5 PostgreSQL"
if (Test-Port $PgPort) { Write-Host "  已在跑（$PgPort）" }
else {
  & "$PgBin\pg_ctl.exe" -D $PgData -l "$PgData\pg.log" start | Out-Null
  Wait-Port $PgPort 20 "PostgreSQL" | Out-Null
}

Write-Host "2/5 mihomo（梯子，mixed-port $VpnPort）"
$vpnConfig = Join-Path $MihomoHome "config.yaml"
if (-not (Test-Path -LiteralPath $vpnConfig)) {
  Write-Host "  [跳过] 没有 $vpnConfig：把 tools\vpn\config.example.yaml 复制成 config.yaml 再填自己的节点"
}
elseif (Test-Port $VpnPort) { Write-Host "  已在跑（$VpnPort）" }
else {
  Start-Process -FilePath $Mihomo -ArgumentList '-d', $MihomoHome `
    -WindowStyle Hidden -RedirectStandardOutput "$LogDir\mihomo.log" -RedirectStandardError "$LogDir\mihomo.err"
  Wait-Port $VpnPort 15 "mihomo" | Out-Null
}

Write-Host "3/5 Ollama（$OllamaModel）"
if (Test-Port 11434) { Write-Host "  已在跑（11434）" }
else {
  $env:OLLAMA_MODELS = $OllamaModels
  $env:OLLAMA_HOST = "127.0.0.1:11434"
  $env:OLLAMA_FLASH_ATTENTION = "1"
  Start-Process -FilePath $OllamaExe -ArgumentList 'serve' `
    -WindowStyle Hidden -RedirectStandardOutput "$LogDir\ollama-serve.log" -RedirectStandardError "$LogDir\ollama-serve.err"
  Wait-Port 11434 25 "Ollama" | Out-Null
}

Write-Host "4/5 API（$ApiPort）"
if (Test-Port $ApiPort) { Write-Host "  已在跑（$ApiPort）" }
else {
  Start-Process -FilePath $Node -ArgumentList "--env-file=$Root\.env", 'src/main.ts' `
    -WorkingDirectory "$Root\apps\api" -WindowStyle Hidden `
    -RedirectStandardOutput "$LogDir\api.log" -RedirectStandardError "$LogDir\api.err"
  Wait-Port $ApiPort 40 "API" | Out-Null
}

Write-Host "5/5 Web（$WebPort）"
if (Test-Port $WebPort) { Write-Host "  已在跑（$WebPort）" }
else {
  Start-Process -FilePath $Node -ArgumentList "--env-file=$Root\.env", 'server.ts' `
    -WorkingDirectory "$Root\apps\web" -WindowStyle Hidden `
    -RedirectStandardOutput "$LogDir\web.log" -RedirectStandardError "$LogDir\web.err"
  Wait-Port $WebPort 25 "Web" | Out-Null
}

Write-Host ""
Write-Host "热点台： http://127.0.0.1:$WebPort/"
Write-Host "周报月报： http://127.0.0.1:$WebPort/reports"
Write-Host "健康检查： .\ops\status.ps1"