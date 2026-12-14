# 看五个组件是否在线，以及左栏现在能筛出多少条。
$ErrorActionPreference = "SilentlyContinue"

if (Test-Path -LiteralPath (Join-Path $PSScriptRoot "paths.ps1")) { . (Join-Path $PSScriptRoot "paths.ps1") }
else {
  $PgPort = 5432
  $VpnPort = 7891
  $ApiPort = 3001
  $WebPort = 3000
}

$rows = @(
  @{ Name = "PostgreSQL"; Port = $PgPort },
  @{ Name = "mihomo 梯子"; Port = $VpnPort },
  @{ Name = "mihomo 控制面"; Port = 9091 },
  @{ Name = "Ollama"; Port = 11434 },
  @{ Name = "API"; Port = $ApiPort },
  @{ Name = "Web"; Port = $WebPort }
)

foreach ($row in $rows) {
  $conn = Get-NetTCPConnection -LocalPort $row.Port -State Listen
  if ($conn) {
    $pid2 = ($conn | Select-Object -First 1).OwningProcess
    $proc = Get-Process -Id $pid2 -ErrorAction SilentlyContinue
    "{0,-14} 在线  {1,5}  pid={2,-6} {3}" -f $row.Name, $row.Port, $pid2, $proc.ProcessName
  }
  else {
    "{0,-14} 离线  {1,5}" -f $row.Name, $row.Port
  }
}

""
# Windows PowerShell 5.1 没有 -NoProxy；先把默认代理摘掉，否则会走系统那条 7890 变成 502。
[System.Net.WebRequest]::DefaultWebProxy = $null
try {
  $stats = Invoke-RestMethod -Uri "http://127.0.0.1:$ApiPort/api/live/stats?hours=48" -TimeoutSec 10
  "近 48 小时：{0} 篇稿件，{1} 篇已出中文，覆盖 {2} 个方向" -f $stats.articles, $stats.localized, $stats.topics
}
catch {
  "统计接口没响应（API 可能还在冷启动，约 10 秒）"
}