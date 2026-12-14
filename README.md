<p align="center">
  <img src="docs/assets/banner-global-pulse.png" alt="环球热点 Global Pulse：白底三维地球，各国热点是红点" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-176b75?style=flat-square" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Node.js-24-176b75?style=flat-square&logo=nodedotjs&logoColor=white" alt="Node.js 24">
  <img src="https://img.shields.io/badge/PostgreSQL-17-176b75?style=flat-square&logo=postgresql&logoColor=white" alt="PostgreSQL 17">
  <img src="https://img.shields.io/badge/Ollama-qwen3.5%209B-176b75?style=flat-square" alt="Ollama qwen3.5 9B">
  <img src="https://img.shields.io/badge/Windows-10%2F11-202a30?style=flat-square" alt="Windows">
</p>

<p align="center">
  <b>打开就是一颗地球。谁在出事，红点落在哪。</b><br>
  47 个公开信源 · 本地 9B 模型写中文 · 七天归档 · 周一出自周报 · 满月出月报
</p>

<p align="center">
  <a href="#它是什么">它是什么</a> ·
  <a href="#长什么样">长什么样</a> ·
  <a href="#装">装</a> ·
  <a href="#每天在跑什么">每天在跑什么</a> ·
  <a href="#已知的问题">已知的问题</a> ·
  <a href="#english">English</a>
</p>

## 它是什么

一个跑在自己电脑上的新闻看板。首页没有列表，只有一颗地球，红点按国家堆，稿子多的国家点更大。

它只抓 47 个我挑过的源，不做推荐算法，没有账号体系。中文标题和摘要由一个 9B 的小模型在本地生成，稿子不出这台机器。

范围上有取舍。它只覆盖这 47 个源，抓不到全网。它能说清哪儿出了事；为什么重要，它给不出判断，那得更大的模型或者人来。要更细的方向、更厚的摘要，都得另外做。

## 长什么样

首页整页就是那颗地球，没有侧栏也没有登录框。左上角一行小字写着库里现在多少条、覆盖多少个国家。拖着能转，滚轮能缩。

![地球首页](docs/地球首页.png)

点开一个国家，右边滑出这个国家最近的稿子，每条带时间、来源、方向、中文标题、一句摘要，和原文链接。

右上角四样东西：时间窗（今天 / 近两天 / 本周）、新闻流、对话、齿轮。想换方向直接跟它说。说「今天看金融」，地球和抽屉一起切到金融；说「只看科技」，红点就剩科技那一片。

## 装

Windows 10/11，普通用户权限就够，不注册 Windows 服务。

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
```

脚本按顺序做完九件事，中间不用你点：

| 步骤 | 做什么 |
| --- | --- |
| 1 | 找 Node 24（缺则下 zip 解到 `tools\node`） |
| 2 | 找 PostgreSQL 17/18（缺则用官方安装包 `--extract-only` 摊出免安装版，不建服务、不要管理员） |
| 3 | `initdb` + 建库 `globalpulse`（独立端口 5433，只听 127.0.0.1） |
| 4 | 备好采集用的网络组件（官方 release，按 CPU 等级依次试） |
| 5 | 装 Ollama（`OllamaSetup.exe` 静默安装） |
| 6 | 备好模型 `qwen3.5:9b`：本机已有模型库直接复用，没有就 `pull`，离线可用 `-ModelPackage 你的.gguf` 导入 |
| 7 | 生成 `.env`（随机管理员密码、会话密钥） |
| 8 | `npm ci` + 前端构建 + 数据库迁移 + 写 `ops\paths.ps1` |
| 9 | 注册计划任务（登录自启、每 30 分钟刷新）→ 启动 → 自检接口 |

装完打开 <http://127.0.0.1:3000/>。启动、停止、看状态分别是 `ops\start.ps1`、`ops\stop.ps1`、`ops\status.ps1`。

想把安装包带着走，把 `node-v24-*.zip`、`postgresql-*.exe`、`OllamaSetup.exe` 丢进 `deploy\cache\`，脚本先找本地文件，找不到才联网。`deploy\cache\` 不进仓库。

其余开关：`-SkipModel`（不拉模型）、`-SkipDownloads`（只认本地包）、`-DataDir D:\gpdata`（数据库和模型放数据盘）、`-NoTasks`（不注册计划任务）、`-SkipInstall`（只体检不装）、`-Force`（重写 `ops\paths.ps1`）。

## 每天在跑什么

| 时机 | 动作 | 落在哪 |
| --- | --- | --- |
| 每 30 分钟 | 采集 47 个信源 → 给新稿补中文 / 方向 | `ops\refresh.ps1`（计划任务） |
| 每次刷新末尾 | 满 7 天 → 压快照 → 从 `articles` 删除 | `scripts\maintain.ts` |
| 每周一 | 生成上周周报 | `scripts\report.ts --kind weekly` |
| 每月 1 日 | 生成上月月报（不足 28 天自动跳过） | `scripts\report.ts --kind monthly` |

快照只留标题、中文标题、一句摘要、方向、国家、原文链接，正文和图片不归档。报告存在 `pulse_reports` 里，`kind + period_start` 唯一，同一期重算就是覆盖，页面在 `/reports`。

报告里的条数、国家排名和每一条链接都由程序从库里拼。模型只写判断和把事串起来，引用处标 `[n]` 指回原文。数字和链接不进模型，它就没有编造的机会。

想手动补一期：

```powershell
node --env-file=.env scripts\report.ts --kind weekly
node --env-file=.env scripts\report.ts --kind monthly --force
node --env-file=.env scripts\maintain.ts --dry      # 只报数，不动数据
```

## 小模型怎么调

9B 的模型要按它的脾气喂。踩过这几处：

qwen3.5 默认开着 thinking。走 Ollama 的 `/v1` 时 `chat_template_kwargs.enable_thinking=false` 不生效，token 全烧在 reasoning 里，`content` 回来是空的。得发 `reasoning_effort: "none"`，`.env` 里的 `LLM_EXTRA_JSON` 就是干这个的。

要 JSON 就包一层。直接让它输出数组，它常常只回一个对象；统一用 `response_format: json_object`，外面套 `{"items":[...]}`，才稳定。

一次八篇。批次一大就容易串行漏项，宁可多跑几轮。

对话分两遍走：第一遍只让它规划关键词、方向、时窗，第二遍拿库里真实命中的稿子让它写一两句话。

## 地球是怎么做的

用 [globe.gl](https://github.com/vasturiano/globe.gl)（底层 three-globe），贴图放本地，`earth-blue-marble.jpg` 加 `earth-topology.png`，白底，不开大气光圈，红点用 points 图层，外面套 rings 做脉冲。

三个坑，都记在 [运行手册](docs/运行手册.md) 里：

- 顶层 `import "globe.gl"` 会让服务端渲染直接挂（`window is not defined`），必须动态 `await import`。
- 别让 React 管 globe 容器的子节点，否则 `removeChild` 崩。给它一个专属空 div，独占绑定。
- 首屏空白多半是 `requestAnimationFrame` 被节流。建好之后立刻 `render()` 一帧，再补几次延时重绘。

## 配置

`.env` 里真正要关心的就这几行，`deploy\install-windows.ps1` 会自动生成：

| 键 | 说明 |
| --- | --- |
| `DATABASE_URL` | `postgres://postgres@127.0.0.1:5433/globalpulse` |
| `EGRESS_PROXY_URL` | 采集统一出口，可选，留空则直连 |
| `LLM_BASE_URL` / `LLM_MODEL` | 默认 `http://127.0.0.1:11434/v1` + `qwen3.5:9b`；换更大模型只改这里 |
| `LLM_EXTRA_JSON` | `{"reasoning_effort":"none"}`，别删 |
| `ADMIN_PASSWORD` | 后台 `/admin` 的密码，安装时随机生成并打印出来 |
| `COLLECT_ENABLED` / `MODEL_CALLS_ENABLED` | 总闸，调界面时关掉就不抓不调 |

## 目录

```
apps/api        Fastify 接口（/api/live、/api/live/chat、/api/live/reports）
apps/web        React Router 站点（地球首页 / reports / picks / admin）
modules/        行业模块：信源、精选、聚簇、日报
scripts/        collect · localize · maintain · report · migrate
ops/            start · status · stop · refresh（计划任务调它）
deploy/         install-windows.ps1 一键部署、Caddyfile
docs/           运行手册、架构、部署、精选与校准
```

技术栈：Node.js 24 · TypeScript · React Router（SSR）· Fastify · PostgreSQL 17 · pg-boss · Tailwind · globe.gl · Ollama。

## 跟 AIHOT 的关系

引擎是 [数字生命卡兹克](https://github.com/KKKKhazix/AIHOT) 开源的 AIHOT（MIT），采集、精选、聚簇、报告、后台都是它写的。我在上面加了三件事：三维地球首页，七天生命周期加自动周报月报，模型全本地跑。部署也收成了一条命令。

## 已知的问题

- 正文抓取。不少站点只给标题和 RSS 摘要，摘要就薄。要更厚得给反爬站点加渲染兜底，这块没做。
- 9B 模型。中文改写和归类够用，长文分析偏弱。换模型的成本是改 `.env` 两行，代价是内存和显存。
- 方向标签固定八类：地缘冲突、政治外交、经济金融、科技AI、能源气候、社会民生、公共卫生、其他。想更细要扩标签表，代码里写死的地方不多，但要改数据库。
- 月报头一个月大概率是空的，它得那个月攒够 28 天归档。
- 只有 Windows 一键脚本。其余部分是跨平台的，Linux 和 macOS 得照运行手册手动装。

## 许可

代码是 [MIT](LICENSE)，上游版权归属数字生命卡兹克。别用 AIHOT 的名字和 Logo，换个自己的名字，它就是你的站。

---

<h2 id="english">English</h2>

A news desk that runs on your own machine. The home page is not a list, it is a globe: each country gets a red dot, sized by how many stories it has. Click a country and a drawer slides out with that country's latest items, each carrying a link to the source.

It reads 47 hand-picked public feeds. No recommender, no accounts. Chinese titles and one-line summaries are written by a 9B model on the same box, and nothing leaves it.

It does not crawl the whole internet. Those 47 feeds are what you get. It tells you where something happened; why it matters is not something it can judge.

**Install (Windows 10/11, no admin rights):**

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
```

The script handles Node 24, PostgreSQL (extracted to a portable folder if missing), the network component used for fetching, Ollama, the `qwen3.5:9b` model, the database, the web build and two scheduled tasks. Then open <http://127.0.0.1:3000/>.

**What runs every day:** collect every 30 minutes; at the end of each refresh, articles older than seven days are compressed into snapshots and dropped from the main table; a weekly report on Monday, a monthly report on the 1st, skipped unless that month has 28+ days of archived data. Counts, country rankings and every URL in a report are assembled by code from real rows. The model only writes the connective prose and marks citations as `[n]`.

**Known limits:** full-text extraction is weak on sites that publish only titles and RSS summaries; a 9B model is fine for rewriting and tagging, thin on analysis; the eight topic labels are hard-coded; the one-command installer exists only for Windows.

**Pull the 9B model into shape:** it has to be fed to its taste. qwen3.5 keeps thinking on by default, and through Ollama's `/v1` the usual `chat_template_kwargs` switch does nothing — tokens burn in reasoning and `content` comes back empty, so send `reasoning_effort: "none"`. Ask for JSON and it returns a single object; wrap it as `{"items":[...]}` with `response_format: json_object`. Eight articles per batch, not more. For chat, plan first, then let it write one or two sentences over rows the database actually returned.

Engine © 数字生命卡兹克 / [AIHOT](https://github.com/KKKKhazix/AIHOT), MIT. License: [MIT](LICENSE).