<p align="center">
  <img src="docs/assets/banner-global-pulse.png" alt="环球热点 Global Pulse：白底三维地球，各国热点是红点" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-176b75?style=flat-square" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Node.js-24-176b75?style=flat-square&logo=nodedotjs&logoColor=white" alt="Node.js 24">
  <img src="https://img.shields.io/badge/PostgreSQL-17-176b75?style=flat-square&logo=postgresql&logoColor=white" alt="PostgreSQL 17">
  <img src="https://img.shields.io/badge/Ollama-qwen3.5%209B-176b75?style=flat-square" alt="Ollama qwen3.5 9B">
  <img src="https://img.shields.io/badge/mihomo-1.19-176b75?style=flat-square" alt="mihomo">
  <img src="https://img.shields.io/badge/Windows-10%2F11-202a30?style=flat-square" alt="Windows">
</p>

<p align="center">
  <b>打开就是一颗地球。谁在出事，红点就落在哪儿。</b><br>
  47 个世界主流信源 · 本机梯子出境 · 本地 9B 小模型写中文 · 七天一归档 · 周一出自周报 · 满月出月报
</p>

<p align="center">
  <a href="#一条命令装完">装起来</a> ·
  <a href="#它长什么样">它长什么样</a> ·
  <a href="#它是怎么工作的">它是怎么工作的</a> ·
  <a href="#数据怎么活">数据怎么活</a> ·
  <a href="docs/运行手册.md">运行手册</a>
</p>

## 它长什么样

首页没有信息流、没有侧栏、没有登录框——整页一颗白底地球，红点按国家聚合，点大的红点越大。拖拽能转，滚轮能缩，点红点，右边滑出这个国家这两天的头条，每条都带原文链接。

![地球首页](docs/地球首页.png)

右上角只有四样东西：时间窗（今天 / 近两天 / 本周）、新闻流、对话、齿轮。说一句「今天看金融」，地球和抽屉就一起切到金融；说「只看中东」，红点就只剩中东那一片。

![中国热点流](docs/地球-中国热点流.png)

每周一出上周周报，每月 1 日出月报。报告里的数字和链接全是程序按真实稿件拼的，模型只写判断和串联，引用处标 `[n]` 指向原文。

![周报](docs/周报示例.png)

## 它是怎么工作的

```
47 个信源 ──▶ mihomo 出境 ──▶ 采集入库 ──▶ 本地 qwen3.5:9b 译写 ──▶ 地球红点 / 抽屉 / 对话
                                                    │
                                      7 天归档 ──▶ 周一自动周报 ──▶ 月满 28 天出月报
```

- **出境**：本机 mihomo 内核，`tools/vpn/config.yaml` 里放你自己的节点或订阅；配置从模板复制，模板的 `proxies` 是空的，**你的节点永远不进这个仓库**。
- **采集**：47 个政府公告、通讯社、公共广播、区域媒体，RSS / 列表页 / JSON 都吃；采集清单直接从库里读，改信源在后台改。
- **中文处理**：本地 9B 模型每 8 篇一批，产出中文标题、一句摘要、方向标签、国家；不联网、不花钱、不上传。
- **呈现**：国家坐标聚合 → 三维地球红点；点国家看该国热点流；对话走「先规划、再取数、再写两句」两遍式，回复里的条数和事件都来自库里真数据。

## 你会得到什么

| | |
|---|---|
| **三维地球首页** | 白底、真地球贴图、红点按稿量大小、脉冲光圈、可拖拽缩放点选；左上角实时显示「N 条热点 · M 个国家」 |
| **实时热点流** | 按国家 / 方向 / 时间窗筛，每条带中文标题、一句摘要、来源、时间、**原文链接** |
| **和模型说话** | 「今天看金融」「欧洲那边怎么了」「只看科技」，模型规划关键词与方向，再拿真实结果回答 |
| **周报 · 月报** | 周报按自然周（周一 00:00 → 下周一 00:00，北京时间）；月报要求该月有 ≥28 天归档数据才出，不够就跳过 |
| **七天生命周期** | 满 7 天的稿子压成快照（标题 / 摘要 / 方向 / 国家 / 原文链接）进 `archive_articles`，正文从主表删掉，库不会越滚越大 |
| **纯本地** | 模型、数据库、梯子全在本机；除了抓信源，没有任何数据出你的机器 |
| **一键部署** | `deploy/install-windows.ps1` 把 Node、PostgreSQL、mihomo、Ollama、9B 模型、库、前端、计划任务一次装齐 |

## 一条命令装完

Windows 10/11，普通用户权限即可（不需要管理员、不注册 Windows 服务）：

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1 -Proxy http://127.0.0.1:7891
```

它按顺序做完这些，全程无需你插手：

| 步骤 | 做什么 |
| --- | --- |
| 1 | 找 Node 24（缺则下 zip 解到 `tools\node`） |
| 2 | 找 PostgreSQL 17/18（缺则用官方安装包 `--extract-only` 摊出免安装版，不建服务、不要管理员） |
| 3 | `initdb` + 建库 `globalpulse`（独立端口 5433，只听 127.0.0.1） |
| 4 | 装 mihomo 内核（官方 release，v1/v2/v3 按 CPU 等级依次试） |
| 5 | 装 Ollama（`OllamaSetup.exe` 静默安装） |
| 6 | 备好模型 `qwen3.5:9b`：本机已有模型库直接复用，没有就 `pull`，离线可用 `-ModelPackage 你的.gguf` 导入 |
| 7 | 生成 `.env`（随机管理员密码、会话密钥） |
| 8 | `npm ci` + 前端构建 + 数据库迁移 + 写 `ops\paths.ps1` |
| 9 | 注册计划任务（登录自启、每 30 分钟刷新）→ 启动 → 自检接口 |

装完打开 <http://127.0.0.1:3000/>。

**唯一要你自己做的**：把节点或订阅填进 `tools\vpn\config.yaml`，然后 `powershell -File ops\start.ps1`。这个文件被 `.gitignore` 排除，谁部署谁填，互不影响。

想让别人的机器离线装：把 `node-v24-*.zip`、`postgresql-*.exe`、`mihomo-windows-amd64-*.zip`、`OllamaSetup.exe` 丢进 `deploy\cache\`，脚本优先用本地文件，其次才联网（`deploy\cache\` 同样不进仓库）。

其余开关：`-SkipModel`（不拉模型）、`-SkipDownloads`（只认本地包）、`-DataDir D:\gpdata`（数据库和模型放数据盘）、`-NoTasks`（不注册计划任务）、`-SkipInstall`（只体检不装）、`-Force`（重写 `ops\paths.ps1`）。

## 数据怎么活

| 时机 | 动作 | 落在哪 |
| --- | --- | --- |
| 每 30 分钟 | 采集 47 个信源 → 给新稿补中文 / 方向 | `ops\refresh.ps1`（计划任务） |
| 每次刷新末尾 | 满 7 天 → 压快照 → 从 `articles` 删除 | `scripts\maintain.ts` |
| 每周一 | 生成上周周报 | `scripts\report.ts --kind weekly` |
| 每月 1 日 | 生成上月月报（不足 28 天自动跳过） | `scripts\report.ts --kind monthly` |

快照只留标题、中文标题、一句摘要、方向、国家、原文链接，正文和图片不归档。报告存在 `pulse_reports`（`kind + period_start` 唯一，同一期重算覆盖），页面在 `/reports`。

手动补一期：

```powershell
node --env-file=.env scripts\report.ts --kind weekly
node --env-file=.env scripts\report.ts --kind monthly --force
node --env-file=.env scripts\maintain.ts --dry      # 只报数，不动数据
```

## 本地 9B 模型怎么被调好用的

小模型不是不能干活，是要按它的脾气喂：

- **关思考**：qwen3.5 默认开 thinking，走 Ollama 的 `/v1` 时 `chat_template_kwargs.enable_thinking=false` 无效，token 全烧在 reasoning 里、`content` 是空的。只能发 `reasoning_effort: "none"`（`.env` 的 `LLM_EXTRA_JSON` 就是干这个的）。
- **要 JSON 就包一层**：直接要求输出数组，它常常只回一个对象。统一 `response_format: json_object` + `{"items":[...]}` 包一层才稳。
- **小批多次**：一次 8 篇，别贪；批次越大越容易串行漏项。
- **两遍式对话**：第一遍只让它规划（关键词 / 方向 / 时间窗），第二遍拿库里真实命中结果让它写一两句话——这样它编不了数字。
- **数字和链接不交给模型**：报告里的「共 N 条」「前八国家」和每一条 URL 都由程序拼。

## 三维地球是怎么做的

用 [globe.gl](https://github.com/vasturiano/globe.gl)（底层 three-globe），本地贴图 `earth-blue-marble.jpg` + `earth-topology.png`，白底、无大气光圈、红点用 points 图层、外层 rings 脉冲。

踩过的坑都写在 [运行手册](docs/运行手册.md) 里，这里挑三条：

- 顶层 `import "globe.gl"` 会让服务端渲染直接挂（`window is not defined`），必须动态 `await import`。
- 别让 React 管 globe 容器的子节点，否则 `removeChild` 崩；给它一个专属空 div 独占绑定。
- 首屏空白大多是 `requestAnimationFrame` 被节流；建好后立刻 `render()` 一帧，再补几次延时重绘。

## 配置

`.env` 里真正要关心的就这些（`deploy\install-windows.ps1` 会自动生成）：

| 键 | 说明 |
| --- | --- |
| `DATABASE_URL` | `postgres://postgres@127.0.0.1:5433/globalpulse` |
| `EGRESS_PROXY_URL` | 采集出口，指向本机 mihomo 的 `7891` |
| `LLM_BASE_URL` / `LLM_MODEL` | 默认 `http://127.0.0.1:11434/v1` + `qwen3.5:9b`；换更大模型只改这里 |
| `LLM_EXTRA_JSON` | `{"reasoning_effort":"none"}`，别删 |
| `ADMIN_PASSWORD` | 后台 `/admin` 的密码，安装时随机生成并打印 |
| `COLLECT_ENABLED` / `MODEL_CALLS_ENABLED` | 总闸，调界面时关掉就不抓不调 |

`tools\vpn\config.yaml` 是唯一跟"你"有关的文件：`proxies` 直接列节点，或者用 `proxy-providers` 挂订阅，再把 `proxy-groups` 里的 `PROXY` 指向它。模板见 [`tools/vpn/config.example.yaml`](tools/vpn/config.example.yaml)。

## 目录

```
apps/api        Fastify 接口（/api/live、/api/live/chat、/api/live/reports）
apps/web        React Router 站点（地球首页 / reports / picks / admin）
modules/        行业模块：信源、精选、聚簇、日报
scripts/        collect · localize · maintain · report · migrate
ops/            start · status · stop · refresh（计划任务调它）
deploy/         install-windows.ps1 一键部署、Caddyfile
tools/vpn/      mihomo 内核 + 配置模板（真配置不进仓库）
docs/           运行手册、架构、部署、精选与校准
```

技术栈：Node.js 24 · TypeScript · React Router（SSR）· Fastify · PostgreSQL 17 · pg-boss · Tailwind · globe.gl · Ollama。

## 它和 AIHOT 的关系

引擎来自 [数字生命卡兹克](https://github.com/KKKKhazix/AIHOT) 开源的 AIHOT（MIT）：采集、精选、聚簇、报告、后台都是它的。这个仓库在上面加了三件事——**三维地球首页**、**七天生命周期 + 自动周报月报**、**纯本地跑（mihomo 出境 + Ollama 9B）**，并把部署收敛成一条命令。

## 说在前面

- 这是个人项目，不是商业产品。9B 模型在中文改写和归类上够用，长文深度分析偏弱；换更大模型只改 `.env`。
- 正文抓取仍是短板：不少站点只给标题和 RSS 摘要，摘要会薄一些；要更厚的摘要得给反爬站点加渲染兜底。
- 方向标签固定 8 类（地缘冲突 / 政治外交 / 经济金融 / 科技AI / 能源气候 / 社会民生 / 公共卫生 / 其他），想更细要扩标签表。
- 月报依赖归档天数，头一个月可能没有内容。

## 许可

代码用 [MIT](LICENSE)，上游版权归 数字生命卡兹克。请别用 AIHOT 的名字和 Logo，把名字换成你自己的，它就是你的站。