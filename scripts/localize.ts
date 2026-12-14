// 用本地模型给最近的热点补中文：标题、一句摘要、方向标签。一次 8 篇，JSON 数组进、JSON 数组出。
//
//   node --env-file=.env scripts/localize.ts             # 最近 30 小时、最多 80 篇没翻译的
//   node --env-file=.env scripts/localize.ts --hours 72 --limit 200
//   node --env-file=.env scripts/localize.ts --retry     # 连已翻译的也重做
import { closeDb, sql } from "@aihot/backend/db";
import { stopBoss } from "@aihot/backend/jobs/queue";
import { codeOfName, countryPoint } from "../apps/api/src/lib/geo.ts";

const args = process.argv.slice(2);
const argOf = (name: string, fallback: string) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] ?? fallback : fallback;
};
const hours = Number(argOf("--hours", "30"));
const limit = Number(argOf("--limit", "80"));
const retry = args.includes("--retry");
const BATCH = 8;

const TOPICS = ["地缘冲突", "政治外交", "经济金融", "科技AI", "能源气候", "社会民生", "公共卫生", "其他"];

const SYSTEM = `你是「环球热点」的中文编辑。输入是一组外媒标题和摘要，你要为每一条写出：
1. titleZh：中文标题，20 字上下，陈述事实，不夸张，不加书名号或引号。
2. summaryZh：一句中文摘要，40–70 字，只写材料里给出的事实，不补数字、不补因果、不评论。
3. topic：从这些里选一个最贴近的——${TOPICS.join("、")}。
4. country：这条新闻主要发生在哪个国家或地区，写 ISO-3166 两位代码（大写），例如 CN、US、GB、IL、IR、UA、RU、JP。跨国议题（全球气候、联合国会议）写议题最集中的地点；实在判断不了写 ""，不要猜。
5. countryName：上面对应国家的中文名，例如 中国、美国、英国。

规则：
- 原文是中文的，titleZh 照抄原题即可，summaryZh 可以更短。
- 材料里没有的信息一律不写；不确定就写得保守。
- 只输出一个 JSON 对象：{"items":[{"id":"…","titleZh":"…","summaryZh":"…","topic":"…","country":"…","countryName":"…"}]}，items 顺序与输入一致、条数与输入相同。`;

interface Row {
  id: string;
  title: string;
  excerpt: string | null;
}

interface Item {
  id: string;
  titleZh: string;
  summaryZh: string;
  topic: string;
  country: string | null;
  countryCode: string | null;
}

async function callModel(rows: Row[]): Promise<Item[]> {
  const baseUrl = (process.env.LLM_BASE_URL ?? "").replace(/\/$/, "");
  const model = process.env.LLM_MODEL ?? "";
  const input = rows.map((r, i) => `${i + 1}. id=${r.id}\n标题：${r.title}\n摘要：${(r.excerpt ?? "").slice(0, 400) || "（无）"}`).join("\n\n");
  const body = {
    model,
    messages: [{ role: "system", content: SYSTEM }, { role: "user", content: input }],
    temperature: 0.2,
    max_tokens: 1600,
    response_format: { type: "json_object" },
    reasoning_effort: "none",
  };
  const res = await fetch(`${baseUrl}/chat/completions`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(300_000),
  });
  if (!res.ok) throw new Error(`模型 ${res.status}: ${(await res.text()).slice(0, 200)}`);
  const data = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
  const raw = data.choices?.[0]?.message?.content ?? "";
  let parsed: unknown;
  try {
    const start = raw.search(/[[{]/);
    parsed = JSON.parse(raw.slice(start, raw.lastIndexOf(raw.slice(start, start + 1) === "[" ? "]" : "}") + 1));
  } catch {
    throw new Error(`输出不是 JSON：${raw.slice(0, 160)}`);
  }
  const list = Array.isArray(parsed) ? parsed : ((parsed as { items?: unknown[] }).items ?? []);
  return (list as Array<Record<string, unknown>>).map((item, i) => {
    const summaryZh = String(item.summaryZh ?? item.summary_zh ?? "").trim();
    const rawCode = String(item.country ?? "").trim().toUpperCase();
    const code = /^[A-Z]{2}$/.test(rawCode) && countryPoint(rawCode) ? rawCode : codeOfName(String(item.countryName ?? ""));
    return {
      id: String(item.id ?? rows[i]?.id ?? ""),
      titleZh: String(item.titleZh ?? item.title_zh ?? "").trim(),
      // 「暂无摘要」这种占位话术不写库，让页面回落到原文摘要。
      summaryZh: /暂无|无摘要|未能提供|material.*not/i.test(summaryZh) ? "" : summaryZh,
      topic: TOPICS.includes(String(item.topic)) ? String(item.topic) : "其他",
      // 查不到坐标的国家不落点，宁缺勿编。
      countryCode: code,
      country: code ? countryPoint(code)!.name : null,
    };
  }).filter((x) => x.id && x.titleZh);
}

try {
  const rows = await sql<Row[]>`
    SELECT a.id, a.title, a.excerpt
    FROM articles a
    ${retry ? sql`` : sql`LEFT JOIN article_zh z ON z.article_id = a.id`}
    WHERE coalesce(a.published_at, a.created_at) > now() - ${`${hours} hours`}::interval
      ${retry ? sql`` : sql`AND z.article_id IS NULL`}
    ORDER BY coalesce(a.published_at, a.created_at) DESC
    LIMIT ${limit}`;
  console.log(`待处理 ${rows.length} 篇`);
  let done = 0;
  for (let i = 0; i < rows.length; i += BATCH) {
    const batch = rows.slice(i, i + BATCH);
    const started = performance.now();
    try {
      const out = await callModel(batch);
      for (const item of out) {
        await sql`
          INSERT INTO article_zh (article_id, title_zh, summary_zh, topic, country, country_code, model)
          VALUES (${item.id}, ${item.titleZh}, ${item.summaryZh}, ${item.topic}, ${item.country}, ${item.countryCode}, ${process.env.LLM_MODEL ?? ""})
          ON CONFLICT (article_id) DO UPDATE
            SET title_zh = excluded.title_zh, summary_zh = excluded.summary_zh, topic = excluded.topic,
                country = excluded.country, country_code = excluded.country_code, model = excluded.model`;
        done += 1;
        console.log(`✓ ${item.titleZh}  [${item.topic}]`);
      }
      console.log(`  批次 ${i / BATCH + 1}: ${out.length} 篇 ${Math.round(performance.now() - started)}ms`);
    } catch (error) {
      console.log(`✗ 批次 ${i / BATCH + 1}: ${(error as Error).message}`);
    }
  }
  console.log(`完成 ${done} 篇`);
} finally {
  await stopBoss();
  await closeDb();
}
