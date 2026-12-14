// 一键日报的流水线：抓取指定信源 → 补正文 → 预筛/两次评分/写作/结构化 → 归组 → 组一期日报。
// 只在这一次进程里跑，不启动 worker、不开定时任务，所以成本只取决于这次处理了多少条。
// 由 local/app.ps1 调用：node --env-file=.env local/daily.ts --count 60
import { readFileSync } from "node:fs";
import path from "node:path";
import { beijingAt, beijingDate } from "@aihot/contracts/time";
import { closeDb, sql } from "@aihot/backend/db";
import { REPO_ROOT } from "@aihot/backend/config";
import { stopBoss } from "@aihot/backend/jobs/queue";
import { collectSource } from "@aihot/backend/sources/collect";
import { extractArticleBody } from "@aihot/backend/content/extract";
import { processArticle } from "@aihot/backend/jobs/content";
import { groupArticle } from "@aihot/backend/events/group";
import { composeDaily } from "@aihot/backend/reports/compose";
import { EDITION_TIMES, SITE } from "@aihot/site";

interface Config {
  site: string;
  papersPerRun: number;
  sources: string[];
}

const args = process.argv.slice(2);
const flag = (name: string) => {
  const i = args.indexOf(`--${name}`);
  return i === -1 ? null : (args[i + 1] ?? null);
};
const config = JSON.parse(readFileSync(path.join(REPO_ROOT, "local/config.json"), "utf8")) as Config;
const limit = Number(flag("count") ?? config.papersPerRun);
const sources = (flag("sources")?.split(",") ?? config.sources).map((s) => s.trim()).filter(Boolean);
if (!Number.isInteger(limit) || limit < 1) throw new Error("--count 需要一个正整数");

/** 这一期日报的日期：窗口是（当天 08:00 前 24 小时）；现在已过 08:00 就算到明天那期。 */
function editionDate(now = new Date()): string {
  const today = beijingDate(now);
  const cutoff = beijingAt(today, EDITION_TIMES.daily);
  return now.getTime() >= cutoff.getTime() ? beijingDate(new Date(now.getTime() + 86_400_000)) : today;
}

async function usage(): Promise<{ calls: number; input: number; output: number }> {
  const [row] = await sql<{ calls: number; input: number; output: number }[]>`
    SELECT count(*)::int AS calls,
           coalesce(sum((usage->>'prompt_tokens')::int), 0)::int AS input,
           coalesce(sum((usage->>'completion_tokens')::int), 0)::int AS output
    FROM receipts WHERE status = 'completed'`;
  return row!;
}

try {
  const before = await usage();
  console.log(`信源：${sources.length} 个；本次最多处理 ${limit} 条`);

  let created = 0;
  for (const id of sources) {
    try {
      const result = await collectSource(id, { force: true });
      created += result.created;
      console.log(`  抓取 ${id}: 发现 ${result.found}，新增 ${result.created}`);
    } catch (error) {
      console.log(`  抓取 ${id} 失败：${(error as Error).message}`);
    }
  }
  console.log(`抓取完成，新增 ${created} 条`);

  const candidates = await sql<{ id: string; title: string; body_status: string }[]>`
    SELECT id, title, body_status FROM articles
    WHERE processing_state = 'new'
      AND NOT EXISTS (SELECT 1 FROM receipts r WHERE r.subject LIKE 'article:' || id || '@%')
    ORDER BY published_at DESC NULLS LAST
    LIMIT ${limit}`;
  console.log(`待处理 ${candidates.length} 条`);

  let processed = 0;
  let failed = 0;
  for (const row of candidates) {
    try {
      if (row.body_status !== "ok") await extractArticleBody(row.id);
      const outcome = await processArticle(row.id);
      if (outcome.state === "analyzed") {
        await groupArticle(row.id);
        processed += 1;
      } else {
        failed += 1;
        console.log(`  ${row.id} 未完成：${outcome.state}${outcome.retryAt ? `（重试于 ${outcome.retryAt.toISOString()}）` : ""}`);
      }
      const [published] = await sql<{ title: string; selected: boolean; score: string | null }[]>`
        SELECT title, selected, score FROM publications WHERE article_id = ${row.id}`;
      console.log(`  ${processed}/${candidates.length} ${published?.selected ? "入选" : "未入选"} ${published?.score ?? "-"} 分 · ${published?.title ?? row.title}`);
    } catch (error) {
      failed += 1;
      console.log(`  ${row.id} 出错：${(error as Error).message}`);
    }
  }

  const date = editionDate();
  const issue = await composeDaily(date, "一键日报");
  const [priced] = await sql<{ n: number }[]>`SELECT count(*)::int AS n FROM service_prices`;
  const after = await usage();
  const delta = { calls: after.calls - before.calls, input: after.input - before.input, output: after.output - before.output };
  console.log("\n—— 本次运行 ——");
  console.log(`处理 ${processed} 条、失败 ${failed} 条`);
  console.log(`模型调用 ${delta.calls} 次，输入 ${delta.input.toLocaleString()} / 输出 ${delta.output.toLocaleString()} tokens`);
  if (priced!.n === 0) console.log("（后台还没填模型单价，这里只给 token；填了之后每次调用会记 cost）");
  console.log(`日报 ${issue.key}：${issue.entries} 件要闻`);
  console.log(`${SITE.name}：${config.site}/daily/${issue.key}`);
  console.log(`总共：${config.site}`);
} finally {
  await stopBoss();
  await closeDb();
}