# 环球热点 · 本地控制台：一个窗口管完「填 Key → 启动 → 生成日报 → 看花费」。
# 由 GlobalPulse.cmd 启动；所有平台逻辑在 local/lib.ps1，日报流水线在 local/daily.ts。
# 本文件必须带 UTF-8 BOM。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot "lib.ps1")

[System.Windows.Forms.Application]::EnableVisualStyles()

$INK = [System.Drawing.ColorTranslator]::FromHtml("#E8EEF1")
$MUTED = [System.Drawing.ColorTranslator]::FromHtml("#8FA3AD")
$BG = [System.Drawing.ColorTranslator]::FromHtml("#13191C")
$CARD = [System.Drawing.ColorTranslator]::FromHtml("#1A2226")
$LOG_BG = [System.Drawing.ColorTranslator]::FromHtml("#0E1417")
$ACCENT = [System.Drawing.ColorTranslator]::FromHtml("#2CE2E8")
$OK = [System.Drawing.ColorTranslator]::FromHtml("#5BD98A")
$OFF = [System.Drawing.ColorTranslator]::FromHtml("#5C6B72")
$WARN = [System.Drawing.ColorTranslator]::FromHtml("#E8B85B")

$form = New-Object System.Windows.Forms.Form
$form.Text = "环球热点 · 本地控制台"
$form.Size = New-Object System.Drawing.Size(1060, 760)
$form.MinimumSize = New-Object System.Drawing.Size(900, 640)
$form.BackColor = $BG
$form.ForeColor = $INK
$form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$form.StartPosition = "CenterScreen"

function New-Label($text, $size = 9, $color = $null, $bold = $false) {
  $l = New-Object System.Windows.Forms.Label
  $l.Text = $text
  $l.AutoSize = $true
  $l.ForeColor = if ($color) { $color } else { $INK }
  $l.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
  return $l
}

function New-Button($text, $x, $y, $w, $h, $accent = $false) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.Location = New-Object System.Drawing.Point($x, $y)
  $b.Size = New-Object System.Drawing.Size($w, $h)
  $b.FlatStyle = "Flat"
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.BorderColor = if ($accent) { $ACCENT } else { [System.Drawing.ColorTranslator]::FromHtml("#2C3A40") }
  $b.BackColor = if ($accent) { $ACCENT } else { $CARD }
  $b.ForeColor = if ($accent) { $BG } else { $INK }
  $b.Cursor = "Hand"
  return $b
}

function New-Input($y, $value = "", $password = $false) {
  $t = New-Object System.Windows.Forms.TextBox
  $t.Location = New-Object System.Drawing.Point(20, $y)
  $t.Size = New-Object System.Drawing.Size(280, 26)
  $t.BackColor = $LOG_BG
  $t.ForeColor = $INK
  $t.BorderStyle = "FixedSingle"
  $t.Text = $value
  if ($password) { $t.UseSystemPasswordChar = $true }
  return $t
}

# ── 顶部 ─────────────────────────────────────────────────────────────
$title = New-Label "环球热点" 20 $INK $true
$title.Location = New-Object System.Drawing.Point(24, 18)
$form.Controls.Add($title)
$subtitle = New-Label "全球新闻热点报告 · 本地控制台" 9.5 $MUTED
$subtitle.Location = New-Object System.Drawing.Point(26, 54)
$form.Controls.Add($subtitle)

$statusDb = New-Label "● 数据库" 10 $OFF
$statusDb.Location = New-Object System.Drawing.Point(700, 26)
$form.Controls.Add($statusDb)
$statusApi = New-Label "● 接口" 10 $OFF
$statusApi.Location = New-Object System.Drawing.Point(800, 26)
$form.Controls.Add($statusApi)
$statusWeb = New-Label "● 网页" 10 $OFF
$statusWeb.Location = New-Object System.Drawing.Point(890, 26)
$form.Controls.Add($statusWeb)

# ── 左侧设置卡片 ──────────────────────────────────────────────────────
$card = New-Object System.Windows.Forms.Panel
$card.Location = New-Object System.Drawing.Point(24, 92)
$card.Size = New-Object System.Drawing.Size(320, 520)
$card.BackColor = $CARD
$form.Controls.Add($card)

$cardTitle = New-Label "模型接口" 11 $INK $true
$cardTitle.Location = New-Object System.Drawing.Point(20, 16)
$card.Controls.Add($cardTitle)
$cardHint = New-Label "任意 OpenAI 兼容接口；不用下载模型" 8.5 $MUTED
$cardHint.Location = New-Object System.Drawing.Point(20, 42)
$card.Controls.Add($cardHint)

$env0 = Read-EnvMap
$lblBase = New-Label "接口地址" 8.5 $MUTED
$lblBase.Location = New-Object System.Drawing.Point(20, 72)
$card.Controls.Add($lblBase)
$inBase = New-Input 92 $env0["LLM_BASE_URL"]
$card.Controls.Add($inBase)

$lblModel = New-Label "模型名" 8.5 $MUTED
$lblModel.Location = New-Object System.Drawing.Point(20, 128)
$card.Controls.Add($lblModel)
$inModel = New-Input 148 $env0["LLM_MODEL"]
$card.Controls.Add($inModel)

$lblKey = New-Label "API Key" 8.5 $MUTED
$lblKey.Location = New-Object System.Drawing.Point(20, 184)
$card.Controls.Add($lblKey)
$inKey = New-Input 204 "" $true
$card.Controls.Add($inKey)
$keyHint = New-Label $(if ($env0["LLM_API_KEY"]) { "已保存（留空则保持不变）" } else { "第一次使用请在这里填入" }) 8 $MUTED
$keyHint.Location = New-Object System.Drawing.Point(20, 232)
$card.Controls.Add($keyHint)

$lblCount = New-Label "每次处理条数" 8.5 $MUTED
$lblCount.Location = New-Object System.Drawing.Point(20, 262)
$card.Controls.Add($lblCount)
$inCount = New-Object System.Windows.Forms.NumericUpDown
$inCount.Location = New-Object System.Drawing.Point(20, 282)
$inCount.Size = New-Object System.Drawing.Size(110, 26)
$inCount.Minimum = 1
$inCount.Maximum = 500
$inCount.Value = [int]$Config.papersPerRun
$inCount.BackColor = $LOG_BG
$inCount.ForeColor = $INK
$inCount.BorderStyle = "FixedSingle"
$card.Controls.Add($inCount)
$countHint = New-Label "每条约 5 次模型调用" 8 $MUTED
$countHint.Location = New-Object System.Drawing.Point(140, 286)
$card.Controls.Add($countHint)

$btnSave = New-Button "保存并校验 Key" 20 330 280 34 $true
$card.Controls.Add($btnSave)
$btnStart = New-Button "启动站点" 20 376 134 34
$card.Controls.Add($btnStart)
$btnStop = New-Button "停止站点" 166 376 134 34
$card.Controls.Add($btnStop)

$sourceInfo = New-Label "信源 $($Config.sources.Count) 个 · 每次 $($Config.papersPerRun) 条" 8.5 $MUTED
$sourceInfo.Location = New-Object System.Drawing.Point(20, 428)
$card.Controls.Add($sourceInfo)
$where = New-Label "日报 08:00 出刊 · 数据只留在本机" 8.5 $MUTED
$where.Location = New-Object System.Drawing.Point(20, 452)
$card.Controls.Add($where)

# ── 右侧日志 ─────────────────────────────────────────────────────────
$logTitle = New-Label "运行日志" 11 $INK $true
$logTitle.Location = New-Object System.Drawing.Point(368, 96)
$form.Controls.Add($logTitle)

$log = New-Object System.Windows.Forms.RichTextBox
$log.Location = New-Object System.Drawing.Point(368, 124)
$log.Size = New-Object System.Drawing.Size(660, 448)
$log.BackColor = $LOG_BG
$log.ForeColor = $INK
$log.BorderStyle = "None"
$log.ReadOnly = $true
$log.WordWrap = $false
$log.Font = New-Object System.Drawing.Font("Consolas", 9)
$log.DetectUrls = $false
$form.Controls.Add($log)

function Write-Log([string]$text, $color = $null) {
  $log.SelectionStart = $log.TextLength
  $log.SelectionColor = if ($color) { $color } else { $INK }
  $log.AppendText("$text`r`n")
  $log.SelectionStart = $log.TextLength
  $log.ScrollToCaret()
  [System.Windows.Forms.Application]::DoEvents()
}

# ── 底部 ─────────────────────────────────────────────────────────────
$statsLabel = New-Label "文章 — · 精选 — · 事件 — · 日报 —" 9 $MUTED
$statsLabel.Location = New-Object System.Drawing.Point(24, 636)
$form.Controls.Add($statsLabel)
$costLabel = New-Label "模型调用 — 次 · — tokens" 9 $MUTED
$costLabel.Location = New-Object System.Drawing.Point(24, 662)
$form.Controls.Add($costLabel)

$btnDaily = New-Button "生成日报" 640 640 120 38 $true
$form.Controls.Add($btnDaily)
$btnOpenDaily = New-Button "打开日报" 768 640 110 38
$form.Controls.Add($btnOpenDaily)
$btnOpenSite = New-Button "打开网站" 886 640 110 38
$form.Controls.Add($btnOpenSite)
$btnAdmin = New-Button "后台" 747 592 110 34
$form.Controls.Add($btnAdmin)

function Update-Status {
  $db = Test-Port $Config.postgres.port
  $api = Test-Port $Config.apiPort
  $web = Test-Port $Config.webPort
  $statusDb.ForeColor = if ($db) { $OK } else { $OFF }
  $statusApi.ForeColor = if ($api) { $OK } else { $OFF }
  $statusWeb.ForeColor = if ($web) { $OK } else { $OFF }
  $btnStart.Enabled = -not ($api -and $web)
  $btnStop.Enabled = $api -or $web
}

function Update-Stats {
  try {
    $s = Get-Stats
    $statsLabel.Text = "文章 $($s.articles) · 精选 $($s.selected) · 事件 $($s.stories) · 日报 $($s.reports)"
    $costLabel.Text = "模型调用 $($s.calls) 次 · $([int]$s.tokens | '{0:N0}' -f $_) tokens"
  } catch {
    $statsLabel.Text = "文章 — · 精选 — · 事件 — · 日报 —"
  }
}

# ── 行为 ─────────────────────────────────────────────────────────────
$btnSave.Add_Click({
  try {
    $baseUrl = $inBase.Text.Trim()
    $model = $inModel.Text.Trim()
    $key = $inKey.Text.Trim()
    if (-not $baseUrl) { throw "请填接口地址，例如 https://dashscope.aliyuncs.com/compatible-mode/v1" }
    if (-not $model) { throw "请填模型名，例如 qwen3.8-flash" }
    $existing = (Read-EnvMap)["LLM_API_KEY"]
    if (-not $key -and -not $existing) { throw "请填 API Key" }
    $values = @{ LLM_BASE_URL = $baseUrl; LLM_MODEL = $model }
    if ($key) { $values["LLM_API_KEY"] = $key }
    Write-Log "校验模型接口…" $MUTED
    Test-ModelKey $baseUrl $(if ($key) { $key } else { $existing })
    Write-EnvMap $values
    $inKey.Clear()
    $keyHint.Text = "已保存（留空则保持不变）"
    Write-Log "Key 可用，已写入 .env。重启站点后生效。" $OK
  } catch {
    Write-Log "保存失败：$($_.Exception.Message)" $WARN
  }
})

$btnStart.Add_Click({
  try {
    Write-Log "启动站点…" $MUTED
    Start-Site -log { param($m) Write-Log $m $MUTED }
    Write-Log "站点已启动：$($Config.site)" $OK
    Start-Process $Config.site
    Update-Status
  } catch {
    Write-Log "启动失败：$($_.Exception.Message)" $WARN
  }
})

$btnStop.Add_Click({
  Stop-ApiWeb
  Write-Log "已停止接口与网页（数据库保持运行）" $MUTED
  Update-Status
})

$script:dailyRunning = $false
$btnDaily.Add_Click({
  if ($script:dailyRunning) { return }
  $script:dailyRunning = $true
  $btnDaily.Enabled = $false
  $btnDaily.Text = "生成中…"
  $count = [int]$inCount.Value
  Write-Log "开始生成日报：最多 $count 条" $MUTED
  $ps = New-Object System.Diagnostics.ProcessStartInfo
  $ps.FileName = "powershell.exe"
  $ps.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'app.ps1')`" -Action daily -Count $count -NoOpen"
  $ps.UseShellExecute = $false
  $ps.CreateNoWindow = $true
  $ps.RedirectStandardOutput = $true
  $ps.RedirectStandardError = $true
  $script:dailyProc = New-Object System.Diagnostics.Process
  $script:dailyProc.StartInfo = $ps
  $script:dailyProc.Start() | Out-Null
})

$btnOpenSite.Add_Click({ Start-Process $Config.site })
$btnAdmin.Add_Click({ Start-Process "$($Config.site)/admin" })
$btnOpenDaily.Add_Click({ Start-Process "$($Config.site)/daily" })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
  Update-Status
  Update-Stats
  if ($script:dailyProc -and -not $script:dailyProc.HasExited) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $err = $script:dailyProc.StandardError.ReadToEnd()
    if ($err) { foreach ($line in ($err -split "`r?`n")) { if ($line.Trim()) { Write-Log $line $WARN } } }
  } elseif ($script:dailyProc -and $script:dailyProc.HasExited -and $script:dailyRunning) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $script:dailyRunning = $false
    $btnDaily.Enabled = $true
    $btnDaily.Text = "生成日报"
    if ($script:dailyProc.ExitCode -eq 0) { Write-Log "日报已生成，点“打开日报”查看。" $OK } else { Write-Log "日报生成失败，退出码 $($script:dailyProc.ExitCode)。" $WARN }
    Update-Stats
  }
})
$timer.Start()

$form.Add_Shown({
  Write-Log "欢迎使用环球热点本地控制台。" $ACCENT
  Write-Log "1) 填接口地址、模型名、API Key，点「保存并校验 Key」；" $MUTED
  Write-Log "2) 点「启动站点」，浏览器会打开 $($Config.site)；" $MUTED
  Write-Log "3) 点「生成日报」，按左侧条数抓取并处理，完成后点「打开日报」。" $MUTED
  Update-Status
  Update-Stats
})

$form.Add_FormClosing({
  $timer.Stop()
})

$form.CreateControl()
$names = $form.Controls | ForEach-Object { # 环球热点 · 本地控制台：一个窗口管完「填 Key → 启动 → 生成日报 → 看花费」。
# 由 GlobalPulse.cmd 启动；所有平台逻辑在 local/lib.ps1，日报流水线在 local/daily.ts。
# 本文件必须带 UTF-8 BOM。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot "lib.ps1")

[System.Windows.Forms.Application]::EnableVisualStyles()

$INK = [System.Drawing.ColorTranslator]::FromHtml("#E8EEF1")
$MUTED = [System.Drawing.ColorTranslator]::FromHtml("#8FA3AD")
$BG = [System.Drawing.ColorTranslator]::FromHtml("#13191C")
$CARD = [System.Drawing.ColorTranslator]::FromHtml("#1A2226")
$LOG_BG = [System.Drawing.ColorTranslator]::FromHtml("#0E1417")
$ACCENT = [System.Drawing.ColorTranslator]::FromHtml("#2CE2E8")
$OK = [System.Drawing.ColorTranslator]::FromHtml("#5BD98A")
$OFF = [System.Drawing.ColorTranslator]::FromHtml("#5C6B72")
$WARN = [System.Drawing.ColorTranslator]::FromHtml("#E8B85B")

$form = New-Object System.Windows.Forms.Form
$form.Text = "环球热点 · 本地控制台"
$form.Size = New-Object System.Drawing.Size(1060, 760)
$form.MinimumSize = New-Object System.Drawing.Size(900, 640)
$form.BackColor = $BG
$form.ForeColor = $INK
$form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$form.StartPosition = "CenterScreen"

function New-Label($text, $size = 9, $color = $null, $bold = $false) {
  $l = New-Object System.Windows.Forms.Label
  $l.Text = $text
  $l.AutoSize = $true
  $l.ForeColor = if ($color) { $color } else { $INK }
  $l.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
  return $l
}

function New-Button($text, $x, $y, $w, $h, $accent = $false) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.Location = New-Object System.Drawing.Point($x, $y)
  $b.Size = New-Object System.Drawing.Size($w, $h)
  $b.FlatStyle = "Flat"
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.BorderColor = if ($accent) { $ACCENT } else { [System.Drawing.ColorTranslator]::FromHtml("#2C3A40") }
  $b.BackColor = if ($accent) { $ACCENT } else { $CARD }
  $b.ForeColor = if ($accent) { $BG } else { $INK }
  $b.Cursor = "Hand"
  return $b
}

function New-Input($y, $value = "", $password = $false) {
  $t = New-Object System.Windows.Forms.TextBox
  $t.Location = New-Object System.Drawing.Point(20, $y)
  $t.Size = New-Object System.Drawing.Size(280, 26)
  $t.BackColor = $LOG_BG
  $t.ForeColor = $INK
  $t.BorderStyle = "FixedSingle"
  $t.Text = $value
  if ($password) { $t.UseSystemPasswordChar = $true }
  return $t
}

# ── 顶部 ─────────────────────────────────────────────────────────────
$title = New-Label "环球热点" 20 $INK $true
$title.Location = New-Object System.Drawing.Point(24, 18)
$form.Controls.Add($title)
$subtitle = New-Label "全球新闻热点报告 · 本地控制台" 9.5 $MUTED
$subtitle.Location = New-Object System.Drawing.Point(26, 54)
$form.Controls.Add($subtitle)

$statusDb = New-Label "● 数据库" 10 $OFF
$statusDb.Location = New-Object System.Drawing.Point(700, 26)
$form.Controls.Add($statusDb)
$statusApi = New-Label "● 接口" 10 $OFF
$statusApi.Location = New-Object System.Drawing.Point(800, 26)
$form.Controls.Add($statusApi)
$statusWeb = New-Label "● 网页" 10 $OFF
$statusWeb.Location = New-Object System.Drawing.Point(890, 26)
$form.Controls.Add($statusWeb)

# ── 左侧设置卡片 ──────────────────────────────────────────────────────
$card = New-Object System.Windows.Forms.Panel
$card.Location = New-Object System.Drawing.Point(24, 92)
$card.Size = New-Object System.Drawing.Size(320, 520)
$card.BackColor = $CARD
$form.Controls.Add($card)

$cardTitle = New-Label "模型接口" 11 $INK $true
$cardTitle.Location = New-Object System.Drawing.Point(20, 16)
$card.Controls.Add($cardTitle)
$cardHint = New-Label "任意 OpenAI 兼容接口；不用下载模型" 8.5 $MUTED
$cardHint.Location = New-Object System.Drawing.Point(20, 42)
$card.Controls.Add($cardHint)

$env0 = Read-EnvMap
$lblBase = New-Label "接口地址" 8.5 $MUTED
$lblBase.Location = New-Object System.Drawing.Point(20, 72)
$card.Controls.Add($lblBase)
$inBase = New-Input 92 $env0["LLM_BASE_URL"]
$card.Controls.Add($inBase)

$lblModel = New-Label "模型名" 8.5 $MUTED
$lblModel.Location = New-Object System.Drawing.Point(20, 128)
$card.Controls.Add($lblModel)
$inModel = New-Input 148 $env0["LLM_MODEL"]
$card.Controls.Add($inModel)

$lblKey = New-Label "API Key" 8.5 $MUTED
$lblKey.Location = New-Object System.Drawing.Point(20, 184)
$card.Controls.Add($lblKey)
$inKey = New-Input 204 "" $true
$card.Controls.Add($inKey)
$keyHint = New-Label $(if ($env0["LLM_API_KEY"]) { "已保存（留空则保持不变）" } else { "第一次使用请在这里填入" }) 8 $MUTED
$keyHint.Location = New-Object System.Drawing.Point(20, 232)
$card.Controls.Add($keyHint)

$lblCount = New-Label "每次处理条数" 8.5 $MUTED
$lblCount.Location = New-Object System.Drawing.Point(20, 262)
$card.Controls.Add($lblCount)
$inCount = New-Object System.Windows.Forms.NumericUpDown
$inCount.Location = New-Object System.Drawing.Point(20, 282)
$inCount.Size = New-Object System.Drawing.Size(110, 26)
$inCount.Minimum = 1
$inCount.Maximum = 500
$inCount.Value = [int]$Config.papersPerRun
$inCount.BackColor = $LOG_BG
$inCount.ForeColor = $INK
$inCount.BorderStyle = "FixedSingle"
$card.Controls.Add($inCount)
$countHint = New-Label "每条约 5 次模型调用" 8 $MUTED
$countHint.Location = New-Object System.Drawing.Point(140, 286)
$card.Controls.Add($countHint)

$btnSave = New-Button "保存并校验 Key" 20 330 280 34 $true
$card.Controls.Add($btnSave)
$btnStart = New-Button "启动站点" 20 376 134 34
$card.Controls.Add($btnStart)
$btnStop = New-Button "停止站点" 166 376 134 34
$card.Controls.Add($btnStop)

$sourceInfo = New-Label "信源 $($Config.sources.Count) 个 · 每次 $($Config.papersPerRun) 条" 8.5 $MUTED
$sourceInfo.Location = New-Object System.Drawing.Point(20, 428)
$card.Controls.Add($sourceInfo)
$where = New-Label "日报 08:00 出刊 · 数据只留在本机" 8.5 $MUTED
$where.Location = New-Object System.Drawing.Point(20, 452)
$card.Controls.Add($where)

# ── 右侧日志 ─────────────────────────────────────────────────────────
$logTitle = New-Label "运行日志" 11 $INK $true
$logTitle.Location = New-Object System.Drawing.Point(368, 96)
$form.Controls.Add($logTitle)

$log = New-Object System.Windows.Forms.RichTextBox
$log.Location = New-Object System.Drawing.Point(368, 124)
$log.Size = New-Object System.Drawing.Size(660, 448)
$log.BackColor = $LOG_BG
$log.ForeColor = $INK
$log.BorderStyle = "None"
$log.ReadOnly = $true
$log.WordWrap = $false
$log.Font = New-Object System.Drawing.Font("Consolas", 9)
$log.DetectUrls = $false
$form.Controls.Add($log)

function Write-Log([string]$text, $color = $null) {
  $log.SelectionStart = $log.TextLength
  $log.SelectionColor = if ($color) { $color } else { $INK }
  $log.AppendText("$text`r`n")
  $log.SelectionStart = $log.TextLength
  $log.ScrollToCaret()
  [System.Windows.Forms.Application]::DoEvents()
}

# ── 底部 ─────────────────────────────────────────────────────────────
$statsLabel = New-Label "文章 — · 精选 — · 事件 — · 日报 —" 9 $MUTED
$statsLabel.Location = New-Object System.Drawing.Point(24, 636)
$form.Controls.Add($statsLabel)
$costLabel = New-Label "模型调用 — 次 · — tokens" 9 $MUTED
$costLabel.Location = New-Object System.Drawing.Point(24, 662)
$form.Controls.Add($costLabel)

$btnDaily = New-Button "生成日报" 640 640 120 38 $true
$form.Controls.Add($btnDaily)
$btnOpenDaily = New-Button "打开日报" 768 640 110 38
$form.Controls.Add($btnOpenDaily)
$btnOpenSite = New-Button "打开网站" 886 640 110 38
$form.Controls.Add($btnOpenSite)
$btnAdmin = New-Button "后台" 747 592 110 34
$form.Controls.Add($btnAdmin)

function Update-Status {
  $db = Test-Port $Config.postgres.port
  $api = Test-Port $Config.apiPort
  $web = Test-Port $Config.webPort
  $statusDb.ForeColor = if ($db) { $OK } else { $OFF }
  $statusApi.ForeColor = if ($api) { $OK } else { $OFF }
  $statusWeb.ForeColor = if ($web) { $OK } else { $OFF }
  $btnStart.Enabled = -not ($api -and $web)
  $btnStop.Enabled = $api -or $web
}

function Update-Stats {
  try {
    $s = Get-Stats
    $statsLabel.Text = "文章 $($s.articles) · 精选 $($s.selected) · 事件 $($s.stories) · 日报 $($s.reports)"
    $costLabel.Text = "模型调用 $($s.calls) 次 · $([int]$s.tokens | '{0:N0}' -f $_) tokens"
  } catch {
    $statsLabel.Text = "文章 — · 精选 — · 事件 — · 日报 —"
  }
}

# ── 行为 ─────────────────────────────────────────────────────────────
$btnSave.Add_Click({
  try {
    $baseUrl = $inBase.Text.Trim()
    $model = $inModel.Text.Trim()
    $key = $inKey.Text.Trim()
    if (-not $baseUrl) { throw "请填接口地址，例如 https://dashscope.aliyuncs.com/compatible-mode/v1" }
    if (-not $model) { throw "请填模型名，例如 qwen3.8-flash" }
    $existing = (Read-EnvMap)["LLM_API_KEY"]
    if (-not $key -and -not $existing) { throw "请填 API Key" }
    $values = @{ LLM_BASE_URL = $baseUrl; LLM_MODEL = $model }
    if ($key) { $values["LLM_API_KEY"] = $key }
    Write-Log "校验模型接口…" $MUTED
    Test-ModelKey $baseUrl $(if ($key) { $key } else { $existing })
    Write-EnvMap $values
    $inKey.Clear()
    $keyHint.Text = "已保存（留空则保持不变）"
    Write-Log "Key 可用，已写入 .env。重启站点后生效。" $OK
  } catch {
    Write-Log "保存失败：$($_.Exception.Message)" $WARN
  }
})

$btnStart.Add_Click({
  try {
    Write-Log "启动站点…" $MUTED
    Start-Site -log { param($m) Write-Log $m $MUTED }
    Write-Log "站点已启动：$($Config.site)" $OK
    Start-Process $Config.site
    Update-Status
  } catch {
    Write-Log "启动失败：$($_.Exception.Message)" $WARN
  }
})

$btnStop.Add_Click({
  Stop-ApiWeb
  Write-Log "已停止接口与网页（数据库保持运行）" $MUTED
  Update-Status
})

$script:dailyRunning = $false
$btnDaily.Add_Click({
  if ($script:dailyRunning) { return }
  $script:dailyRunning = $true
  $btnDaily.Enabled = $false
  $btnDaily.Text = "生成中…"
  $count = [int]$inCount.Value
  Write-Log "开始生成日报：最多 $count 条" $MUTED
  $ps = New-Object System.Diagnostics.ProcessStartInfo
  $ps.FileName = "powershell.exe"
  $ps.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'app.ps1')`" -Action daily -Count $count -NoOpen"
  $ps.UseShellExecute = $false
  $ps.CreateNoWindow = $true
  $ps.RedirectStandardOutput = $true
  $ps.RedirectStandardError = $true
  $script:dailyProc = New-Object System.Diagnostics.Process
  $script:dailyProc.StartInfo = $ps
  $script:dailyProc.Start() | Out-Null
})

$btnOpenSite.Add_Click({ Start-Process $Config.site })
$btnAdmin.Add_Click({ Start-Process "$($Config.site)/admin" })
$btnOpenDaily.Add_Click({ Start-Process "$($Config.site)/daily" })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
  Update-Status
  Update-Stats
  if ($script:dailyProc -and -not $script:dailyProc.HasExited) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $err = $script:dailyProc.StandardError.ReadToEnd()
    if ($err) { foreach ($line in ($err -split "`r?`n")) { if ($line.Trim()) { Write-Log $line $WARN } } }
  } elseif ($script:dailyProc -and $script:dailyProc.HasExited -and $script:dailyRunning) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $script:dailyRunning = $false
    $btnDaily.Enabled = $true
    $btnDaily.Text = "生成日报"
    if ($script:dailyProc.ExitCode -eq 0) { Write-Log "日报已生成，点“打开日报”查看。" $OK } else { Write-Log "日报生成失败，退出码 $($script:dailyProc.ExitCode)。" $WARN }
    Update-Stats
  }
})
$timer.Start()

$form.Add_Shown({
  Write-Log "欢迎使用环球热点本地控制台。" $ACCENT
  Write-Log "1) 填接口地址、模型名、API Key，点「保存并校验 Key」；" $MUTED
  Write-Log "2) 点「启动站点」，浏览器会打开 $($Config.site)；" $MUTED
  Write-Log "3) 点「生成日报」，按左侧条数抓取并处理，完成后点「打开日报」。" $MUTED
  Update-Status
  Update-Stats
})

$form.Add_FormClosing({
  $timer.Stop()
})

[void]$form.ShowDialog().GetType().Name + ":" + ($(if (# 环球热点 · 本地控制台：一个窗口管完「填 Key → 启动 → 生成日报 → 看花费」。
# 由 GlobalPulse.cmd 启动；所有平台逻辑在 local/lib.ps1，日报流水线在 local/daily.ts。
# 本文件必须带 UTF-8 BOM。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot "lib.ps1")

[System.Windows.Forms.Application]::EnableVisualStyles()

$INK = [System.Drawing.ColorTranslator]::FromHtml("#E8EEF1")
$MUTED = [System.Drawing.ColorTranslator]::FromHtml("#8FA3AD")
$BG = [System.Drawing.ColorTranslator]::FromHtml("#13191C")
$CARD = [System.Drawing.ColorTranslator]::FromHtml("#1A2226")
$LOG_BG = [System.Drawing.ColorTranslator]::FromHtml("#0E1417")
$ACCENT = [System.Drawing.ColorTranslator]::FromHtml("#2CE2E8")
$OK = [System.Drawing.ColorTranslator]::FromHtml("#5BD98A")
$OFF = [System.Drawing.ColorTranslator]::FromHtml("#5C6B72")
$WARN = [System.Drawing.ColorTranslator]::FromHtml("#E8B85B")

$form = New-Object System.Windows.Forms.Form
$form.Text = "环球热点 · 本地控制台"
$form.Size = New-Object System.Drawing.Size(1060, 760)
$form.MinimumSize = New-Object System.Drawing.Size(900, 640)
$form.BackColor = $BG
$form.ForeColor = $INK
$form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$form.StartPosition = "CenterScreen"

function New-Label($text, $size = 9, $color = $null, $bold = $false) {
  $l = New-Object System.Windows.Forms.Label
  $l.Text = $text
  $l.AutoSize = $true
  $l.ForeColor = if ($color) { $color } else { $INK }
  $l.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
  return $l
}

function New-Button($text, $x, $y, $w, $h, $accent = $false) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.Location = New-Object System.Drawing.Point($x, $y)
  $b.Size = New-Object System.Drawing.Size($w, $h)
  $b.FlatStyle = "Flat"
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.BorderColor = if ($accent) { $ACCENT } else { [System.Drawing.ColorTranslator]::FromHtml("#2C3A40") }
  $b.BackColor = if ($accent) { $ACCENT } else { $CARD }
  $b.ForeColor = if ($accent) { $BG } else { $INK }
  $b.Cursor = "Hand"
  return $b
}

function New-Input($y, $value = "", $password = $false) {
  $t = New-Object System.Windows.Forms.TextBox
  $t.Location = New-Object System.Drawing.Point(20, $y)
  $t.Size = New-Object System.Drawing.Size(280, 26)
  $t.BackColor = $LOG_BG
  $t.ForeColor = $INK
  $t.BorderStyle = "FixedSingle"
  $t.Text = $value
  if ($password) { $t.UseSystemPasswordChar = $true }
  return $t
}

# ── 顶部 ─────────────────────────────────────────────────────────────
$title = New-Label "环球热点" 20 $INK $true
$title.Location = New-Object System.Drawing.Point(24, 18)
$form.Controls.Add($title)
$subtitle = New-Label "全球新闻热点报告 · 本地控制台" 9.5 $MUTED
$subtitle.Location = New-Object System.Drawing.Point(26, 54)
$form.Controls.Add($subtitle)

$statusDb = New-Label "● 数据库" 10 $OFF
$statusDb.Location = New-Object System.Drawing.Point(700, 26)
$form.Controls.Add($statusDb)
$statusApi = New-Label "● 接口" 10 $OFF
$statusApi.Location = New-Object System.Drawing.Point(800, 26)
$form.Controls.Add($statusApi)
$statusWeb = New-Label "● 网页" 10 $OFF
$statusWeb.Location = New-Object System.Drawing.Point(890, 26)
$form.Controls.Add($statusWeb)

# ── 左侧设置卡片 ──────────────────────────────────────────────────────
$card = New-Object System.Windows.Forms.Panel
$card.Location = New-Object System.Drawing.Point(24, 92)
$card.Size = New-Object System.Drawing.Size(320, 520)
$card.BackColor = $CARD
$form.Controls.Add($card)

$cardTitle = New-Label "模型接口" 11 $INK $true
$cardTitle.Location = New-Object System.Drawing.Point(20, 16)
$card.Controls.Add($cardTitle)
$cardHint = New-Label "任意 OpenAI 兼容接口；不用下载模型" 8.5 $MUTED
$cardHint.Location = New-Object System.Drawing.Point(20, 42)
$card.Controls.Add($cardHint)

$env0 = Read-EnvMap
$lblBase = New-Label "接口地址" 8.5 $MUTED
$lblBase.Location = New-Object System.Drawing.Point(20, 72)
$card.Controls.Add($lblBase)
$inBase = New-Input 92 $env0["LLM_BASE_URL"]
$card.Controls.Add($inBase)

$lblModel = New-Label "模型名" 8.5 $MUTED
$lblModel.Location = New-Object System.Drawing.Point(20, 128)
$card.Controls.Add($lblModel)
$inModel = New-Input 148 $env0["LLM_MODEL"]
$card.Controls.Add($inModel)

$lblKey = New-Label "API Key" 8.5 $MUTED
$lblKey.Location = New-Object System.Drawing.Point(20, 184)
$card.Controls.Add($lblKey)
$inKey = New-Input 204 "" $true
$card.Controls.Add($inKey)
$keyHint = New-Label $(if ($env0["LLM_API_KEY"]) { "已保存（留空则保持不变）" } else { "第一次使用请在这里填入" }) 8 $MUTED
$keyHint.Location = New-Object System.Drawing.Point(20, 232)
$card.Controls.Add($keyHint)

$lblCount = New-Label "每次处理条数" 8.5 $MUTED
$lblCount.Location = New-Object System.Drawing.Point(20, 262)
$card.Controls.Add($lblCount)
$inCount = New-Object System.Windows.Forms.NumericUpDown
$inCount.Location = New-Object System.Drawing.Point(20, 282)
$inCount.Size = New-Object System.Drawing.Size(110, 26)
$inCount.Minimum = 1
$inCount.Maximum = 500
$inCount.Value = [int]$Config.papersPerRun
$inCount.BackColor = $LOG_BG
$inCount.ForeColor = $INK
$inCount.BorderStyle = "FixedSingle"
$card.Controls.Add($inCount)
$countHint = New-Label "每条约 5 次模型调用" 8 $MUTED
$countHint.Location = New-Object System.Drawing.Point(140, 286)
$card.Controls.Add($countHint)

$btnSave = New-Button "保存并校验 Key" 20 330 280 34 $true
$card.Controls.Add($btnSave)
$btnStart = New-Button "启动站点" 20 376 134 34
$card.Controls.Add($btnStart)
$btnStop = New-Button "停止站点" 166 376 134 34
$card.Controls.Add($btnStop)

$sourceInfo = New-Label "信源 $($Config.sources.Count) 个 · 每次 $($Config.papersPerRun) 条" 8.5 $MUTED
$sourceInfo.Location = New-Object System.Drawing.Point(20, 428)
$card.Controls.Add($sourceInfo)
$where = New-Label "日报 08:00 出刊 · 数据只留在本机" 8.5 $MUTED
$where.Location = New-Object System.Drawing.Point(20, 452)
$card.Controls.Add($where)

# ── 右侧日志 ─────────────────────────────────────────────────────────
$logTitle = New-Label "运行日志" 11 $INK $true
$logTitle.Location = New-Object System.Drawing.Point(368, 96)
$form.Controls.Add($logTitle)

$log = New-Object System.Windows.Forms.RichTextBox
$log.Location = New-Object System.Drawing.Point(368, 124)
$log.Size = New-Object System.Drawing.Size(660, 448)
$log.BackColor = $LOG_BG
$log.ForeColor = $INK
$log.BorderStyle = "None"
$log.ReadOnly = $true
$log.WordWrap = $false
$log.Font = New-Object System.Drawing.Font("Consolas", 9)
$log.DetectUrls = $false
$form.Controls.Add($log)

function Write-Log([string]$text, $color = $null) {
  $log.SelectionStart = $log.TextLength
  $log.SelectionColor = if ($color) { $color } else { $INK }
  $log.AppendText("$text`r`n")
  $log.SelectionStart = $log.TextLength
  $log.ScrollToCaret()
  [System.Windows.Forms.Application]::DoEvents()
}

# ── 底部 ─────────────────────────────────────────────────────────────
$statsLabel = New-Label "文章 — · 精选 — · 事件 — · 日报 —" 9 $MUTED
$statsLabel.Location = New-Object System.Drawing.Point(24, 636)
$form.Controls.Add($statsLabel)
$costLabel = New-Label "模型调用 — 次 · — tokens" 9 $MUTED
$costLabel.Location = New-Object System.Drawing.Point(24, 662)
$form.Controls.Add($costLabel)

$btnDaily = New-Button "生成日报" 640 640 120 38 $true
$form.Controls.Add($btnDaily)
$btnOpenDaily = New-Button "打开日报" 768 640 110 38
$form.Controls.Add($btnOpenDaily)
$btnOpenSite = New-Button "打开网站" 886 640 110 38
$form.Controls.Add($btnOpenSite)
$btnAdmin = New-Button "后台" 747 592 110 34
$form.Controls.Add($btnAdmin)

function Update-Status {
  $db = Test-Port $Config.postgres.port
  $api = Test-Port $Config.apiPort
  $web = Test-Port $Config.webPort
  $statusDb.ForeColor = if ($db) { $OK } else { $OFF }
  $statusApi.ForeColor = if ($api) { $OK } else { $OFF }
  $statusWeb.ForeColor = if ($web) { $OK } else { $OFF }
  $btnStart.Enabled = -not ($api -and $web)
  $btnStop.Enabled = $api -or $web
}

function Update-Stats {
  try {
    $s = Get-Stats
    $statsLabel.Text = "文章 $($s.articles) · 精选 $($s.selected) · 事件 $($s.stories) · 日报 $($s.reports)"
    $costLabel.Text = "模型调用 $($s.calls) 次 · $([int]$s.tokens | '{0:N0}' -f $_) tokens"
  } catch {
    $statsLabel.Text = "文章 — · 精选 — · 事件 — · 日报 —"
  }
}

# ── 行为 ─────────────────────────────────────────────────────────────
$btnSave.Add_Click({
  try {
    $baseUrl = $inBase.Text.Trim()
    $model = $inModel.Text.Trim()
    $key = $inKey.Text.Trim()
    if (-not $baseUrl) { throw "请填接口地址，例如 https://dashscope.aliyuncs.com/compatible-mode/v1" }
    if (-not $model) { throw "请填模型名，例如 qwen3.8-flash" }
    $existing = (Read-EnvMap)["LLM_API_KEY"]
    if (-not $key -and -not $existing) { throw "请填 API Key" }
    $values = @{ LLM_BASE_URL = $baseUrl; LLM_MODEL = $model }
    if ($key) { $values["LLM_API_KEY"] = $key }
    Write-Log "校验模型接口…" $MUTED
    Test-ModelKey $baseUrl $(if ($key) { $key } else { $existing })
    Write-EnvMap $values
    $inKey.Clear()
    $keyHint.Text = "已保存（留空则保持不变）"
    Write-Log "Key 可用，已写入 .env。重启站点后生效。" $OK
  } catch {
    Write-Log "保存失败：$($_.Exception.Message)" $WARN
  }
})

$btnStart.Add_Click({
  try {
    Write-Log "启动站点…" $MUTED
    Start-Site -log { param($m) Write-Log $m $MUTED }
    Write-Log "站点已启动：$($Config.site)" $OK
    Start-Process $Config.site
    Update-Status
  } catch {
    Write-Log "启动失败：$($_.Exception.Message)" $WARN
  }
})

$btnStop.Add_Click({
  Stop-ApiWeb
  Write-Log "已停止接口与网页（数据库保持运行）" $MUTED
  Update-Status
})

$script:dailyRunning = $false
$btnDaily.Add_Click({
  if ($script:dailyRunning) { return }
  $script:dailyRunning = $true
  $btnDaily.Enabled = $false
  $btnDaily.Text = "生成中…"
  $count = [int]$inCount.Value
  Write-Log "开始生成日报：最多 $count 条" $MUTED
  $ps = New-Object System.Diagnostics.ProcessStartInfo
  $ps.FileName = "powershell.exe"
  $ps.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'app.ps1')`" -Action daily -Count $count -NoOpen"
  $ps.UseShellExecute = $false
  $ps.CreateNoWindow = $true
  $ps.RedirectStandardOutput = $true
  $ps.RedirectStandardError = $true
  $script:dailyProc = New-Object System.Diagnostics.Process
  $script:dailyProc.StartInfo = $ps
  $script:dailyProc.Start() | Out-Null
})

$btnOpenSite.Add_Click({ Start-Process $Config.site })
$btnAdmin.Add_Click({ Start-Process "$($Config.site)/admin" })
$btnOpenDaily.Add_Click({ Start-Process "$($Config.site)/daily" })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
  Update-Status
  Update-Stats
  if ($script:dailyProc -and -not $script:dailyProc.HasExited) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $err = $script:dailyProc.StandardError.ReadToEnd()
    if ($err) { foreach ($line in ($err -split "`r?`n")) { if ($line.Trim()) { Write-Log $line $WARN } } }
  } elseif ($script:dailyProc -and $script:dailyProc.HasExited -and $script:dailyRunning) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $script:dailyRunning = $false
    $btnDaily.Enabled = $true
    $btnDaily.Text = "生成日报"
    if ($script:dailyProc.ExitCode -eq 0) { Write-Log "日报已生成，点“打开日报”查看。" $OK } else { Write-Log "日报生成失败，退出码 $($script:dailyProc.ExitCode)。" $WARN }
    Update-Stats
  }
})
$timer.Start()

$form.Add_Shown({
  Write-Log "欢迎使用环球热点本地控制台。" $ACCENT
  Write-Log "1) 填接口地址、模型名、API Key，点「保存并校验 Key」；" $MUTED
  Write-Log "2) 点「启动站点」，浏览器会打开 $($Config.site)；" $MUTED
  Write-Log "3) 点「生成日报」，按左侧条数抓取并处理，完成后点「打开日报」。" $MUTED
  Update-Status
  Update-Stats
})

$form.Add_FormClosing({
  $timer.Stop()
})

[void]$form.ShowDialog().Text) { # 环球热点 · 本地控制台：一个窗口管完「填 Key → 启动 → 生成日报 → 看花费」。
# 由 GlobalPulse.cmd 启动；所有平台逻辑在 local/lib.ps1，日报流水线在 local/daily.ts。
# 本文件必须带 UTF-8 BOM。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot "lib.ps1")

[System.Windows.Forms.Application]::EnableVisualStyles()

$INK = [System.Drawing.ColorTranslator]::FromHtml("#E8EEF1")
$MUTED = [System.Drawing.ColorTranslator]::FromHtml("#8FA3AD")
$BG = [System.Drawing.ColorTranslator]::FromHtml("#13191C")
$CARD = [System.Drawing.ColorTranslator]::FromHtml("#1A2226")
$LOG_BG = [System.Drawing.ColorTranslator]::FromHtml("#0E1417")
$ACCENT = [System.Drawing.ColorTranslator]::FromHtml("#2CE2E8")
$OK = [System.Drawing.ColorTranslator]::FromHtml("#5BD98A")
$OFF = [System.Drawing.ColorTranslator]::FromHtml("#5C6B72")
$WARN = [System.Drawing.ColorTranslator]::FromHtml("#E8B85B")

$form = New-Object System.Windows.Forms.Form
$form.Text = "环球热点 · 本地控制台"
$form.Size = New-Object System.Drawing.Size(1060, 760)
$form.MinimumSize = New-Object System.Drawing.Size(900, 640)
$form.BackColor = $BG
$form.ForeColor = $INK
$form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$form.StartPosition = "CenterScreen"

function New-Label($text, $size = 9, $color = $null, $bold = $false) {
  $l = New-Object System.Windows.Forms.Label
  $l.Text = $text
  $l.AutoSize = $true
  $l.ForeColor = if ($color) { $color } else { $INK }
  $l.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
  return $l
}

function New-Button($text, $x, $y, $w, $h, $accent = $false) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.Location = New-Object System.Drawing.Point($x, $y)
  $b.Size = New-Object System.Drawing.Size($w, $h)
  $b.FlatStyle = "Flat"
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.BorderColor = if ($accent) { $ACCENT } else { [System.Drawing.ColorTranslator]::FromHtml("#2C3A40") }
  $b.BackColor = if ($accent) { $ACCENT } else { $CARD }
  $b.ForeColor = if ($accent) { $BG } else { $INK }
  $b.Cursor = "Hand"
  return $b
}

function New-Input($y, $value = "", $password = $false) {
  $t = New-Object System.Windows.Forms.TextBox
  $t.Location = New-Object System.Drawing.Point(20, $y)
  $t.Size = New-Object System.Drawing.Size(280, 26)
  $t.BackColor = $LOG_BG
  $t.ForeColor = $INK
  $t.BorderStyle = "FixedSingle"
  $t.Text = $value
  if ($password) { $t.UseSystemPasswordChar = $true }
  return $t
}

# ── 顶部 ─────────────────────────────────────────────────────────────
$title = New-Label "环球热点" 20 $INK $true
$title.Location = New-Object System.Drawing.Point(24, 18)
$form.Controls.Add($title)
$subtitle = New-Label "全球新闻热点报告 · 本地控制台" 9.5 $MUTED
$subtitle.Location = New-Object System.Drawing.Point(26, 54)
$form.Controls.Add($subtitle)

$statusDb = New-Label "● 数据库" 10 $OFF
$statusDb.Location = New-Object System.Drawing.Point(700, 26)
$form.Controls.Add($statusDb)
$statusApi = New-Label "● 接口" 10 $OFF
$statusApi.Location = New-Object System.Drawing.Point(800, 26)
$form.Controls.Add($statusApi)
$statusWeb = New-Label "● 网页" 10 $OFF
$statusWeb.Location = New-Object System.Drawing.Point(890, 26)
$form.Controls.Add($statusWeb)

# ── 左侧设置卡片 ──────────────────────────────────────────────────────
$card = New-Object System.Windows.Forms.Panel
$card.Location = New-Object System.Drawing.Point(24, 92)
$card.Size = New-Object System.Drawing.Size(320, 520)
$card.BackColor = $CARD
$form.Controls.Add($card)

$cardTitle = New-Label "模型接口" 11 $INK $true
$cardTitle.Location = New-Object System.Drawing.Point(20, 16)
$card.Controls.Add($cardTitle)
$cardHint = New-Label "任意 OpenAI 兼容接口；不用下载模型" 8.5 $MUTED
$cardHint.Location = New-Object System.Drawing.Point(20, 42)
$card.Controls.Add($cardHint)

$env0 = Read-EnvMap
$lblBase = New-Label "接口地址" 8.5 $MUTED
$lblBase.Location = New-Object System.Drawing.Point(20, 72)
$card.Controls.Add($lblBase)
$inBase = New-Input 92 $env0["LLM_BASE_URL"]
$card.Controls.Add($inBase)

$lblModel = New-Label "模型名" 8.5 $MUTED
$lblModel.Location = New-Object System.Drawing.Point(20, 128)
$card.Controls.Add($lblModel)
$inModel = New-Input 148 $env0["LLM_MODEL"]
$card.Controls.Add($inModel)

$lblKey = New-Label "API Key" 8.5 $MUTED
$lblKey.Location = New-Object System.Drawing.Point(20, 184)
$card.Controls.Add($lblKey)
$inKey = New-Input 204 "" $true
$card.Controls.Add($inKey)
$keyHint = New-Label $(if ($env0["LLM_API_KEY"]) { "已保存（留空则保持不变）" } else { "第一次使用请在这里填入" }) 8 $MUTED
$keyHint.Location = New-Object System.Drawing.Point(20, 232)
$card.Controls.Add($keyHint)

$lblCount = New-Label "每次处理条数" 8.5 $MUTED
$lblCount.Location = New-Object System.Drawing.Point(20, 262)
$card.Controls.Add($lblCount)
$inCount = New-Object System.Windows.Forms.NumericUpDown
$inCount.Location = New-Object System.Drawing.Point(20, 282)
$inCount.Size = New-Object System.Drawing.Size(110, 26)
$inCount.Minimum = 1
$inCount.Maximum = 500
$inCount.Value = [int]$Config.papersPerRun
$inCount.BackColor = $LOG_BG
$inCount.ForeColor = $INK
$inCount.BorderStyle = "FixedSingle"
$card.Controls.Add($inCount)
$countHint = New-Label "每条约 5 次模型调用" 8 $MUTED
$countHint.Location = New-Object System.Drawing.Point(140, 286)
$card.Controls.Add($countHint)

$btnSave = New-Button "保存并校验 Key" 20 330 280 34 $true
$card.Controls.Add($btnSave)
$btnStart = New-Button "启动站点" 20 376 134 34
$card.Controls.Add($btnStart)
$btnStop = New-Button "停止站点" 166 376 134 34
$card.Controls.Add($btnStop)

$sourceInfo = New-Label "信源 $($Config.sources.Count) 个 · 每次 $($Config.papersPerRun) 条" 8.5 $MUTED
$sourceInfo.Location = New-Object System.Drawing.Point(20, 428)
$card.Controls.Add($sourceInfo)
$where = New-Label "日报 08:00 出刊 · 数据只留在本机" 8.5 $MUTED
$where.Location = New-Object System.Drawing.Point(20, 452)
$card.Controls.Add($where)

# ── 右侧日志 ─────────────────────────────────────────────────────────
$logTitle = New-Label "运行日志" 11 $INK $true
$logTitle.Location = New-Object System.Drawing.Point(368, 96)
$form.Controls.Add($logTitle)

$log = New-Object System.Windows.Forms.RichTextBox
$log.Location = New-Object System.Drawing.Point(368, 124)
$log.Size = New-Object System.Drawing.Size(660, 448)
$log.BackColor = $LOG_BG
$log.ForeColor = $INK
$log.BorderStyle = "None"
$log.ReadOnly = $true
$log.WordWrap = $false
$log.Font = New-Object System.Drawing.Font("Consolas", 9)
$log.DetectUrls = $false
$form.Controls.Add($log)

function Write-Log([string]$text, $color = $null) {
  $log.SelectionStart = $log.TextLength
  $log.SelectionColor = if ($color) { $color } else { $INK }
  $log.AppendText("$text`r`n")
  $log.SelectionStart = $log.TextLength
  $log.ScrollToCaret()
  [System.Windows.Forms.Application]::DoEvents()
}

# ── 底部 ─────────────────────────────────────────────────────────────
$statsLabel = New-Label "文章 — · 精选 — · 事件 — · 日报 —" 9 $MUTED
$statsLabel.Location = New-Object System.Drawing.Point(24, 636)
$form.Controls.Add($statsLabel)
$costLabel = New-Label "模型调用 — 次 · — tokens" 9 $MUTED
$costLabel.Location = New-Object System.Drawing.Point(24, 662)
$form.Controls.Add($costLabel)

$btnDaily = New-Button "生成日报" 640 640 120 38 $true
$form.Controls.Add($btnDaily)
$btnOpenDaily = New-Button "打开日报" 768 640 110 38
$form.Controls.Add($btnOpenDaily)
$btnOpenSite = New-Button "打开网站" 886 640 110 38
$form.Controls.Add($btnOpenSite)
$btnAdmin = New-Button "后台" 747 592 110 34
$form.Controls.Add($btnAdmin)

function Update-Status {
  $db = Test-Port $Config.postgres.port
  $api = Test-Port $Config.apiPort
  $web = Test-Port $Config.webPort
  $statusDb.ForeColor = if ($db) { $OK } else { $OFF }
  $statusApi.ForeColor = if ($api) { $OK } else { $OFF }
  $statusWeb.ForeColor = if ($web) { $OK } else { $OFF }
  $btnStart.Enabled = -not ($api -and $web)
  $btnStop.Enabled = $api -or $web
}

function Update-Stats {
  try {
    $s = Get-Stats
    $statsLabel.Text = "文章 $($s.articles) · 精选 $($s.selected) · 事件 $($s.stories) · 日报 $($s.reports)"
    $costLabel.Text = "模型调用 $($s.calls) 次 · $([int]$s.tokens | '{0:N0}' -f $_) tokens"
  } catch {
    $statsLabel.Text = "文章 — · 精选 — · 事件 — · 日报 —"
  }
}

# ── 行为 ─────────────────────────────────────────────────────────────
$btnSave.Add_Click({
  try {
    $baseUrl = $inBase.Text.Trim()
    $model = $inModel.Text.Trim()
    $key = $inKey.Text.Trim()
    if (-not $baseUrl) { throw "请填接口地址，例如 https://dashscope.aliyuncs.com/compatible-mode/v1" }
    if (-not $model) { throw "请填模型名，例如 qwen3.8-flash" }
    $existing = (Read-EnvMap)["LLM_API_KEY"]
    if (-not $key -and -not $existing) { throw "请填 API Key" }
    $values = @{ LLM_BASE_URL = $baseUrl; LLM_MODEL = $model }
    if ($key) { $values["LLM_API_KEY"] = $key }
    Write-Log "校验模型接口…" $MUTED
    Test-ModelKey $baseUrl $(if ($key) { $key } else { $existing })
    Write-EnvMap $values
    $inKey.Clear()
    $keyHint.Text = "已保存（留空则保持不变）"
    Write-Log "Key 可用，已写入 .env。重启站点后生效。" $OK
  } catch {
    Write-Log "保存失败：$($_.Exception.Message)" $WARN
  }
})

$btnStart.Add_Click({
  try {
    Write-Log "启动站点…" $MUTED
    Start-Site -log { param($m) Write-Log $m $MUTED }
    Write-Log "站点已启动：$($Config.site)" $OK
    Start-Process $Config.site
    Update-Status
  } catch {
    Write-Log "启动失败：$($_.Exception.Message)" $WARN
  }
})

$btnStop.Add_Click({
  Stop-ApiWeb
  Write-Log "已停止接口与网页（数据库保持运行）" $MUTED
  Update-Status
})

$script:dailyRunning = $false
$btnDaily.Add_Click({
  if ($script:dailyRunning) { return }
  $script:dailyRunning = $true
  $btnDaily.Enabled = $false
  $btnDaily.Text = "生成中…"
  $count = [int]$inCount.Value
  Write-Log "开始生成日报：最多 $count 条" $MUTED
  $ps = New-Object System.Diagnostics.ProcessStartInfo
  $ps.FileName = "powershell.exe"
  $ps.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'app.ps1')`" -Action daily -Count $count -NoOpen"
  $ps.UseShellExecute = $false
  $ps.CreateNoWindow = $true
  $ps.RedirectStandardOutput = $true
  $ps.RedirectStandardError = $true
  $script:dailyProc = New-Object System.Diagnostics.Process
  $script:dailyProc.StartInfo = $ps
  $script:dailyProc.Start() | Out-Null
})

$btnOpenSite.Add_Click({ Start-Process $Config.site })
$btnAdmin.Add_Click({ Start-Process "$($Config.site)/admin" })
$btnOpenDaily.Add_Click({ Start-Process "$($Config.site)/daily" })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
  Update-Status
  Update-Stats
  if ($script:dailyProc -and -not $script:dailyProc.HasExited) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $err = $script:dailyProc.StandardError.ReadToEnd()
    if ($err) { foreach ($line in ($err -split "`r?`n")) { if ($line.Trim()) { Write-Log $line $WARN } } }
  } elseif ($script:dailyProc -and $script:dailyProc.HasExited -and $script:dailyRunning) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $script:dailyRunning = $false
    $btnDaily.Enabled = $true
    $btnDaily.Text = "生成日报"
    if ($script:dailyProc.ExitCode -eq 0) { Write-Log "日报已生成，点“打开日报”查看。" $OK } else { Write-Log "日报生成失败，退出码 $($script:dailyProc.ExitCode)。" $WARN }
    Update-Stats
  }
})
$timer.Start()

$form.Add_Shown({
  Write-Log "欢迎使用环球热点本地控制台。" $ACCENT
  Write-Log "1) 填接口地址、模型名、API Key，点「保存并校验 Key」；" $MUTED
  Write-Log "2) 点「启动站点」，浏览器会打开 $($Config.site)；" $MUTED
  Write-Log "3) 点「生成日报」，按左侧条数抓取并处理，完成后点「打开日报」。" $MUTED
  Update-Status
  Update-Stats
})

$form.Add_FormClosing({
  $timer.Stop()
})

[void]$form.ShowDialog().Text } else { # 环球热点 · 本地控制台：一个窗口管完「填 Key → 启动 → 生成日报 → 看花费」。
# 由 GlobalPulse.cmd 启动；所有平台逻辑在 local/lib.ps1，日报流水线在 local/daily.ts。
# 本文件必须带 UTF-8 BOM。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot "lib.ps1")

[System.Windows.Forms.Application]::EnableVisualStyles()

$INK = [System.Drawing.ColorTranslator]::FromHtml("#E8EEF1")
$MUTED = [System.Drawing.ColorTranslator]::FromHtml("#8FA3AD")
$BG = [System.Drawing.ColorTranslator]::FromHtml("#13191C")
$CARD = [System.Drawing.ColorTranslator]::FromHtml("#1A2226")
$LOG_BG = [System.Drawing.ColorTranslator]::FromHtml("#0E1417")
$ACCENT = [System.Drawing.ColorTranslator]::FromHtml("#2CE2E8")
$OK = [System.Drawing.ColorTranslator]::FromHtml("#5BD98A")
$OFF = [System.Drawing.ColorTranslator]::FromHtml("#5C6B72")
$WARN = [System.Drawing.ColorTranslator]::FromHtml("#E8B85B")

$form = New-Object System.Windows.Forms.Form
$form.Text = "环球热点 · 本地控制台"
$form.Size = New-Object System.Drawing.Size(1060, 760)
$form.MinimumSize = New-Object System.Drawing.Size(900, 640)
$form.BackColor = $BG
$form.ForeColor = $INK
$form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$form.StartPosition = "CenterScreen"

function New-Label($text, $size = 9, $color = $null, $bold = $false) {
  $l = New-Object System.Windows.Forms.Label
  $l.Text = $text
  $l.AutoSize = $true
  $l.ForeColor = if ($color) { $color } else { $INK }
  $l.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", $size, $(if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
  return $l
}

function New-Button($text, $x, $y, $w, $h, $accent = $false) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $text
  $b.Location = New-Object System.Drawing.Point($x, $y)
  $b.Size = New-Object System.Drawing.Size($w, $h)
  $b.FlatStyle = "Flat"
  $b.FlatAppearance.BorderSize = 1
  $b.FlatAppearance.BorderColor = if ($accent) { $ACCENT } else { [System.Drawing.ColorTranslator]::FromHtml("#2C3A40") }
  $b.BackColor = if ($accent) { $ACCENT } else { $CARD }
  $b.ForeColor = if ($accent) { $BG } else { $INK }
  $b.Cursor = "Hand"
  return $b
}

function New-Input($y, $value = "", $password = $false) {
  $t = New-Object System.Windows.Forms.TextBox
  $t.Location = New-Object System.Drawing.Point(20, $y)
  $t.Size = New-Object System.Drawing.Size(280, 26)
  $t.BackColor = $LOG_BG
  $t.ForeColor = $INK
  $t.BorderStyle = "FixedSingle"
  $t.Text = $value
  if ($password) { $t.UseSystemPasswordChar = $true }
  return $t
}

# ── 顶部 ─────────────────────────────────────────────────────────────
$title = New-Label "环球热点" 20 $INK $true
$title.Location = New-Object System.Drawing.Point(24, 18)
$form.Controls.Add($title)
$subtitle = New-Label "全球新闻热点报告 · 本地控制台" 9.5 $MUTED
$subtitle.Location = New-Object System.Drawing.Point(26, 54)
$form.Controls.Add($subtitle)

$statusDb = New-Label "● 数据库" 10 $OFF
$statusDb.Location = New-Object System.Drawing.Point(700, 26)
$form.Controls.Add($statusDb)
$statusApi = New-Label "● 接口" 10 $OFF
$statusApi.Location = New-Object System.Drawing.Point(800, 26)
$form.Controls.Add($statusApi)
$statusWeb = New-Label "● 网页" 10 $OFF
$statusWeb.Location = New-Object System.Drawing.Point(890, 26)
$form.Controls.Add($statusWeb)

# ── 左侧设置卡片 ──────────────────────────────────────────────────────
$card = New-Object System.Windows.Forms.Panel
$card.Location = New-Object System.Drawing.Point(24, 92)
$card.Size = New-Object System.Drawing.Size(320, 520)
$card.BackColor = $CARD
$form.Controls.Add($card)

$cardTitle = New-Label "模型接口" 11 $INK $true
$cardTitle.Location = New-Object System.Drawing.Point(20, 16)
$card.Controls.Add($cardTitle)
$cardHint = New-Label "任意 OpenAI 兼容接口；不用下载模型" 8.5 $MUTED
$cardHint.Location = New-Object System.Drawing.Point(20, 42)
$card.Controls.Add($cardHint)

$env0 = Read-EnvMap
$lblBase = New-Label "接口地址" 8.5 $MUTED
$lblBase.Location = New-Object System.Drawing.Point(20, 72)
$card.Controls.Add($lblBase)
$inBase = New-Input 92 $env0["LLM_BASE_URL"]
$card.Controls.Add($inBase)

$lblModel = New-Label "模型名" 8.5 $MUTED
$lblModel.Location = New-Object System.Drawing.Point(20, 128)
$card.Controls.Add($lblModel)
$inModel = New-Input 148 $env0["LLM_MODEL"]
$card.Controls.Add($inModel)

$lblKey = New-Label "API Key" 8.5 $MUTED
$lblKey.Location = New-Object System.Drawing.Point(20, 184)
$card.Controls.Add($lblKey)
$inKey = New-Input 204 "" $true
$card.Controls.Add($inKey)
$keyHint = New-Label $(if ($env0["LLM_API_KEY"]) { "已保存（留空则保持不变）" } else { "第一次使用请在这里填入" }) 8 $MUTED
$keyHint.Location = New-Object System.Drawing.Point(20, 232)
$card.Controls.Add($keyHint)

$lblCount = New-Label "每次处理条数" 8.5 $MUTED
$lblCount.Location = New-Object System.Drawing.Point(20, 262)
$card.Controls.Add($lblCount)
$inCount = New-Object System.Windows.Forms.NumericUpDown
$inCount.Location = New-Object System.Drawing.Point(20, 282)
$inCount.Size = New-Object System.Drawing.Size(110, 26)
$inCount.Minimum = 1
$inCount.Maximum = 500
$inCount.Value = [int]$Config.papersPerRun
$inCount.BackColor = $LOG_BG
$inCount.ForeColor = $INK
$inCount.BorderStyle = "FixedSingle"
$card.Controls.Add($inCount)
$countHint = New-Label "每条约 5 次模型调用" 8 $MUTED
$countHint.Location = New-Object System.Drawing.Point(140, 286)
$card.Controls.Add($countHint)

$btnSave = New-Button "保存并校验 Key" 20 330 280 34 $true
$card.Controls.Add($btnSave)
$btnStart = New-Button "启动站点" 20 376 134 34
$card.Controls.Add($btnStart)
$btnStop = New-Button "停止站点" 166 376 134 34
$card.Controls.Add($btnStop)

$sourceInfo = New-Label "信源 $($Config.sources.Count) 个 · 每次 $($Config.papersPerRun) 条" 8.5 $MUTED
$sourceInfo.Location = New-Object System.Drawing.Point(20, 428)
$card.Controls.Add($sourceInfo)
$where = New-Label "日报 08:00 出刊 · 数据只留在本机" 8.5 $MUTED
$where.Location = New-Object System.Drawing.Point(20, 452)
$card.Controls.Add($where)

# ── 右侧日志 ─────────────────────────────────────────────────────────
$logTitle = New-Label "运行日志" 11 $INK $true
$logTitle.Location = New-Object System.Drawing.Point(368, 96)
$form.Controls.Add($logTitle)

$log = New-Object System.Windows.Forms.RichTextBox
$log.Location = New-Object System.Drawing.Point(368, 124)
$log.Size = New-Object System.Drawing.Size(660, 448)
$log.BackColor = $LOG_BG
$log.ForeColor = $INK
$log.BorderStyle = "None"
$log.ReadOnly = $true
$log.WordWrap = $false
$log.Font = New-Object System.Drawing.Font("Consolas", 9)
$log.DetectUrls = $false
$form.Controls.Add($log)

function Write-Log([string]$text, $color = $null) {
  $log.SelectionStart = $log.TextLength
  $log.SelectionColor = if ($color) { $color } else { $INK }
  $log.AppendText("$text`r`n")
  $log.SelectionStart = $log.TextLength
  $log.ScrollToCaret()
  [System.Windows.Forms.Application]::DoEvents()
}

# ── 底部 ─────────────────────────────────────────────────────────────
$statsLabel = New-Label "文章 — · 精选 — · 事件 — · 日报 —" 9 $MUTED
$statsLabel.Location = New-Object System.Drawing.Point(24, 636)
$form.Controls.Add($statsLabel)
$costLabel = New-Label "模型调用 — 次 · — tokens" 9 $MUTED
$costLabel.Location = New-Object System.Drawing.Point(24, 662)
$form.Controls.Add($costLabel)

$btnDaily = New-Button "生成日报" 640 640 120 38 $true
$form.Controls.Add($btnDaily)
$btnOpenDaily = New-Button "打开日报" 768 640 110 38
$form.Controls.Add($btnOpenDaily)
$btnOpenSite = New-Button "打开网站" 886 640 110 38
$form.Controls.Add($btnOpenSite)
$btnAdmin = New-Button "后台" 747 592 110 34
$form.Controls.Add($btnAdmin)

function Update-Status {
  $db = Test-Port $Config.postgres.port
  $api = Test-Port $Config.apiPort
  $web = Test-Port $Config.webPort
  $statusDb.ForeColor = if ($db) { $OK } else { $OFF }
  $statusApi.ForeColor = if ($api) { $OK } else { $OFF }
  $statusWeb.ForeColor = if ($web) { $OK } else { $OFF }
  $btnStart.Enabled = -not ($api -and $web)
  $btnStop.Enabled = $api -or $web
}

function Update-Stats {
  try {
    $s = Get-Stats
    $statsLabel.Text = "文章 $($s.articles) · 精选 $($s.selected) · 事件 $($s.stories) · 日报 $($s.reports)"
    $costLabel.Text = "模型调用 $($s.calls) 次 · $([int]$s.tokens | '{0:N0}' -f $_) tokens"
  } catch {
    $statsLabel.Text = "文章 — · 精选 — · 事件 — · 日报 —"
  }
}

# ── 行为 ─────────────────────────────────────────────────────────────
$btnSave.Add_Click({
  try {
    $baseUrl = $inBase.Text.Trim()
    $model = $inModel.Text.Trim()
    $key = $inKey.Text.Trim()
    if (-not $baseUrl) { throw "请填接口地址，例如 https://dashscope.aliyuncs.com/compatible-mode/v1" }
    if (-not $model) { throw "请填模型名，例如 qwen3.8-flash" }
    $existing = (Read-EnvMap)["LLM_API_KEY"]
    if (-not $key -and -not $existing) { throw "请填 API Key" }
    $values = @{ LLM_BASE_URL = $baseUrl; LLM_MODEL = $model }
    if ($key) { $values["LLM_API_KEY"] = $key }
    Write-Log "校验模型接口…" $MUTED
    Test-ModelKey $baseUrl $(if ($key) { $key } else { $existing })
    Write-EnvMap $values
    $inKey.Clear()
    $keyHint.Text = "已保存（留空则保持不变）"
    Write-Log "Key 可用，已写入 .env。重启站点后生效。" $OK
  } catch {
    Write-Log "保存失败：$($_.Exception.Message)" $WARN
  }
})

$btnStart.Add_Click({
  try {
    Write-Log "启动站点…" $MUTED
    Start-Site -log { param($m) Write-Log $m $MUTED }
    Write-Log "站点已启动：$($Config.site)" $OK
    Start-Process $Config.site
    Update-Status
  } catch {
    Write-Log "启动失败：$($_.Exception.Message)" $WARN
  }
})

$btnStop.Add_Click({
  Stop-ApiWeb
  Write-Log "已停止接口与网页（数据库保持运行）" $MUTED
  Update-Status
})

$script:dailyRunning = $false
$btnDaily.Add_Click({
  if ($script:dailyRunning) { return }
  $script:dailyRunning = $true
  $btnDaily.Enabled = $false
  $btnDaily.Text = "生成中…"
  $count = [int]$inCount.Value
  Write-Log "开始生成日报：最多 $count 条" $MUTED
  $ps = New-Object System.Diagnostics.ProcessStartInfo
  $ps.FileName = "powershell.exe"
  $ps.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'app.ps1')`" -Action daily -Count $count -NoOpen"
  $ps.UseShellExecute = $false
  $ps.CreateNoWindow = $true
  $ps.RedirectStandardOutput = $true
  $ps.RedirectStandardError = $true
  $script:dailyProc = New-Object System.Diagnostics.Process
  $script:dailyProc.StartInfo = $ps
  $script:dailyProc.Start() | Out-Null
})

$btnOpenSite.Add_Click({ Start-Process $Config.site })
$btnAdmin.Add_Click({ Start-Process "$($Config.site)/admin" })
$btnOpenDaily.Add_Click({ Start-Process "$($Config.site)/daily" })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2000
$timer.Add_Tick({
  Update-Status
  Update-Stats
  if ($script:dailyProc -and -not $script:dailyProc.HasExited) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $err = $script:dailyProc.StandardError.ReadToEnd()
    if ($err) { foreach ($line in ($err -split "`r?`n")) { if ($line.Trim()) { Write-Log $line $WARN } } }
  } elseif ($script:dailyProc -and $script:dailyProc.HasExited -and $script:dailyRunning) {
    $chunk = $script:dailyProc.StandardOutput.ReadToEnd()
    if ($chunk) { foreach ($line in ($chunk -split "`r?`n")) { if ($line.Trim()) { Write-Log $line } } }
    $script:dailyRunning = $false
    $btnDaily.Enabled = $true
    $btnDaily.Text = "生成日报"
    if ($script:dailyProc.ExitCode -eq 0) { Write-Log "日报已生成，点“打开日报”查看。" $OK } else { Write-Log "日报生成失败，退出码 $($script:dailyProc.ExitCode)。" $WARN }
    Update-Stats
  }
})
$timer.Start()

$form.Add_Shown({
  Write-Log "欢迎使用环球热点本地控制台。" $ACCENT
  Write-Log "1) 填接口地址、模型名、API Key，点「保存并校验 Key」；" $MUTED
  Write-Log "2) 点「启动站点」，浏览器会打开 $($Config.site)；" $MUTED
  Write-Log "3) 点「生成日报」，按左侧条数抓取并处理，完成后点「打开日报」。" $MUTED
  Update-Status
  Update-Stats
})

$form.Add_FormClosing({
  $timer.Stop()
})

[void]$form.ShowDialog().Name })) }
"FORM {0}x{1} controls={2}" -f $form.Width, $form.Height, $form.Controls.Count | Set-Content "C:\\Users\\Administrator\\Documents\\deepseek-harness\\default-workspace\\global-pulse\\local\\run\\console-smoke.log" -Encoding UTF8
$names | Add-Content "C:\\Users\\Administrator\\Documents\\deepseek-harness\\default-workspace\\global-pulse\\local\\run\\console-smoke.log" -Encoding UTF8
$form.Dispose()