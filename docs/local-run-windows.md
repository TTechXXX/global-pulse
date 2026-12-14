# 本机跑起来（Windows，不用 Docker）

上游文档写的是「Windows 用 WSL2 或 Docker」。这台机器上没有 Docker、没有 WSL，是直接用本机的 Node 24 + PostgreSQL 17 跑起来的：三个进程（api 3001、worker、web 3000）加一个数据库，和 `docs/deploy.md` 里的 Linux 方式一样，只是路径和命令换成了 Windows 写法。

下面这些都已经在本机验证过：75 个迁移、47 个信源入库、主页/日报/主题/RSS/llms.txt/OpenAPI 全 200。

## 0. 这套机器上已经准备好的东西

| 东西 | 位置 |
|---|---|
| Node 24.21 | `C:\Users\Administrator\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\node\bin\node.exe` |
| npm 12（自带的 shim） | `C:\Users\Administrator\Documents\deepseek-harness\default-workspace\.tools\bin\npm.cmd` |
| PostgreSQL 17.6 | `.tools\pgsql\bin`，数据目录 `.tools\pgdata`，端口 5433 |
| 数据库 | `globalpulse`（已迁移 + 已导入 47 个信源） |
| 站点 | `global-pulse\` |

PostgreSQL 现在就在跑（`pg_ctl` 起的，不是 Windows 服务）。重启机器后要重新起：

```powershell
$pg = "C:\Users\Administrator\Documents\deepseek-harness\default-workspace\.tools\pgsql\bin"
& "$pg\pg_ctl.exe" -D "C:\Users\Administrator\Documents\deepseek-harness\default-workspace\.tools\pgdata" -l "...\.tools\pgdata\server.log" -o "-p 5433" start
```

## 1. 准备 `.env`

在 `global-pulse\` 下建 `.env`（这个文件不进版本库）：

```bash
DATABASE_URL=postgres://postgres@127.0.0.1:5433/globalpulse
SITE_URL=http://127.0.0.1:3000
API_BASE_URL=http://127.0.0.1:3001
API_PORT=3001
ADMIN_PASSWORD=换成一个至少 12 位的密码

# 大陆网络：抓信源和图片走本机代理，模型接口不走
EGRESS_PROXY_URL=http://127.0.0.1:7891

# 想真正抓取和分析内容时再打开（见第 4 节）
COLLECT_ENABLED=false
MODEL_CALLS_ENABLED=false
```

## 2. 起三个进程

三条命令各开一个窗口（都要带 `--env-file=.env`）：

```powershell
cd C:\Users\Administrator\Documents\deepseek-harness\default-workspace\global-pulse
node --env-file=.env apps/api/src/main.ts                          # 接口，3001
node --env-file=.env apps/worker/src/main.ts                      # 采集与模型任务
cd apps\web; node --env-file=..\..\.env server.ts                 # 网页，3000
```

打开 <http://127.0.0.1:3000>；后台 <http://127.0.0.1:3000/admin>（密码是 `.env` 里的 `ADMIN_PASSWORD`）。

> 用 `NODE_ENV=production` 时 api 会检查生产密钥；本机试跑不加它，就是开发模式。

## 3. 改了 `site/` 或 `industry/` 之后

- 改 `site/site.ts`、`industry/prompts/*.md`：重启 api 和 worker 即可（提示词每次调用现读，站点配置启动时读）。
- 改 `industry/topics.json`：重启 api（主题目录启动时读）。
- 改 `industry/sources.json`：只影响**首次导入**；已有的源不会覆盖。要让改动生效，在后台「信源」页改，或删掉对应行再跑 `node --env-file=.env scripts/seed.ts`。
- 改前端（`apps/web`）：`npm run build -w @aihot/web`，然后重启 web。

## 4. 想看到真实内容（要模型 Key）

站点能跑，不等于有内容：内容要靠 worker 抓取 + 调用模型。打开这两个开关，并配上任意 OpenAI 兼容接口：

```bash
LLM_BASE_URL=https://api.deepseek.com/v1
LLM_API_KEY=sk-...
LLM_MODEL=deepseek-chat
COLLECT_ENABLED=true
MODEL_CALLS_ENABLED=true
```

重启 worker。第一批内容大约半小时处理完；后台「信源」页能看到每个源的抓取状态与失败原因，`/admin/runs` 能看到每一步的模型调用与花费。

不想花 API 钱、只想看页面和排版：保持两个开关为 `false`，页面会显示「还没有发布全球日报」，这是预期状态。

### 已经跑过的一批（本机现状）

2026-11-14 下午在这台机器上真跑过一轮：BBC World 等源抓进来 366 条，41 条完成「预筛 → 两次评分 → 标题摘要 → 结构化」，9 条入选精选，聚成事件后组出 1 期日报（2026-11-15 那期，5 件要闻 / 3 个来源）。模型用的是阿里云百炼 `qwen3.8-flash`（`LLM_EXTRA_JSON={"enable_thinking":false}`），口调用记录在后台 `/admin/runs`。

两个演示脚本，方便你只处理一小批、不把 47 个源全喂进去：

```powershell
# 分析 N 条已抓到正文的文章（每条约 5 次模型调用），并尝试归组
node --env-file=.env scripts/demo-run.ts 6
# 为覆盖这批文章的窗口生成一期日报（默认取「明天」那期，因为日报窗口是 08:00 前 24 小时）
node --env-file=.env scripts/demo-daily.ts 2026-11-15
```

两个脚本都在 `scripts/` 下，注释写清了它们做什么。注意：首次抓进来的一批会被标成 `backfill`（历史回填），按设计不进日报；`demo-daily.ts` 之前需要把「最近 24 小时且已入选」的条目标成非回填，才看得到一期日报——这一步是本地演示用的 SQL，正式上线不要做，等新内容自然进来即可。

## 5. 常用检查

```powershell
node --env-file=.env scripts/migrate.ts                 # 有新迁移时
node --env-file=.env scripts/seed.ts                    # 补信源
node scripts/verify-sources.ts                          # 47 个信源的可用性预检（会走 EGRESS_PROXY_URL）
node scripts/smoke.ts --base http://127.0.0.1:3000      # 冒烟：页面、RSS、API、MCP
cd ..\..\global-pulse; npm run typecheck
```

## 6. 本机特有的坑（都踩过并记下来）

- **Windows 上 `kill("SIGTERM")` 等于直接终止进程**：`*-shutdown.test.ts` 这类用例永远等不到子进程的停机回调，跑 `npm test` 会卡 120 秒。要跑完整测试请用 Linux/CI 或 Docker。
- **`TEMP` 指向 `C:\Users\ADMINI~1\...`（8.3 短路径）时 `pg_dump` 无法写文件**，备份测试会全红。跑测试前把 `TEMP`/`TMP` 指到普通长路径。
- **`npm` 不在 PATH**：本机用的是上表里的 `npm.cmd` shim；不加 PATH 就用 `node <npm 路径>\bin\npm-cli.js run …`。
- **Node 不读 Windows 系统代理**，所以采集必须显式设 `EGRESS_PROXY_URL`，即使系统代理已经开着。