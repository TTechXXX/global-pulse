// 实时热点流 + 对话式方向切换（「环球热点」自用接口，不在 /api/site 或 /v1 的契约里）。
//
// GET  /api/live?kw=金融,finance&topic=经济金融&hours=48&limit=60
// POST /api/live/chat  {message, kw, topic}
//
// 左边列表和右边对话共用一个数据源：对话只负责把用户的一句话翻成一组检索词和方向标签，
// 再回到同一张表里取数，不重新采集、不改站点其它页面。
// 中文由本地模型离线补好（scripts/localize.ts → article_zh），所以中文提问能直接命中中文标题和方向。
import type { FastifyInstance } from "fastify";
import { sql } from "@aihot/backend/db";
import { countryPoint } from "../lib/geo.ts";

interface LiveRow {
  id: string;
  title: string;
  title_zh: string | null;
  summary_zh: string | null;
  topic: string | null;
  country: string | null;
  country_code: string | null;
  url: string;
  source: string;
  source_id: string;
  published_at: string | null;
  excerpt: string | null;
}

interface Filters {
  keywords: string[];
  topics: string[];
  hours: number;
  countries: string[];
}

const MAX_KEYWORDS = 8;
export const TOPICS = ["地缘冲突", "政治外交", "经济金融", "科技AI", "能源气候", "社会民生", "公共卫生", "其他"];

/** 「金融,finance，市场」→ ['金融','finance','市场']；去空、去重、限长。 */
export function parseKeywords(raw: string | null | undefined): string[] {
  if (!raw) return [];
  const parts = raw.split(/[,，\s]+/).map((s) => s.trim()).filter(Boolean);
  const seen = new Set<string>();
  const out: string[] = [];
  for (const p of parts) {
    const key = p.toLowerCase();
    if (key.length < 2 || key.length > 40 || seen.has(key)) continue;
    seen.add(key);
    out.push(p);
    if (out.length >= MAX_KEYWORDS) break;
  }
  return out;
}

/** 「US, cn」→ ['US','CN']，只留地球上有坐标的国家，避免筛出空列表。 */
export function parseCountries(raw: string | null | undefined): string[] {
  if (!raw) return [];
  const out: string[] = [];
  for (const part of raw.split(/[,，\s]+/)) {
    const code = part.trim().toUpperCase();
    if (code && countryPoint(code) && !out.includes(code)) out.push(code);
    if (out.length >= 5) break;
  }
  return out;
}

/** 方向标签白名单：只留库里真有的那几个，避免模型随手造一个筛出空列表。 */
export function parseTopics(raw: string | null | undefined): string[] {
  if (!raw) return [];
  return raw
    .split(/[,，\s]+/)
    .map((s) => s.trim())
    .filter((s) => TOPICS.includes(s))
    .slice(0, 3);
}

/** 关键词命中：中文标题、中文摘要、方向标签、原题、摘要、正文任一包含即算；多词为「或」。 */
async function loadItems(filters: Filters, limit: number): Promise<LiveRow[]> {
  const { keywords, topics } = filters;
  const countries = filters.countries ?? [];
  const windowHours = Math.max(1, Math.min(filters.hours || 48, 24 * 30));
  // 单条正则代替多次 ILIKE：一个参数、一次扫描，也不用把 OR 拼进 SQL。
  const rx = keywords.map((k) => k.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|");
  const topicRx = topics.join("|");

  const columns = sql`
    SELECT a.id, a.title, z.title_zh, z.summary_zh, z.topic, z.country, z.country_code, a.url,
           s.name AS source, s.id AS source_id,
           to_char(coalesce(a.published_at, a.created_at) AT TIME ZONE 'Asia/Shanghai', 'MM-DD HH24:MI') AS published_at,
           a.excerpt
    FROM articles a
    JOIN sources s ON s.id = a.source_id
    LEFT JOIN article_zh z ON z.article_id = a.id
    WHERE coalesce(a.published_at, a.created_at) > now() - ${`${windowHours} hours`}::interval`;

  const countryRx = countries.join("|");

  if (rx.length === 0 && topicRx.length === 0 && countryRx.length === 0) {
    return await sql<LiveRow[]>`
      ${columns}
      ORDER BY coalesce(a.published_at, a.created_at) DESC
      LIMIT ${limit}`;
  }

  // 有关键词时按关键词，同时命中方向标签算强命中；只有方向时按方向。
  // 标题命中的排在前面，只在正文里提了一嘴的排后面——库里正文很长，不加这层排序噪声会盖住正题。
  const titleHit = rx.length ? sql`(z.title_zh ~* ${rx} OR a.title ~* ${rx} OR coalesce(z.topic, '') ~* ${rx})` : sql`false`;
  const keywordClause = rx.length
    ? sql`AND (${titleHit}
             OR coalesce(z.summary_zh, '') ~* ${rx}
             OR a.title ~* ${rx} OR coalesce(a.excerpt, '') ~* ${rx}
             OR coalesce(a.body_text, '') ~* ${rx})`
    : sql``;
  const topicClause = topicRx.length ? sql`AND coalesce(z.topic, '') ~* ${topicRx}` : sql``;
  const countryClause = countryRx.length ? sql`AND coalesce(z.country_code, '') ~* ${countryRx}` : sql``;

  return await sql<LiveRow[]>`
    ${columns}
    ${keywordClause}
    ${topicClause}
    ${countryClause}
    ORDER BY CASE WHEN ${titleHit} THEN 0 ELSE 1 END, coalesce(a.published_at, a.created_at) DESC
    LIMIT ${limit}`;
}

/** 左栏上方的方向切换条：给出每个方向当前窗口内还有多少条，前端才敢显示。 */
async function loadTopics(hours: number): Promise<Array<{ topic: string; count: number }>> {
  const windowHours = Math.max(1, Math.min(hours || 48, 24 * 30));
  const rows = await sql<Array<{ topic: string; count: number }>>`
    SELECT z.topic, count(*)::int AS count
    FROM article_zh z JOIN articles a ON a.id = z.article_id
    WHERE coalesce(a.published_at, a.created_at) > now() - ${`${windowHours} hours`}::interval
    GROUP BY z.topic
    ORDER BY count DESC`;
  return rows;
}

const PLAN_SYSTEM = `你是「环球热点」的检索规划器。用户在右侧对话框里说想看什么，你要把它翻成一组能在本地新闻库里跑的检索条件。

- keywords：中英双语混给（库里中英文信源都有），只给名词或短语，4-8 个。例：「今天看金融」→ ["金融","finance","央行","central bank","利率","interest rate","汇率","currency"]；「只看中东局势」→ ["中东","Middle East","以色列","Israel","加沙","Gaza","伊朗","Iran"]。
- topics：方向标签，从这几个里选 0-2 个——__TOPICS__。宽方向（金融、科技、中东）用它兜底；问得很具体（某个人名、某个事件）时留空数组。
- countries：用户明确点了国家或地区时给 ISO-3166 两位代码（大写，如 US、CN、IL、IR、GB），0-3 个；用户说的是地区概念（中东、欧洲、东南亚）时留空数组，靠 keywords 命中。
- hours：时间窗小时数，默认 48；「今天」用 24；「本周」用 168；「全部」「最新」「不限」时 keywords 和 topics 都返回空数组、hours 用 168。
- 只输出 JSON，不要解释：{"keywords":["…"],"topics":["…"],"countries":["…"],"hours":48}`;

const REPLY_SYSTEM = `你是「环球热点」的编辑。用户刚要求看一个新方向，系统已经按这个方向从本地新闻库筛出了稿件，你要用一句到两句话介绍：

- 第一句：镜头切到了什么方向、筛出多少条。
- 第二句：从给出的标题里挑一条最值得注意的点出来，说它发生了什么（只许用标题和摘要里写明的事实，不补数字、不推测因果、不评论）。
- 筛出 0 条时，直说「这个方向暂时没有稿件，可以把时间窗放宽到本周，或换个说法」，并且不要编造任何标题。
- 全文不超过 80 字，不要罗列多条，不要加粗、不要引号、不要 markdown。

只输出 JSON：{"reply":"…"}`;

interface ChatBody {
  message?: string;
  kw?: string;
  topic?: string;
  history?: Array<{ role: string; content: string }>;
}

interface Plan {
  keywords: string[];
  topics: string[];
  countries: string[];
  hours: number;
}

async function chatJson<T>(messages: Array<{ role: string; content: string }>, maxTokens: number): Promise<T> {
  const baseUrl = (process.env.LLM_BASE_URL ?? "").replace(/\/$/, "");
  const model = process.env.LLM_MODEL ?? "";
  if (!baseUrl || !model) throw new Error("LLM_BASE_URL / LLM_MODEL 未配置");
  const res = await fetch(`${baseUrl}/chat/completions`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      model,
      messages,
      temperature: 0.2,
      max_tokens: maxTokens,
      response_format: { type: "json_object" },
      // Ollama 的 /v1 只认这个开关；用 chat_template_kwargs 关不掉思考，会把 token 全烧在 reasoning 里。
      reasoning_effort: "none",
    }),
    signal: AbortSignal.timeout(180_000),
  });
  if (!res.ok) throw new Error(`模型返回 ${res.status}: ${(await res.text()).slice(0, 200)}`);
  const data = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
  const raw = data.choices?.[0]?.message?.content ?? "";
  const start = raw.indexOf("{");
  const end = raw.lastIndexOf("}");
  return JSON.parse(raw.slice(start, end + 1)) as T;
}

/** 第一遍：只做检索规划，不写话。快、短，也便于把结果先查出来。 */
async function planDirection(body: ChatBody): Promise<Plan> {
  const parsed = await chatJson<{ keywords?: unknown; topics?: unknown; countries?: unknown; hours?: unknown }>(
    [
      { role: "system", content: PLAN_SYSTEM.replace("__TOPICS__", TOPICS.join("、")) },
      ...(body.history ?? [])
        .slice(-4)
        .map((m) => ({ role: m.role === "assistant" ? "assistant" : "user", content: String(m.content).slice(0, 300) })),
      {
        role: "user",
        content: `用户这句话：${body.message ?? ""}\n当前检索词：${body.kw || "（无）"}\n当前方向：${body.topic || "（无）"}`,
      },
    ],
    300,
  );
  const keywords = Array.isArray(parsed.keywords) ? parsed.keywords.map((k) => String(k)).filter(Boolean) : [];
  const topics = Array.isArray(parsed.topics) ? parsed.topics.map((k) => String(k)).filter(Boolean) : [];
  const countries = Array.isArray(parsed.countries) ? parsed.countries.map((k) => String(k)).filter(Boolean) : [];
  const hours = Number(parsed.hours);
  return {
    keywords: parseKeywords(keywords.join(",")),
    topics: parseTopics(topics.join(",")),
    countries: parseCountries(countries.join(",")),
    hours: Number.isFinite(hours) ? Math.max(1, Math.min(hours, 720)) : 48,
  };
}

/** 第二遍：拿真实检索结果写那两句介绍，避免模型凭空说「列表里没有」。 */
async function writeReply(body: ChatBody, plan: Plan, items: LiveRow[]): Promise<string> {
  const listing = items
    .slice(0, 10)
    .map((r, i) => `${i + 1}. [${r.source}] ${r.title_zh || r.title}${r.summary_zh ? ` —— ${r.summary_zh}` : ""}`)
    .join("\n");
  const parsed = await chatJson<{ reply?: string }>(
    [
      { role: "system", content: REPLY_SYSTEM },
      {
        role: "user",
        content: `用户要求：${body.message ?? ""}\n检索词：${plan.keywords.join("、") || "（无）"}\n方向：${plan.topics.join("、") || "（无）"}\n国家：${plan.countries.join("、") || "（不限）"}\n筛出 ${items.length} 条，前几条是：\n${listing || "（空）"}`,
      },
    ],
    300,
  );
  return String(parsed.reply ?? "").trim() || "已按这个方向筛选。";
}
export function registerLive(app: FastifyInstance) {
  app.get("/api/live", async (req, reply) => {
    const q = req.query as { kw?: string; topic?: string; country?: string; hours?: string; limit?: string };
    const keywords = parseKeywords(q.kw);
    const topics = parseTopics(q.topic);
    const countries = parseCountries(q.country);
    const hours = Number(q.hours ?? 48) || 48;
    const limit = Math.min(Math.max(Number(q.limit ?? 60) || 60, 1), 200);
    const items = await loadItems({ keywords, topics, countries, hours }, limit);
    return reply.header("Cache-Control", "no-store").send({
      items,
      keyword: keywords.join(","),
      topic: topics.join(","),
      country: countries.join(","),
      hours,
      count: items.length,
    });
  });

  /** 地球红点：按国家聚合窗口内的稿件数，坐标由 geo.ts 给。 */
  app.get("/api/live/geo", async (req, reply) => {
    const q = req.query as { hours?: string };
    const windowHours = Math.max(1, Math.min(Number(q.hours ?? 48) || 48, 24 * 30));
    const rows = await sql<Array<{ code: string; name: string | null; count: number }>>`
      SELECT z.country_code AS code, max(z.country) AS name, count(*)::int AS count
      FROM article_zh z JOIN articles a ON a.id = z.article_id
      WHERE z.country_code IS NOT NULL
        AND coalesce(a.published_at, a.created_at) > now() - ${`${windowHours} hours`}::interval
      GROUP BY z.country_code
      ORDER BY count DESC`;
    const points = rows
      .map((row) => {
        const point = countryPoint(row.code);
        if (!point) return null;
        return { code: point.code, name: row.name ?? point.name, count: row.count, lat: point.lat, lon: point.lon };
      })
      .filter((x): x is { code: string; name: string; count: number; lat: number; lon: number } => x !== null);
    return reply.header("Cache-Control", "no-store").send({ hours: windowHours, points, total: points.reduce((s, p) => s + p.count, 0) });
  });

  app.get("/api/live/topics", async (req, reply) => {
    const q = req.query as { hours?: string };
    const hours = Number(q.hours ?? 48) || 48;
    return reply.header("Cache-Control", "no-store").send({ topics: TOPICS, counts: await loadTopics(hours) });
  });

  /** 运维和页面顶部用的一行体检：窗口内多少稿、多少已出中文、覆盖几个方向。 */
  app.get("/api/live/stats", async (req, reply) => {
    const q = req.query as { hours?: string };
    const windowHours = Math.max(1, Math.min(Number(q.hours ?? 48) || 48, 24 * 30));
    const rows = await sql<Array<{ articles: number; localized: number; topics: number }>>`
      SELECT count(*)::int AS articles,
             count(z.article_id)::int AS localized,
             count(DISTINCT z.topic)::int AS topics
      FROM articles a
      LEFT JOIN article_zh z ON z.article_id = a.id
      WHERE coalesce(a.published_at, a.created_at) > now() - ${`${windowHours} hours`}::interval`;
    return reply.header("Cache-Control", "no-store").send({ hours: windowHours, ...rows[0] });
  });

  app.post("/api/live/chat", async (req, reply) => {
    try {
      const body = (req.body ?? {}) as ChatBody;
      const message = String(body.message ?? "").trim();
      if (!message) return reply.code(400).send({ error: "message 不能为空" });
      const plan = await planDirection(body);
      const items = await loadItems({ keywords: plan.keywords, topics: plan.topics, countries: plan.countries, hours: plan.hours }, 80);
      let text: string;
      try {
        text = await writeReply(body, plan, items);
      } catch {
        // 写话失败不该让整次切换失败：方向已经算出来了，前端照样能换列表。
        text = `已把镜头切到「${body.message}」，筛出 ${items.length} 条。`;
      }
      return reply.header("Cache-Control", "no-store").send({
        reply: text,
        keywords: plan.keywords,
        topics: plan.topics,
        countries: plan.countries,
        hours: plan.hours,
        keyword: plan.keywords.join(","),
        topic: plan.topics.join(","),
        country: plan.countries.join(","),
        items,
        count: items.length,
      });
    } catch (error) {
      req.log.error({ err: error }, "live chat failed");
      return reply.code(503).send({ error: `对话失败：${(error as Error).message}` });
    }
  });
}
