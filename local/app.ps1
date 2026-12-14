<#
 命令行入口（控制台窗口是 console.ps1）。由 start.cmd / daily.cmd / stop.cmd / status.cmd 调用。
   powershell -ExecutionPolicy Bypass -File local\app.ps1 -Action start
   powershell -ExecutionPolicy Bypass -File local\app.ps1 -Action start -Key sk-xxx -BaseUrl https://dashscope.aliyuncs.com/compatible-mode/v1 -Model qwen3.8-flash
   powershell -ExecutionPolicy Bypass -File local\app.ps1 -Action daily -Count 60
   powershell -ExecutionPolicy Bypass -File local\app.ps1 -Action stop
#>
param(
  [ValidateSet("start", "daily", "stop", "status")]
  [string]$Action = "start",
  [string]$Key = "",
  [string]$BaseUrl = "",
  [string]$Model = "",
  [int]$Count = 0,
  [switch]$NoOpen
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib.ps1")

switch ($Action) {
  "start" {
    $values = @{}
    if ($BaseUrl) { $values["LLM_BASE_URL"] = $BaseUrl }
    if ($Model) { $values["LLM_MODEL"] = $Model }
    if ($Key) {
      $values["LLM_API_KEY"] = $Key
      $check = if ($BaseUrl) { $BaseUrl } else { (Read-EnvMap)["LLM_BASE_URL"] }
      if (-not $check) { throw "请同时给出 -BaseUrl" }
      Write-Host "校验 Key…"
      Test-ModelKey $check $Key
      Write-Host "Key 可用"
    }
    if ($values.Count -gt 0) { Write-EnvMap $values; Write-Host "已写入 .env" }
    Start-Site -log { param($m) Write-Host $m }
    if (-not $NoOpen) { Start-Process $Config.site }
  }
  "daily" {
    $lines = Invoke-Daily -count $Count -log { param($m) Write-Host $m }
    $lines | ForEach-Object { Write-Host $_ }
    if (-not $NoOpen) { Start-Process "$($Config.site)/daily" }
  }
  "stop" { Stop-ApiWeb; Write-Host "已停止接口与网页；数据库保持运行。" }
  "status" {
    Write-Host "网页 $($Config.webPort)：$(if (Test-Port $Config.webPort) { '在跑' } else { '未启动' })"
    Write-Host "接口 $($Config.apiPort)：$(if (Test-Port $Config.apiPort) { '在跑' } else { '未启动' })"
    Write-Host "数据库 $($Config.postgres.port)：$(if (Test-Port $Config.postgres.port) { '在跑' } else { '未启动' })"
    $m = Read-EnvMap
    Write-Host "MODEL_CALLS_ENABLED=$($m['MODEL_CALLS_ENABLED'])  COLLECT_ENABLED=$($m['COLLECT_ENABLED'])"
  }
}
