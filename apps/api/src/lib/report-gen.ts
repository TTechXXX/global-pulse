// 周报/月报生成。思路：模型只写「判断和串联」，所有数字和链接由程序从库里算、拼，
// 这样报告里不会出现编造的条数，链接也一定是原文地址。
//
// 周期口径：周报按自然周（周一 00:00 到周一 00:00，北京时间）；月报按上一个自然月。
import { sql } from "@aihot/backend/db";

export type ReportKind = "weekly" | "monthly";

export interface ReportRow {
  id: string;
  kind: ReportKind;
  period_start: string;
  period_end: string;
  title: string;
  body_md: string;
  item_count: number;
  model: string | null;
  meta: Record<string, unknown> | null;
  created_at: string;
}

interface Item {
  id: string;
  title: string;
  title_zh: string | null;
  summary_zh: string | null;
  topic: string | null;
  country: string | null;
  country_code: string | null;
  url: string;
  source: string | null;
  published_at: string;
}

const DAY = 86_400_000;

/** 上个自然周：[上周一 00:00, 本周一 00:00)。 */
export function weeklyPeriod(now = new Date()): { start: string; end: string } {
  const shanghai = new Date(now.toLocaleString("en-US", { timeZone: "Asia/Shanghai" }));
  const monday = new Date(shanghai);
  const dow = (shanghai.getDay() + 6) % 7; // 周一=0
  monday.setDate(shanghai.getDate() - dow);
  monday.setHours(0, 0, 0, 0);
  const start = new Date(monday.getTime() - 7 * DAY);
  return { start: ymd(start), end: ymd(monday) };
}

/** 上一个自然月：[上月 1 日, 本月 1 日)。 */
export function monthlyPeriod(now = new Date()): { start: string; end: string } {
  const shanghai = new Date(now.toLocaleString("en-US", { timeZone: "Asia/Shanghai" }));
  const first = new Date(shanghai.getFullYear(), shanghai.getMonth(), 1);
  const start = new Date(shanghai.getFullYear(), shanghai.getMonth() - 1, 1);
  return { start: ymd(start), end: ymd(first) };
}

function ymd(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

/** 区间内的条目：先看还没被清理的 articles，再补 archive_articles 里的快照，按 id 去重。 */
async function loadItems(start: string, end: string): Promise<Item[]> {
  const rows = await sql<Item[]>`
    WITH merged AS (
      SELECT a.id, a.title, z.title_zh, z.summary_zh, z.topic, z.country, z.country_code,
             a.url, s.name AS source, coalesce(a.published_at, a.created_at) AS published_at
      FROM articles a
      JOIN sources s ON s.id = a.source_id
      LEFT JOIN article_zh z ON z.article_id = a.id
      WHERE coalesce(a.published_at, a.created_at) >= ${start}::timestamptz
        AND coalesce(a.published_at, a.created_at) < ${end}::timestamptz
      UNION ALL
      SELECT x.id, x.title, x.title_zh, x.summary_zh, x.topic, x.country, x.country_code,
             x.url, x.source, coalesce(x.published_at, x.archived_at) AS published_at
      FROM archive_articles x
      WHERE coalesce(x.published_at, x.archived_at) >= ${start}::timestamptz
        AND coalesce(x.published_at, x.archived_at) < ${end}::timestamptz
    )
    SELECT DISTINCT ON (id) * FROM merged ORDER BY id, published_at DESC`;
  return rows.sort((a, b) => String(b.published_at).localeCompare(String(a.published_at)));
}

/** 这个区间是不是真的有连续 28 天左右的数据（月报要有这个才出）。 */
async function coverageDays(start: string, end: string): Promise<number> {
  const rows = await sql<Array<{ d: string }>>`
    SELECT DISTINCT to_char(coalesce(published_at, archived_at) AT TIME ZONE 'Asia/Shanghai', 'YYYY-MM-DD') AS d
    FROM archive_articles
    WHERE coalesce(published_at, archived_at) >= ${start}::timestamptz
      AND coalesce(published_at, archived_at) < ${end}::timestamptz`;
  return rows.length;
}

/** pg 把 timestamptz 给成 Date；直接 String() 会变成「Mon Dec 14」，这里统一成 YYYY-MM-DD。 */
function dayOf(value: unknown): string {
  const date = value instanceof Date ? value : new Date(String(value));
  return Number.isNaN(date.getTime()) ? "" : date.toISOString().slice(0, 10);
}

function countBy(items: Item[], pick: (item: Item) => string | null): Array<[string, number]> {
  const map = new Map<string, number>();
  for (const item of items) {
    const key = pick(item);
    if (!key) continue;
    map.set(key, (map.get(key) ?? 0) + 1);
  }
  return [...map.entries()].sort((a, b) => b[1] - a[1]);
}

/** 条目编号：正文里模型写 [3]，最后统一替换成真实原文链接。 */
function numbered(items: Item[], limit: number): { lines: string; index: Map<number, Item> } {
  const index = new Map<number, Item>();
  const picked = items.slice(0, limit);
  const lines = picked
    .map((item, i) => {
      const n = i + 1;
      index.set(n, item);
      const summary = item.summary_zh ? ` —— ${item.summary_zh}` : "";
      return `[${n}] ${item.title_zh || item.title}${summary}（${item.source ?? "未知来源"}｜${item.topic ?? "未分类"}｜${item.country ?? "地区不明"}）`;
    })
    .join("\n");
  return { lines, index };
}

async function callModel(system: string, user: string, maxTokens: number): Promise<string> {
  const baseUrl = (process.env.LLM_BASE_URL ?? "").replace(/\/$/, "");
  const model = process.env.LLM_MODEL ?? "";
  if (!baseUrl || !model) throw new Error("LLM_BASE_URL / LLM_MODEL 未配置");
  const res = await fetch(`${baseUrl}/chat/completions`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      model,
      messages: [
        { role: "system", content: system },
        { role: "user", content: user },
      ],
      temperature: 0.3,
      max_tokens: maxTokens,
      reasoning_effort: "none",
    }),
    signal: AbortSignal.timeout(600_000),
  });
  if (!res.ok) throw new Error(`模型返回 ${res.status}: ${(await res.text()).slice(0, 200)}`);
  const data = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
  return (data.choices?.[0]?.message?.content ?? "").trim();
}

const SOFT_RULES = `硬规则：
- 只能使用我给你编号的条目，不许补背景知识、不许编数字、不许猜原因。
- 每提到某个条目，就在句末标出它的编号，例如「……（[12]）」。不要自己造 Markdown 链接。
- 不要写总标题，不要写「结语」「总结」这类收尾段。
- 中文书面语，克制，不煽情，不用「震惊」「重磅」这类词。`;

/** 生成一份报告并落库。返回 null 表示数据不够（月报未满 28 天）。 */
export async function generateReport(
  kind: ReportKind,
  opts: { force?: boolean; start?: string; end?: string } = {},
): Promise<ReportRow | null> {
  const auto = kind === "weekly" ? weeklyPeriod() : monthlyPeriod();
  // start/end 只给验证和补算用；正常路径一律按自然周期。
  const period = { start: opts.start ?? auto.start, end: opts.end ?? auto.end };
  const items = await loadItems(period.start, period.end);
  if (items.length === 0) return null;

  if (kind === "monthly") {
    const days = await coverageDays(period.start, period.end);
    if (days < 28 && !opts.force && !opts.start) {
      throw new Error(`本月只有 ${days} 天有归档数据，不满 28 天，月报先不出（需要可用 --force）`);
    }
  }

  const topics = countBy(items, (i) => i.topic);
  const countries = countBy(items, (i) => i.country);
  const { lines, index } = numbered(items, kind === "weekly" ? 60 : 80);
  const statsLine = `共 ${items.length} 条；方向分布：${topics.map(([k, n]) => `${k} ${n}`).join("、")}；国家分布前八：${countries.slice(0, 8).map(([k, n]) => `${k} ${n}`).join("、")}`;

  let markdown: string;
  if (kind === "weekly") {
    markdown = await callModel(
      `你是一家机构内部简报的国际新闻编辑，负责写每周一期的「环球热点周报」。${SOFT_RULES}

结构（用 ## 二级标题，严格按这个顺序）：
## 本周概览
150 字以内，说清这一周世界的主线是什么，点出 2-3 个最该记住的事实，都要标编号。
## 分方向
对每个条目数 ≥3 的方向写一小段（2-3 句）：这个方向本周发生了什么、往哪个方向走。方向名用 ### 三级标题。
## 值得盯的三件事
三个 bullet，每条一句，写清「什么事 + 为什么值得继续看」，都要标编号。`,
      `周期：${period.start} 至 ${period.end}（北京时间）
${statsLine}

编号条目：
${lines || "（空）"}`,
      2200,
    );
  } else {
    const weeklies = await sql<Array<{ period_start: string; body_md: string }>>`
      SELECT period_start, body_md FROM pulse_reports
      WHERE kind = 'weekly' AND period_start >= ${period.start}::date AND period_start < ${period.end}::date
      ORDER BY period_start`;
    const weeklyDigest = weeklies
      .map((w) => `— ${String(w.period_start).slice(0, 10)} 那一周：\n${w.body_md.slice(0, 1200)}`)
      .join("\n\n");

    markdown = await callModel(
      `你是一家机构内部简报的国际新闻主编，负责写「环球热点月报」，把四周的周报合成一份月度判断。${SOFT_RULES}

结构（## 二级标题，严格按这个顺序）：
## 月度走势
200 字以内：这个月世界的主线是什么，和四周前比变在哪里。
## 各方向的变化
对条目数 ≥10 的方向写一小段，说清这个月它是升温还是降温、依据是什么（可以引用周报里的判断，但要标编号）。
## 三个趋势判断
三个 bullet，每条一句半，必须落在条目能支撑的范围内；没把握就写「暂无足够条目支撑」，不要硬编。`,
      `周期：${period.start} 至 ${period.end}（北京时间）
${statsLine}

本月的周报摘录：
${weeklyDigest || "（本月还没有生成周报，只能依据编号条目写）"}

编号条目（本月最近的一批）：
${lines || "（空）"}`,
      2400,
    );
  }

  // 程序拼附录：只列真实条目和真实链接，模型碰不到这一段。
  const appendix = [
    "",
    "---",
    "",
    `**本期条目（共 ${items.length} 条，按时间倒序列前 ${Math.min(items.length, 80)} 条，均附原文链接）**`,
    "",
    ...[...index.entries()].map(([n, item]) => {
      const when = dayOf(item.published_at);
      return `- ${item.title_zh || item.title} · ${item.source ?? "未知来源"} · ${when} · [原文](${item.url})`;
    }),
  ].join("\n");

  const linked = `${markdown}\n${appendix}`.replace(/\[(\d+)\]/g, (whole, n) => {
    const item = index.get(Number(n));
    return item ? `[${n}](${item.url})` : whole;
  });

  const title =
    kind === "weekly"
      ? `${period.start} — ${period.end} 环球热点周报`
      : `${period.start.slice(0, 7)} 环球热点月报`;

  const id = `${kind}-${period.start}`;
  const rows = await sql<ReportRow[]>`
    INSERT INTO pulse_reports (id, kind, period_start, period_end, title, body_md, item_count, model, meta)
    VALUES (${id}, ${kind}, ${period.start}::date, ${period.end}::date, ${title}, ${linked}, ${items.length},
            ${process.env.LLM_MODEL ?? ""},
            ${sql.json({ topics, countries: countries.slice(0, 20), stats: statsLine })})
    ON CONFLICT (kind, period_start) DO UPDATE
      SET title = excluded.title, body_md = excluded.body_md, item_count = excluded.item_count,
          model = excluded.model, meta = excluded.meta, created_at = now()
    RETURNING *`;
  return rows[0];
}

export async function listReports(limit = 24): Promise<ReportRow[]> {
  return await sql<ReportRow[]>`
    SELECT * FROM pulse_reports ORDER BY period_start DESC, kind LIMIT ${limit}`;
}

export async function getReport(id: string): Promise<ReportRow | null> {
  const rows = await sql<ReportRow[]>`SELECT * FROM pulse_reports WHERE id = ${id}`;
  return rows[0] ?? null;
}