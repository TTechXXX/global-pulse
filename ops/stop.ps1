# 停掉 API 和 Web（节点、模型、数据库留着：重启它们最快，也避免反复打断 Ollama 的模型驻留）。
#   .\ops\stop.ps1          只停 API/Web
#   .\ops\stop.ps1 -All     连 mihomo、Ollama、PostgreSQL 一起停
param([switch]$All)
$ErrorActionPreference = "SilentlyContinue"

if (Test-Path -LiteralPath (Join-Path $PSScriptRoot "paths.ps1")) { . (Join-Path $PSScriptRoot "paths.ps1") }
else {
  $PgBin = "C:\Program Files\PostgreSQL\17\bin"
  $PgData = "pgdata"
  $VpnPort = 7891
  $ApiPort = 3001
  $WebPort = 3000
}

function Stop-Port([int]$Port, [string]$Name) {
  $conn = Get-NetTCPConnection -LocalPort $Port -State Listen
  if (-not $conn) { Write-Host "$Name 本来就没在跑"; return }
  $conn | Select-Object -ExpandProperty OwningProcess -Unique | ForEach-Object {
    Stop-Process -Id $_ -Force
    Write-Host "已停 $Name（pid $_）"
  }
}

Stop-Port $WebPort "Web"
Stop-Port $ApiPort "API"

if ($All) {
  Stop-Port $VpnPort "mihomo"
  Stop-Port 11434 "Ollama"
  & "$PgBin\pg_ctl.exe" -D $PgData -m fast stop | Out-Null
  Write-Host "已停 PostgreSQL"
}