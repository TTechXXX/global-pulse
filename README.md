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
  <b>首页是一颗三维地球，红点标示各国当前的热点。</b><br>
  47 个公开信源 · 本地 9B 模型生成中文 · 保留 7 天 · 每周一生成周报 · 满 28 天生成月报
</p>

<p align="center">
  <a href="#概述">概述</a> ·
  <a href="#界面">界面</a> ·
  <a href="#安装">安装</a> ·
  <a href="#日常运行">日常运行</a> ·
  <a href="#已知限制">已知限制</a> ·
  <a href="#english">English</a>
</p>

## 概述

本项目是一个运行在本机的新闻看板。首页不采用列表布局，整屏为三维地球视图，红点按国家聚合，稿件数量越多的国家，红点越大。

系统只采集 47 个人工筛选过的公开信源，不设推荐算法，也没有账号体系。中文标题与摘要由本地部署的 9B 模型生成，稿件数据不离开本机。

覆盖范围存在明确取舍：仅限这 47 个信源，不覆盖全网。系统可以说明事件发生在哪里，但不判断事件的重要性，该判断需要更大的模型或人工完成。更细的领域划分与更完整的摘要，均需另行开发。

## 界面

首页整屏为地球视图，没有侧栏，也没有登录框。左上角以一行小字显示库中现有条目数与覆盖国家数。拖动可旋转，滚轮可缩放。

![地球首页](docs/地球首页.png)

点击某个国家，右侧抽屉展开该国最近的稿件，每条包含时间、来源、方向、中文标题、一句摘要与原文链接。

右上角有四个入口：时间窗（今天、近两天、本周）、新闻流、对话和设置。切换领域可直接使用对话指令完成：输入「今天看金融」，地球与抽屉同步切换到金融；输入「只看科技」，则只保留科技类红点。

## 安装

支持 Windows 10/11，普通用户权限即可，无需注册 Windows 服务。

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
```

脚本依次完成九项操作，过程中无需人工干预：

| 步骤 | 操作内容 |
| --- | --- |
| 1 | 定位 Node 24（缺失时下载 zip 并解压到 `tools\node`） |
| 2 | 定位 PostgreSQL 17/18（缺失时以 `--extract-only` 解出官方安装包的免安装版本，不注册服务，不需要管理员权限） |
| 3 | 执行 `initdb` 并创建数据库 `globalpulse`（独立端口 5433，仅监听 127.0.0.1） |
| 4 | 准备采集所需的网络组件（官方 release，按 CPU 等级依次尝试） |
| 5 | 安装 Ollama（`OllamaSetup.exe` 静默安装） |
| 6 | 准备模型 `qwen3.5:9b`：本机已有模型库时直接复用，否则 `pull`；离线环境可用 `-ModelPackage 你的.gguf` 导入 |
| 7 | 生成 `.env`（随机管理员密码与会话密钥） |
| 8 | 执行 `npm ci`、前端构建与数据库迁移，并写入 `ops\paths.ps1` |
| 9 | 注册计划任务（登录自启、每 30 分钟刷新），启动服务并自检接口 |

安装完成后打开 <http://127.0.0.1:3000/>。启动、停止与状态查询分别使用 `ops\start.ps1`、`ops\stop.ps1`、`ops\status.ps1`。

如需在无网络环境安装，可将 `node-v24-*.zip`、`postgresql-*.exe`、`OllamaSetup.exe` 放入 `deploy\cache\`，脚本优先使用本地文件，仅在缺失时联网下载。`deploy\cache\` 不纳入版本仓库。

其余参数：`-SkipModel`（不拉取模型）、`-SkipDownloads`（只使用本地安装包）、`-DataDir D:\gpdata`（数据库与模型放在数据盘）、`-NoTasks`（不注册计划任务）、`-SkipInstall`（只做环境检查，不执行安装）、`-Force`（重写 `ops\paths.ps1`）。

## 日常运行

| 时机 | 动作 | 执行位置 |
| --- | --- | --- |
| 每 30 分钟 | 采集 47 个信源，为新稿件补充中文标题与方向 | `ops\refresh.ps1`（计划任务） |
| 每次刷新结束时 | 超过 7 天的条目压缩为快照，并从 `articles` 删除 | `scripts\maintain.ts` |
| 每周一 | 生成上周周报 | `scripts\report.ts --kind weekly` |
| 每月 1 日 | 生成上月月报（不足 28 天时自动跳过） | `scripts\report.ts --kind monthly` |

快照仅保留标题、中文标题、一句摘要、方向、国家与原文链接，正文和图片不归档。报告存于 `pulse_reports`，以 `kind + period_start` 为唯一约束，同一期重算即覆盖原记录，页面路径为 `/reports`。

报告中的条数、国家排名与各条链接均由程序从数据库拼接。模型只负责撰写判断性表述与事件串联，引用处以 `[n]` 回指原文。数字与链接不进入模型，模型因此没有编造的余地。

如需手动补生成一期：

```powershell
node --env-file=.env scripts\report.ts --kind weekly
node --env-file=.env scripts\report.ts --kind monthly --force
node --env-file=.env scripts\maintain.ts --dry      # 只报数，不改动数据
```

## 小模型的调用约束

9B 模型的调用需要按其特性配置参数，实际使用中遇到过以下情况：

qwen3.5 默认开启 thinking。经 Ollama 的 `/v1` 调用时，`chat_template_kwargs.enable_thinking=false` 不生效，token 全部消耗在 reasoning 阶段，返回的 `content` 为空。此时需发送 `reasoning_effort: "none"`，`.env` 中的 `LLM_EXTRA_JSON` 即用于此项。

需要 JSON 输出时应增加外层结构。直接要求输出数组时，模型常常只返回单个对象；统一使用 `response_format: json_object`，并将结果包在 `{"items":[...]}` 中，输出才稳定。

每批处理八篇。批次增大后容易出现串行漏项，宜分多轮执行。

对话分两轮处理：第一轮仅规划关键词、方向与时间窗；第二轮以数据库中真实命中的稿件为依据，生成一两句摘要。

## 地球视图的实现

使用 [globe.gl](https://github.com/vasturiano/globe.gl)（底层为 three-globe），贴图存放于本地，使用 `earth-blue-marble.jpg` 与 `earth-topology.png`，白色背景，不开启大气光圈；红点绘制在 points 图层，外层叠加 rings 实现脉冲效果。

以下三个问题已记录在[运行手册](docs/运行手册.md)中：

- 在顶层 `import "globe.gl"` 会导致服务端渲染失败（`window is not defined`），必须改为动态 `await import`。
- 不要交由 React 管理 globe 容器的子节点，否则会触发 `removeChild` 报错。应为该容器提供专属空 `div`，由地球实例单独绑定。
- 首屏空白多因 `requestAnimationFrame` 被节流。实例创建后应立即 `render()` 一帧，再补充数次延时重绘。

## 配置

`.env` 中需要关注的配置项如下，均由 `deploy\install-windows.ps1` 自动生成：

| 键 | 说明 |
| --- | --- |
| `DATABASE_URL` | `postgres://postgres@127.0.0.1:5433/globalpulse` |
| `EGRESS_PROXY_URL` | 采集统一出口，可选，留空时直连 |
| `LLM_BASE_URL` / `LLM_MODEL` | 默认 `http://127.0.0.1:11434/v1` 与 `qwen3.5:9b`；更换更大模型只需修改这两项 |
| `LLM_EXTRA_JSON` | `{"reasoning_effort":"none"}`，请勿删除 |
| `ADMIN_PASSWORD` | 后台 `/admin` 的密码，安装时随机生成并输出 |
| `COLLECT_ENABLED` / `MODEL_CALLS_ENABLED` | 总开关，调整界面时关闭即不采集、不调用模型 |

## 目录结构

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

## 与 AIHOT 的关系

引擎为[数字生命卡兹克](https://github.com/KKKKhazix/AIHOT)开源的 AIHOT（MIT），采集、精选、聚簇、报告与后台均由其实现。本项目在其基础上增加了三项内容：三维地球首页；七天生命周期管理及自动周报、月报；模型全本地运行。部署流程也合并为一条命令。

## 已知限制

- 正文抓取：不少站点只提供标题与 RSS 摘要，摘要内容偏薄。如需更完整的摘要，需为反爬站点增加渲染兜底方案，目前尚未实现。
- 9B 模型：中文改写与归类可用，长文分析能力偏弱。更换模型只需修改 `.env` 两行，代价是内存与显存占用增加。
- 方向标签固定为八类：地缘冲突、政治外交、经济金融、科技AI、能源气候、社会民生、公共卫生、其他。如需更细粒度，需扩展标签表；代码中写死的位置不多，但需要修改数据库。
- 月报在首月通常为空，因为需要该月累计满 28 天的归档数据。
- 仅提供 Windows 一键安装脚本。其余部分跨平台，Linux 与 macOS 需按运行手册手动安装。

## 许可

代码采用 [MIT](LICENSE) 许可，上游版权归属数字生命卡兹克。请勿使用 AIHOT 的名称与 Logo，更换为自有名称后即可作为独立站点运行。

---

<h2 id="english">English</h2>

A news dashboard that runs on a local machine. The home page is not a list but a globe: each country carries a red dot, sized by the number of stored items. Clicking a country opens a drawer with that country's latest items, each carrying a link to the source.

The system reads 47 hand-picked public feeds. It ships without a recommender or an account system. Chinese titles and one-line summaries are generated by a 9B model running on the same machine, and no item leaves it.

It does not crawl the open web; those 47 feeds are the full coverage. It reports where an event happened. Judging why it matters requires a larger model or a person.

**Install (Windows 10/11, no administrator rights):**

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
```

The script provisions Node 24, PostgreSQL (extracted into a portable folder if absent), the network component used for collection, Ollama, the `qwen3.5:9b` model and the database, builds the web application, and registers two scheduled tasks. Then open <http://127.0.0.1:3000/>.

**Daily schedule:** collection runs every 30 minutes; at the end of each refresh, items older than seven days are compressed into snapshots and deleted from the main table; a weekly report is generated on Monday and a monthly report on the 1st, the latter skipped unless the month holds 28 or more days of archived data. Counts, country rankings and every URL in a report are assembled by code from stored rows. The model writes only the connective prose and marks citations as `[n]`.

**Known limits:** full-text extraction is weak on sites that publish only titles and RSS summaries; a 9B model suffices for rewriting and tagging but is thin on analysis; the eight topic labels are fixed; the one-command installer exists only for Windows.

**Model handling:** a 9B model has to be invoked on its own terms. qwen3.5 keeps thinking enabled by default, and through Ollama's `/v1` the usual `chat_template_kwargs` switch has no effect: tokens are consumed in reasoning and `content` returns empty, so send `reasoning_effort: "none"`. A JSON request tends to return a single object; wrap it as `{"items":[...]}` with `response_format: json_object`. Process eight articles per batch. For chat, plan first, then write one or two sentences over rows the database actually returned.

Engine © 数字生命卡兹克 / [AIHOT](https://github.com/KKKKhazix/AIHOT), MIT. License: [MIT](LICENSE).
