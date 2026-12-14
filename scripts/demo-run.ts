// Bounded local demo: analyze a handful of already-fetched articles, group them into events,
// then compose today's daily edition. Keeps the model spend small on purpose, and skips articles
// whose paid answers a killed worker left in flight (their receipts need ops.recover first).
// Run: node --env-file=.env scripts/demo-run.ts [howMany]
import { closeDb, sql } from "@aihot/backend/db";
import { stopBoss } from "@aihot/backend/jobs/queue";
import { analyzeArticle } from "@aihot/backend/editorial/analyze";
import { groupArticle } from "@aihot/backend/events/group";
import { composeDaily, dueDaily } from "@aihot/backend/reports/compose";

const limit = Number(process.argv[2] ?? 8);
if (!Number.isInteger(limit) || limit < 1) throw new Error("usage: demo-run.ts [howMany]");

try {
  const rows = await sql<{ id: string; title: string; source_name: string }[]>`
    SELECT a.id, a.title, s.name AS source_name
    FROM articles a JOIN sources s ON s.id = a.source_id
    WHERE a.processing_state = 'new'
      AND a.body_status = 'ok' AND a.body_text IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM receipts r WHERE r.subject LIKE 'article:' || a.id || '@%')
    ORDER BY a.published_at DESC NULLS LAST
    LIMIT ${limit}`;
  console.log(`picked ${rows.length} articles`);
  for (const row of rows) {
    try {
      const result = await analyzeArticle(row.id);
      const output = result?.output;
      console.log(`analyzed ${row.id} [${row.source_name}] score=${output?.score ?? "-"} selected=${output?.selected ?? "-"} :: ${output?.titleZh ?? row.title}`);
      const grouped = await groupArticle(row.id);
      console.log(`  grouped: ${grouped.verdict} fact=${grouped.factId ?? "-"} story=${grouped.storyId ?? "-"}`);
    } catch (error) {
      console.log(`  skipped ${row.id}: ${(error as Error).message}`);
    }
  }
  const date = dueDaily(new Date());
  const daily = await composeDaily(date, "本地演示");
  console.log(`daily ${daily.key}: ${daily.entries} entries`);
} finally {
  await stopBoss();
  await closeDb();
}