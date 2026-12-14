# 环球热点 / global-pulse —— Windows 一键部署（全含：Node、PostgreSQL、mihomo、Ollama、模型、库、前端、计划任务）
#
#   powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
#   powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1 -Proxy http://127.0.0.1:7891
#   powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1 -SkipDownloads   # 只用本机/缓存里的包
#
# 想离线装：把安装包丢进 deploy\cache（优先用，其次才下）：
#   node-v24.24.0-win-x64.zip / postgresql-*-windows-x64.exe / postgresql-*-binaries.zip
#   mihomo-windows-amd64-*.zip / OllamaSetup.exe
# 模型：本机已有模型库就直接用；没有就 ollama pull qwen3.5:9b；
#       或者把 GGUF 放进 deploy\models\ 用 -ModelPackage 指过去（离线）。
#
# 私有节点不写进仓库：tools\vpn\config.yaml 由 config.example.yaml 复制而来，proxies 留空，谁用谁填。
param(
  [string]$Root = "",
  [string]$DataDir = "",
  [string]$Proxy = "",
  [string]$Model = "qwen3.5:9b",
  [string]$ModelPackage = "",
  [string]$PgBin = "",
  [switch]$SkipDownloads,
  [switch]$SkipModel,
  [switch]$NoTasks,
  [switch]$SkipInstall,
  [switch]$Force
)
$ErrorActionPreference = "Stop"
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12

if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
if (-not (Test-Path -LiteralPath (Join-Path $Root "package.json"))) { throw "没找到仓库：$Root 下没有 package.json" }
if (-not $DataDir) { $DataDir = Join-Path $Root ".runtime" }

$CacheDir = Join-Path $PSScriptRoot "cache"
$LogFile = Join-Path $PSScriptRoot "install.log"
$PgHome = Join-Path $DataDir "pgsql"
$PgData = Join-Path $DataDir "pgdata"
$OllamaModels = Join-Path $DataDir "ollama-models"
$LogDir = Join-Path $DataDir "logs"
$VpnHome = Join-Path $Root "tools\vpn"
$ModelBundle = Join-Path $PSScriptRoot "models"

# 版本与下载地址（版本变了改这里）
$NodeVersion = "24.24.0"
$NodeZipUrl = "https://nodejs.org/dist/v$NodeVersion/node-v$NodeVersion-win-x64.zip"
$PgZipUrl = "https://get.enterprisedb.com/postgresql/postgresql-17.7-1-windows-x64-binaries.zip"
$MihomoVersion = "v1.19.13"
$MihomoZipUrls = @(
  "https://github.com/MetaCubeX/mihomo/releases/download/$MihomoVersion/mihomo-windows-amd64-v1-$MihomoVersion.zip",
  "https://github.com/MetaCubeX/mihomo/releases/download/$MihomoVersion/mihomo-windows-amd64-v2-$MihomoVersion.zip",
  "https://github.com/MetaCubeX/mihomo/releases/download/$MihomoVersion/mihomo-windows-amd64-v3-$MihomoVersion.zip"
)
$OllamaSetupUrl = "https://ollama.com/download/OllamaSetup.exe"

New-Item -ItemType Directory -Force -Path $DataDir, $LogDir, $CacheDir, $VpnHome | Out-Null

function Say([string]$Text) {
  $line = "[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $Text
  Write-Host $line
  [System.IO.File]::AppendAllText($LogFile, $line + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Fail([string]$Text) { Say "错误：$Text"; throw $Text }

# 找本地安装包：先 deploy\cache，再 下载 目录
function Find-Local([string]$Pattern) {
  foreach ($dir in @($CacheDir, (Join-Path $env:USERPROFILE "Downloads"))) {
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    $hit = Get-ChildItem -LiteralPath $dir -Filter $Pattern -File -ErrorAction SilentlyContinue |
      Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($hit) { return $hit.FullName }
  }
  return $null
}

function Get-Remote([string]$Url, [string]$OutFile) {
  Say "  下载 $Url"
  $req = @{ Uri = $Url; OutFile = $OutFile; UseBasicParsing = $true; TimeoutSec = 1800 }
  if ($Proxy) { $req.Proxy = $Proxy }
  try { Invoke-WebRequest @req }
  catch { if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }; throw }
}

function Expand-Zip([string]$Zip, [string]$Dest) {
  New-Item -ItemType Directory -Force -Path $Dest | Out-Null
  Expand-Archive -LiteralPath $Zip -DestinationPath $Dest -Force
  $entries = Get-ChildItem -LiteralPath $Dest -Directory
  if ($entries.Count -eq 1) {
    $inner = $entries[0].FullName
    Get-ChildItem -LiteralPath $inner | Move-Item -Destination $Dest -Force
    Remove-Item -LiteralPath $inner -Recurse -Force
  }
}

# ---------------------------------------------------------------- 1. Node
Say "== 1/9 Node =="
$Node = $null
$nodeCandidates = @()
if (Test-Path -LiteralPath (Join-Path $Root "tools\node\node.exe")) { $nodeCandidates += (Join-Path $Root "tools\node\node.exe") }
foreach ($dir in @("D:\tools", (Join-Path $Root "tools"), "$env:LOCALAPPDATA\Programs")) {
  if (Test-Path -LiteralPath $dir) {
    $nodeCandidates += (Get-ChildItem -LiteralPath $dir -Directory -Filter "node*" -ErrorAction SilentlyContinue |
      Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName "node.exe" })
  }
}
foreach ($candidate in $nodeCandidates) {
  if (Test-Path -LiteralPath $candidate) {
    $major = [int]((& $candidate -v).TrimStart("v").Split(".")[0])
    if ($major -ge 24) { $Node = $candidate; break }
  }
}
if (-not $Node) {
  $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
  if ($nodeCmd) {
    $major = [int]((& $nodeCmd.Source -v).TrimStart("v").Split(".")[0])
    if ($major -ge 24) { $Node = $nodeCmd.Source }
  }
}
if (-not $Node) {
  $zip = Find-Local "node-v*-win-x64.zip"
  if (-not $zip -and -not $SkipDownloads) { $zip = Join-Path $CacheDir "node.zip"; Get-Remote $NodeZipUrl $zip }
  if (-not $zip) { Fail "没有 Node 24，也没开下载。把 node-v24 的 zip 放 deploy\cache 再来。" }
  Expand-Zip $zip (Join-Path $Root "tools\node")
  $Node = Join-Path $Root "tools\node\node.exe"
}
$NodeDir = Split-Path -Parent $Node
$Npm = Join-Path $NodeDir "npm.cmd"
Say "  $(& $Node -v)  ($Node)"

# ---------------------------------------------------------- 2. PostgreSQL
Say "== 2/9 PostgreSQL =="
$PgPort = 5433
$PgUser = "postgres"
$PgDb = "globalpulse"
$pgListening = Get-NetTCPConnection -LocalPort $PgPort -State Listen -ErrorAction SilentlyContinue
if (-not $PgBin) {
  $pgCmd = Get-Command pg_ctl -ErrorAction SilentlyContinue
  if ($pgCmd) { $PgBin = Split-Path -Parent $pgCmd.Source }
}
if (-not $PgBin) {
  foreach ($candidate in @(
    (Join-Path $PgHome "bin"),
    (Join-Path $Root "tools\pgsql\bin"),
    (Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\pg_ctl.exe" -ErrorAction SilentlyContinue |
      Sort-Object FullName -Descending | Select-Object -First 1 | ForEach-Object { $_.DirectoryName }),
    "D:\pg\pgsql\bin"
  )) {
    if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate "pg_ctl.exe"))) { $PgBin = $candidate; break }
  }
}
if (-not $PgBin) {
  # 本机的 EDB 安装器可以 --extract-only 直接摊出免安装的 bin/lib/share（不需要管理员、不注册服务）
  $setup = Find-Local "postgresql-*-windows-x64.exe"
  if ($setup) {
    Say "  从本地安装包解出可移植的 PostgreSQL：$([IO.Path]::GetFileName($setup))"
    & $setup --mode unattended --unattendedmodeui none --extract-only 1 --prefix $PgHome | Out-Null
    $PgBin = Join-Path $PgHome "bin"
  }
  elseif (-not $SkipDownloads) {
    $zip = Find-Local "postgresql-*-binaries.zip"
    if (-not $zip) { $zip = Join-Path $CacheDir "pgsql.zip"; Get-Remote $PgZipUrl $zip }
    Expand-Zip $zip $PgHome
    $PgBin = Join-Path $PgHome "bin"
  }
  else { Fail "没有 PostgreSQL，也没开下载。把 postgresql 的安装包放 deploy\cache 再来。" }
}
Say "  $PgBin（端口 $PgPort）"

if (-not $pgListening -and -not (Test-Path -LiteralPath (Join-Path $PgData "PG_VERSION"))) {
  Say "  初始化数据目录 $PgData"
  New-Item -ItemType Directory -Force -Path $PgData | Out-Null
  & "$PgBin\initdb.exe" -D $PgData -U $PgUser -A trust -E UTF8 --locale=C | Out-Null
  Add-Content -LiteralPath (Join-Path $PgData "postgresql.conf") -Value "`nport = $PgPort`nlisten_addresses = '127.0.0.1'"
}
elseif ($pgListening -and -not (Test-Path -LiteralPath (Join-Path $PgData "PG_VERSION"))) {
  Say "  端口 $PgPort 上已有 PostgreSQL 在跑，沿用它的集群，不再 initdb"
}

Say "== 3/9 启动数据库并建库 =="
if (-not (Get-NetTCPConnection -LocalPort $PgPort -State Listen -ErrorAction SilentlyContinue)) {
  & "$PgBin\pg_ctl.exe" -D $PgData -l (Join-Path $PgData "pg.log") start | Out-Null
  for ($i = 0; $i -lt 25; $i++) { if (Get-NetTCPConnection -LocalPort $PgPort -State Listen -ErrorAction SilentlyContinue) { break }; Start-Sleep 1 }
}
$exists = & "$PgBin\psql.exe" -h 127.0.0.1 -p $PgPort -U $PgUser -d postgres -t -A -c "select 1 from pg_database where datname='$PgDb'"
if ($exists -ne "1") { & "$PgBin\createdb.exe" -h 127.0.0.1 -p $PgPort -U $PgUser $PgDb; Say "  已建库 $PgDb" } else { Say "  库 $PgDb 已存在" }

# --------------------------------------------------------------- 4. mihomo
Say "== 4/9 mihomo（梯子内核） =="
$Mihomo = Join-Path $VpnHome "mihomo.exe"
if (-not (Test-Path -LiteralPath $Mihomo)) {
  $zip = Find-Local "mihomo-windows-amd64*.zip"
  if (-not $zip -and -not $SkipDownloads) {
    $zip = Join-Path $CacheDir "mihomo.zip"
    foreach ($url in $MihomoZipUrls) {
      try { Get-Remote $url $zip; break } catch { Say "  换个镜像再试：$([IO.Path]::GetFileName($url))" }
    }
  }
  if ($zip -and (Test-Path -LiteralPath $zip)) {
    Expand-Archive -LiteralPath $zip -DestinationPath $VpnHome -Force
    $exe = Get-ChildItem -LiteralPath $VpnHome -Filter "mihomo*.exe" | Select-Object -First 1
    if ($exe -and $exe.FullName -ne $Mihomo) { Move-Item -LiteralPath $exe.FullName -Destination $Mihomo -Force }
  }
}
if (Test-Path -LiteralPath $Mihomo) { Say "  $Mihomo" } else { Say "  [警告] 没有 mihomo.exe，境外信源会直连" }

$vpnConfig = Join-Path $VpnHome "config.yaml"
if (-not (Test-Path -LiteralPath $vpnConfig)) {
  Copy-Item -LiteralPath (Join-Path $VpnHome "config.example.yaml") -Destination $vpnConfig
  Say "  已用模板生成 config.yaml（proxies 为空，节点自己填：谁用谁填，不进 Git）"
}

# --------------------------------------------------------------- 5. Ollama
Say "== 5/9 Ollama =="
$OllamaExe = $null
$ollamaCmd = Get-Command ollama -ErrorAction SilentlyContinue
if ($ollamaCmd) { $OllamaExe = $ollamaCmd.Source }
elseif (Test-Path "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe") { $OllamaExe = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe" }
if (-not $OllamaExe) {
  $setup = Find-Local "OllamaSetup.exe"
  if (-not $setup -and -not $SkipDownloads) { $setup = Join-Path $CacheDir "OllamaSetup.exe"; Get-Remote $OllamaSetupUrl $setup }
  if ($setup -and (Test-Path -LiteralPath $setup)) {
    Say "  静默安装 $([IO.Path]::GetFileName($setup))（1.9G，安装要几分钟）"
    Start-Process -FilePath $setup -ArgumentList "/VERYSILENT", "/NORESTART" -Wait
    if (Test-Path "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe") { $OllamaExe = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe" }
  }
}
if ($OllamaExe) { Say "  $OllamaExe" } else { Say "  [警告] 没装成 Ollama，页面能开但没有中文标题" }

# ----------------------------------------------------------------- 6. 模型
Say "== 6/9 本地模型 $Model =="
if ($OllamaExe -and -not $SkipModel) {
  # 模型库固定到一个目录，并写进用户环境变量，避免官方托盘版和我们的 serve 用两个库。
  $existing = @("D:\ollama-models", $OllamaModels) | Where-Object { Test-Path -LiteralPath (Join-Path $_ "manifests") } | Select-Object -First 1
  if ($existing) { $OllamaModels = $existing }
  New-Item -ItemType Directory -Force -Path $OllamaModels | Out-Null
  & setx.exe OLLAMA_MODELS "$OllamaModels" | Out-Null

  $env:OLLAMA_MODELS = $OllamaModels
  $env:OLLAMA_HOST = "127.0.0.1:11434"
  # 已经在跑的实例未必用的是这个库，先请它退场（只影响本机模型进程，不动别的）。
  if (Get-NetTCPConnection -LocalPort 11434 -State Listen -ErrorAction SilentlyContinue) {
    Get-Process ollama -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 3
  }
  Start-Process -FilePath $OllamaExe -ArgumentList "serve" -WindowStyle Hidden `
    -RedirectStandardOutput (Join-Path $LogDir "ollama-serve.log") -RedirectStandardError (Join-Path $LogDir "ollama-serve.err")
  for ($i = 0; $i -lt 40; $i++) { if (Get-NetTCPConnection -LocalPort 11434 -State Listen -ErrorAction SilentlyContinue) { break }; Start-Sleep 1 }
  Say "  模型库 $OllamaModels"

  $have = (& $OllamaExe list) 2>$null | Select-String -SimpleMatch $Model
  if ($have) { Say "  模型已在库里，跳过下载" }
  elseif ($ModelPackage) {
    # 离线：GGUF 或含 GGUF 的目录 → ollama create
    $gguf = if (Test-Path -LiteralPath $ModelPackage -PathType Container) {
      Get-ChildItem -LiteralPath $ModelPackage -Filter "*.gguf" | Select-Object -First 1 | ForEach-Object { $_.FullName }
    } else { $ModelPackage }
    if (-not $gguf -or -not (Test-Path -LiteralPath $gguf)) { Fail "没找到 GGUF：$ModelPackage" }
    $modelfile = Join-Path $DataDir "Modelfile"
    [System.IO.File]::WriteAllText($modelfile, "FROM $gguf`nPARAMETER num_ctx 32768`n", (New-Object System.Text.UTF8Encoding($false)))
    Say "  从本地 GGUF 建模型：$gguf"
    & $OllamaExe create $Model -f $modelfile
  }
  else {
    Say "  拉模型（约 6G，取决于网速）"
    & $OllamaExe pull $Model
  }
  $after = (& $OllamaExe list) 2>$null | Select-String -SimpleMatch $Model
  if ($after) { Say "  就绪：$($after.Line.Trim())" } else { Say "  [警告] 模型没就绪，中文标题会缺，稍后手动 ollama pull $Model" }
}

# ------------------------------------------------------------------ 7. .env
Say "== 7/9 .env =="
$EnvFile = Join-Path $Root ".env"
if (Test-Path -LiteralPath $EnvFile) { Say "  已存在，保留不动" }
else {
  $rand = { param($n) -join ((48..57) + (97..102) | Get-Random -Count $n | ForEach-Object { [char]$_ }) }
  $adminPwd = "gp-" + (& $rand 10)
  $envBody = @"
# 由 deploy\install-windows.ps1 生成。密钥不要外传；这个文件已被 .gitignore 排除。
DATABASE_URL=postgres://$PgUser@127.0.0.1:$PgPort/$PgDb
SITE_URL=http://127.0.0.1:3000
API_BASE_URL=http://127.0.0.1:3001
API_PORT=3001
ADMIN_PASSWORD=$adminPwd
AIHOT_DATA_DIR=$DataDir\data

# 采集出口：本机 mihomo，节点写在 tools\vpn\config.yaml（不进 Git）
EGRESS_PROXY_URL=http://127.0.0.1:7891
EGRESS_MODE=auto
COLLECT_ENABLED=true
MODEL_CALLS_ENABLED=true

# 本地模型：Ollama 的 OpenAI 兼容接口
LLM_BASE_URL=http://127.0.0.1:11434/v1
LLM_API_KEY=ollama-local
LLM_MODEL=$Model
LLM_JSON_MODE=true
LLM_EXTRA_JSON={"reasoning_effort":"none"}
LLM_TIMEOUT_MS=600000

SESSION_SECRET=$(& $rand 32)
IMG_PROXY_SIGN_SECRET=$(& $rand 32)
"@
  [System.IO.File]::WriteAllText($EnvFile, $envBody, (New-Object System.Text.UTF8Encoding($false)))
  Say "  已生成，管理员密码：$adminPwd"
}

# ------------------------------------------------- 8. 依赖、构建、迁移、路径
Say "== 8/9 依赖与构建 =="
if ($SkipInstall) { Say "  -SkipInstall：跳过 npm 安装、构建、迁移和启动" }
else {
  Push-Location $Root
  try {
    if (Test-Path -LiteralPath (Join-Path $Root "package-lock.json")) { & $Npm ci --no-audit --no-fund } else { & $Npm install --no-audit --no-fund }
    if ($LASTEXITCODE -ne 0) { Fail "npm 安装依赖失败" }
    & $Npm run build -w @aihot/web
    if ($LASTEXITCODE -ne 0) { Fail "前端构建失败" }
    & $Npm run db:migrate
    if ($LASTEXITCODE -ne 0) { Fail "数据库迁移失败" }
    Say "  依赖、构建、迁移完成"
  }
  finally { Pop-Location }
}

$pathsFile = Join-Path $Root "ops\paths.ps1"
if ((Test-Path -LiteralPath $pathsFile) -and -not $Force) {
  Say "  ops\paths.ps1 已存在，保留不动（要重写加 -Force）"
}
else {
  $paths = @"
# 本机的路径与端口 —— 由 deploy\install-windows.ps1 生成，不要提交（.gitignore 已排除）。
`$Root          = "$Root"
`$Node          = "$Node"
`$Npm           = "$Npm"

`$PgBin         = "$PgBin"
`$PgData        = "$PgData"
`$PgPort        = $PgPort
`$PgDb          = "$PgDb"
`$PgUser        = "$PgUser"

`$OllamaExe     = "$OllamaExe"
`$OllamaModels  = "$OllamaModels"
`$OllamaModel   = "$Model"

`$MihomoHome    = "$VpnHome"
`$Mihomo        = "$Mihomo"
`$VpnPort       = 7891

`$ApiPort       = 3001
`$WebPort       = 3000
`$LogDir        = "$LogDir"
"@
  [System.IO.File]::WriteAllText($pathsFile, $paths, (New-Object System.Text.UTF8Encoding($false)))
  Say "  已写 ops\paths.ps1"
}

# ------------------------------------------------------------- 9. 任务与启动
Say "== 9/9 计划任务、启动、自检 =="
if (-not $NoTasks) {
  & schtasks.exe /Create /F /TN "GlobalPulse-Start" /SC ONLOGON `
    /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Root\ops\start.ps1`"" | Out-Null
  & schtasks.exe /Create /F /TN "GlobalPulse-Refresh" /SC MINUTE /MO 30 `
    /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Root\ops\refresh.ps1`"" | Out-Null
  Say "  GlobalPulse-Start（登录时）、GlobalPulse-Refresh（每 30 分钟）"
}

if (-not $SkipInstall) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "ops\start.ps1") }

[System.Net.WebRequest]::DefaultWebProxy = $null
$ok = $false
for ($i = 0; $i -lt 40; $i++) {
  try {
    $stats = Invoke-RestMethod -Uri "http://127.0.0.1:3001/api/live/stats?hours=48" -TimeoutSec 5
    Say ("  接口正常：{0} 篇稿件 / {1} 篇已出中文" -f $stats.articles, $stats.localized)
    $ok = $true; break
  }
  catch { Start-Sleep 2 }
}
if (-not $ok -and -not $SkipInstall) { Say "  [警告] 接口没起来，看 $LogDir\api.err" }

Say ""
Say "装完了。"
Say "  首页（地球）：http://127.0.0.1:3000/"
Say "  周报月报：    http://127.0.0.1:3000/reports"
Say "  状态：        powershell -File ops\status.ps1"
Say "唯一要你自己做的：打开 tools\vpn\config.yaml，把节点或订阅填进 proxies / proxy-providers（这个文件不会进 Git）。"