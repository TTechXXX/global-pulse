# 本站：环球热点（全球新闻热点报告）

这个部署把 AIHOT 引擎改成了**全球新闻热点站**：信源换成各国政府公告、通讯社、公共广播和区域媒体，评分标准换成国际新闻的口径，日报周报月报改叫「全球日报 / 全球周报 / 全球月报」。改动的都是 `site/` 和 `industry/`，`apps/` 与 `packages/` 没有动。

## 1. 站名与文案（`site/site.ts`）

| 项 | 值 |
|---|---|
| 站名 | 环球热点 |
| 行业词（拼进「全球日报」这类说法） | 全球 |
| 首页标题 | 环球热点 — 全球新闻热点 · 事件聚簇与每日要闻 |
| 一句话介绍 | 把各国政府公告、通讯社、公共广播和区域媒体的报道聚成事件，按独立来源数排出当下全球热点，每天 08:00（北京时间）出一份读得完的全球日报 |
| MCP 前缀 | `globalpulse`，工具名形如 `globalpulse_get_latest` |
| 看点的叫法（`ITEM_COPY.reasonLabel`） | 看点 |
| 一期的条数说法（`REPORTS.entry`） | 件 / 要闻（「这一天的 4 件全球要闻」） |
| 出刊 | 日报 08:00、周报周一 10:00、月报每月 1 日 10:30（北京时间） |

`footerNote` 与 `poweredBy` 保留框架署名；`github`、`icp`、`psb`、`contactEmail` 留空，由站长按实际情况填。

## 2. 分类（`industry/taxonomy.ts`）

八个类别，key 会进网址（`/all?category=…`）和 RSS 分类订阅地址，上线后不要再改：

| key | 名称 | 收什么 |
|---|---|---|
| `politics` | 政治外交 | 选举、任命、建交断交、条约、峰会成果、谈判 |
| `conflict` | 冲突安全 | 军事行动、袭击、停火、伤亡与撤离、军控 |
| `economy` | 经济贸易 | 宏观数据、央行、市场、关税与制裁、并购、供应链 |
| `climate` | 气候环境 | 极端天气、灾害、气候谈判、能源转型 |
| `society` | 社会权利 | 移民、司法、治安、抗议、劳工、教育与医疗 |
| `tech` | 科技前沿 | 科研、航天、AI 与芯片、平台治理、网络安全、公共卫生研究 |
| `opinion` | 评论分析 | 社论、专栏、访谈观点、解释性长文（`commentary`） |
| `brief` | 综合快讯 | 多事件综述与无法归类的消息（未归类的资料落在这一节） |

`RELEASE` 设为 `null`：全球新闻没有「N 个新模型」这样的单一发布类型，报头不显示该数字。

标签：分类标签 17 个（突发事件、军事冲突、政策决定、司法判决、选举政局、制裁/关税、经济数据、市场波动、灾害事故、气候/环境、国际组织、调查报道、评论/观点、科技/前沿、公共卫生、社会/权利、其他）；主题标签 21 个（11 个地区 + 10 个议题）；实体标签 28 个国家与机构。

## 3. 主体与身份词典

`ENTITIES` 收录 34 个主体：美国、中国、俄罗斯、乌克兰、欧盟、联合国、北约、以色列、巴勒斯坦、伊朗、沙特、土耳其、印度、日本、韩国、朝鲜、英国、德国、法国、巴西、南非、埃及、尼日利亚、墨西哥、加拿大、澳大利亚、印度尼西亚、巴基斯坦，以及 IMF、世界银行、WHO、欧佩克、WTO、国际刑事法院。

`IDENTITY_LEXICON` 用中英文两种写法认主体（`united states|u.s.|白宫|美国`、`palestin|gaza|加沙`……），保证标题摘要里出现的国家在原文里也出现过——防止把一场冲突的伤亡写到另一个国家头上。`PUBLISHER_DOMAINS` 把 `whitehouse.gov`、`gov.cn`、`europa.eu`、`un.org`、`nato.int` 等官方域名对到对应主体，用于判断「一手发布」。

## 4. 主题（`industry/topics.json`）

- 「国家与机构」20 个：美国、中国、俄罗斯、乌克兰、以色列、巴勒斯坦、伊朗、欧盟、联合国、北约、印度、日本、英国、德国、法国、沙特、土耳其、巴西、南非、朝鲜。
- 「议题」12 个：冲突与战争、选举与政局、关税与制裁、能源与大宗商品、气候与极端天气、移民与难民、全球经济与市场、科技与芯片、AI 治理、公共卫生、军控与核问题、航运与供应链。
- 「报道体裁」5 个：突发与现场、调查报道、评论观点、政策与判决、国际组织。

## 5. 信源（`industry/sources.json`）

47 个 RSS 信源，覆盖全部大区与多边机构，分级按「一手性」而不是名气：

| 分级 | 门槛 | 信源 |
|---|---|---|
| T1 一手（58） | 政府、议会、央行、国际组织的原始公告 | 联合国新闻、UN Press、白宫、美联储、欧盟委员会 Press Corner、欧洲央行、GOV.UK、英格兰银行、日本银行、WHO |
| T1_5 准一手（64） | 公共广播与通讯社 | BBC World、BBC 中文、NPR、ABC（澳）、CNA、RFI 中文、DW 中文、DW World、France 24、NHK、韩联社、安纳多卢 |
| T2 媒体（74） | 区域媒体、专栏、聚合 | Guardian、NYT、NYT 中文、SCMP、The Hindu、Japan Times、Straits Times、Bangkok Post、Al Jazeera（英/阿）、Middle East Eye、Al-Monitor、JPost、Africanews、Premium Times、Buenos Aires Times、El País（英）、Euronews、Sky News、Foreign Policy、The Economist、Crisis Group、Rest of World、中国新闻网、Google News World（聚合） |

信源类别（`industry/selection.ts` 的 `classes`）在几个高噪声源上再抬门槛：`wire`（通讯社与聚合）70、`opinion`（评论与专栏）78。首次导入时 `scripts/seed.ts` 会把这些类别一起写进 `sources.selection_class`，后台“信源”页可以直接看到和修改。

### 实测记录

`industry/sources.json` 里每一条 URL 都经过 `scripts/verify-sources.ts` 实测（同一套采集 UA、同一个代理出口、40 秒超时），结果见 [信源实测](global-sources.md)。换信源或换出口后重跑一遍：

```bash
EGRESS_PROXY_URL=http://127.0.0.1:7890 node scripts/verify-sources.ts
```

脚本对每条 RSS 报状态码、条目数、最新一条的时间；任何一条失败就以退出码 1 结束，避免把没验证过的信源带上线。它只验证 `kind=rss` 的源，`web_list`、`json_list` 的选择器要在后台“试抓”里验证。

## 6. 精选标准（`industry/prompts/`）

31 份提示词全部改成国际新闻口径，结构原样保留（预筛 → 两次独立评分 → 内容理解 → 结构化 → 归组 → 成刊）：

- `prefilter.md`：宽召回「公共事务」，明确挡住地方民生、赛事比分、娱乐八卦、软文。
- `selection-score.md`：五轴改成 `sig`（事态份量）、`nov`（可核对的新事实）、`cred`（证据强度，含伤亡与战果的归属）、`reson`（共振面）、`act`（可操作性）；七种内容类型与权重表：

  | 类型 | sig | nov | cred | reson | act |
  |---|---:|---:|---:|---:|---:|
  | breaking_incident | 4 | 2 | 2 | 2 | 0 |
  | policy_decision | 4 | 1 | 2 | 3 | 0 |
  | election_politics | 3 | 2 | 2 | 3 | 0 |
  | economy_market | 3 | 1 | 3 | 3 | 0 |
  | research_report | 3 | 3 | 2 | 2 | 0 |
  | field_report | 2 | 3 | 2 | 3 | 0 |
  | analysis_opinion | 1 | 2 | 1 | 4 | 2 |

  噪声压制写明：本地琐事 `sig ≤ 3`、赛事娱乐 `sig ≤ 2`、匿名消息 `nov ≤ 3 且 cred ≤ 3`、快讯复述 `nov ≤ 2`、社媒单一视频 `cred ≤ 3`、未核实战果 `cred ≤ 3`、纯重复观点 `sig ≤ 2`。
- `content-understanding.md` / `structure.md`：新的 7 种内容类型、17 个分类标签白名单、地区按发生地而不是媒体所在国、fact 抽取「谁在哪里对谁做了什么」，conditions 改成「生效与执行 / 适用范围 / 待批准」三类。
- `rules-domain.md`：国家与机构的中文通行译名、主权表述按原文、伤亡数字不合并不换算、「宣称」不译成「证实」。
- `group-*.md`：同一场袭击、同一份判决、同一轮谈判是同一次发生；宣布与生效、判决与上诉、制裁与豁免是同一事件的不同进展；多国综述是 ROUNDUP。
- `story-digest.md`：事件综述要求伤亡数字与来源、时间绑定，不同来源的数字分别写。
- `wording.ts`：拦夸张煽动词（重磅、炸裂、血洗）、匿名消息套话（据悉、有消息称）、无据推测（或将、势必）等 7 条，命中后让模型只改这些词一次。

## 7. 门槛

`industry/selection.ts`：T1 58、T1_5 64、T2 74，`understandFloor` 50，`browseFloor` 40。

这组数字是**起点**，不是校准结果：全球新闻的信源结构（官方公告多、通讯社量大）和 AI 行业不同，已经按「一手公告本身就是事实」把 T1 调低 2 分、把媒体调低 2 分，其余保持框架默认。上线前必须用自己标注的样本重跑：

```bash
# 1. 标 150–200 条：该选 / 不该选，写成 .data/gold.jsonl（格式见 industry/gold.example.jsonl）
# 2. 跑评测，看准确率、查准率、查全率与不同门槛下的结果
node --env-file=.env scripts/eval-selection.ts --gold .data/gold.jsonl
# 3. 在后台 SelectBench 里逐条看判错的，改 prompts/selection-score.md 或阈值，再跑
```

`industry/gold.example.jsonl`、`relation-gold.example.jsonl`、`story-digest-eval.example.jsonl` 已换成新闻例子（安理会制裁决议 / 城市马拉松封路、停火协议与生效、同一天两件事、一周综述），可以直接照着标注。

## 8. 品牌与页面

- `site/brand/`：新的地球网格图标（`logo.svg`、`icon.png` 512、`icon-192.png`、`apple-icon.png` 180、`favicon.ico` 16/32/48），由 `docs/assets` 之外的一次性脚本按同一份画法生成，PNG 与 SVG 是同一个标记。
- `site/brand/nameplates/`：用 `scripts/nameplates.ts` + Noto Sans SC Black 重新生成，报头现在是「全球日报」「全球周报」「全球月报」「日报合订本」。
- `site/pages/terms.md`、`privacy.md`：按新闻聚合站重写（来源更正与下架、转载与再分发、不构成投资/法律/医疗建议、抓取与图片代理）。**运营主体与联系邮箱两处仍是占位符，上线前必须填**。
- `site/changelog.json`：上线公告，日期 2026-11-14 08:00。

## 9. 验证记录

本机是 Windows + 中国大陆网络，原本没有 Node、npm、Docker、PostgreSQL。为了让验证是真跑而不是「看起来对」，这次装了：npm 12.2.2（自带 Node 24.21）、PostgreSQL 17.6（5433 端口）、并用 mihomo（`EGRESS_PROXY_URL=http://127.0.0.1:7891`，港区节点）作采集出口。

| 项 | 结果 |
|---|---|
| 类型检查 `npm run typecheck` | 0 错误（contracts / backend / api / worker / tests / modules / web） |
| 信源预检 `scripts/verify-sources.ts` | 47 / 47 通过（HTTP 200 且解析出条目），逐条记录见 [信源实测](global-sources.md) |
| standalone 套件（不需要数据库） | 267 通过；2 个失败是本机缺 `git` 与 `openssl`（迁移检查、TLS 协议测试），与本站改动无关 |
| 新增一致性测试 `tests/vocabulary-prompts.standalone.test.ts` | 4 通过：标签白名单与 `taxonomy.ts` 完全一致、内容类型与评分权重表逐行对齐且每行权重和为 10、提示词里没有残留示例行业词 |
| 数据库套件（分批跑，PostgreSQL 17.6） | `analyze` 12、`content-publication` 27、`topics`+`topic-membership`+`mentions`+`selected-card`+`category-corrections` 15、`pool-relevance`+`reading` 12、编辑与报告批次 99、发布/信源/发现批次 70、后台与投递批次 59，全部通过；另有整轮跑到 123 个用例无失败后停在 Windows 上无法投递 SIGTERM 的用例上（见下） |
| 真站冒烟 | 75 个迁移 + 47 个信源成功入库（`selection_class` 写入正确）；主页、`/daily`、`/topics`、`/all`、`/hot`、`/about`、`/terms`、`/privacy`、`/admin` 全部 200；RSS、`/llms.txt`、`/openapi-v1.json` 里是「环球热点 / 全球日报」与新类别 key；`scripts/smoke.ts` 仅 `/admin/login` 返回 302（开发免登录模式下跳 `/admin`，预期行为） |

本机跑不了、已确认属于环境限制的用例（代码逻辑没有被改）：

- `*-shutdown.test.ts`（analyze、translate、report、receipt、queue）：靠 `child.kill("SIGTERM")` 触发子进程的优雅停机处理器，Windows 上等于直接终止进程，处理器不执行，用例必然等超时。
- `tests/backup.test.ts` 的 6 个用例：依赖 POSIX 目录权限（root 无视 `chmod 000`）、`tar` 打包失败模拟与 SIGTERM 排空；另外本机 `TEMP` 指向 8.3 短路径时 `pg_dump` 无法写文件（把 `TEMP` 指到工作区后备份相关用例恢复）。
- `tests/architecture.test.ts` 与 `tests/migration-check.standalone.test.ts`：用 `git ls-files` 枚举文件，本机没有 git。

在 Linux/CI 或 `docs/deploy.md` 的 Docker 方式下这些用例才有意义；上线前建议在目标机器上跑一次 `npm test`。

## 10. 还需要你决定的事

1. **站名与域名**：现在叫「环球热点」，MCP 前缀 `globalpulse`。上线后 `PUBLIC_CATEGORIES`、`mcpPrefix`、类别 key 都不要再改。
2. **条款里的运营主体与联系邮箱**（`site/pages/*.md` 顶部表格）。
3. **信源增减**：新闻站的信源是长期维护的事。建议先跑一两周，看后台“信源”页的失败率与产出，把不稳定的源降频或暂停；俄罗斯官方与部分中东媒体目前没有可靠 RSS，需要时用 `web_list` 或 `json_list` 补（选择器在后台“试抓”里调）。
4. **门槛校准**：按第 7 节跑一遍，把结果写回 `industry/selection.ts`。
5. **图片代理流量**：新闻图片多，建议给 `DEPLOYMENT.imageUpstreamBudget` 设上限（例如 `{ mbPerMinute: 40, gbPerDay: 8 }`），避免被单张大图拖垮。
6. **可选的地区模块**：现在地区是主题标签（按地区筛选、按地区看主题页）。如果要做「按地区分栏的日报版面」，需要写一个模块，本次没有做。
7. **公开接口里的 `links.aihot` 字段**：这是框架的接口字段名（回到站内阅读页的链接），出现在 JSON、OpenAPI 文档和 llms.txt 的字段说明里，不是站名文案。要改成 `links.site` 之类属于接口 v5 变更：`packages/backend/src/publication/` 里 20 多处、OpenAPI、测试都要一起改，并且已接入的调用方会受影响。新站还没对外时改是安全的，但要作为一次单独的改动来做。
8. **`.env` 与部署**：本地冒烟用的 `.env`（5433 端口、开发免登录）已在交付前删除；线上按 `docs/deploy.md` 用 `node scripts/init-env.ts --llm-key …` 生成，并设 `SITE_URL`、`ADMIN_PASSWORD`；在大陆服务器上再设 `EGRESS_PROXY_URL`。