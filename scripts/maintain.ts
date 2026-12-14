// 数据生命周期：先把满 7 天的稿子压成轻量快照，再从 articles 里删掉。
//
//   node --env-file=.env scripts/maintain.ts            # 归档 + 清理
//   node --env-file=.env scripts/maintain.ts --dry      # 只报数，不动数据
//
// 为什么要快照：周报/月报和「点回去看原文」都依赖历史条目，但整篇正文长期留着会把库撑爆。
// 快照只留标题、中文摘要、方向、国家、来源和原文链接，一条不到 1KB。
import { closeDb, sql } from "@aihot/backend/db";
import { stopBoss } from "@aihot/backend/jobs/queue";

const KEEP_DAYS = 7;
const dry = process.argv.includes("--dry");

const [{ doomed }] = await sql<Array<{ doomed: number }>>`
  SELECT count(*)::int AS doomed FROM articles
  WHERE coalesce(published_at, created_at) < now() - ${`${KEEP_DAYS} days`}::interval`;

const [{ snapshots }] = await sql<Array<{ snapshots: number }>>`
  SELECT count(*)::int AS snapshots FROM archive_articles`;

console.log(`库里 ${snapshots} 条历史快照；本轮有 ${doomed} 篇稿件满 ${KEEP_DAYS} 天`);

if (dry || doomed === 0) {
  await stopBoss();
  await closeDb();
  process.exit(0);
}

try {
  const archived = await sql`
    INSERT INTO archive_articles (id, url, source, title, title_zh, summary_zh, topic, country, country_code, published_at)
    SELECT a.id, a.url, s.name, a.title, z.title_zh, z.summary_zh, z.topic, z.country, z.country_code,
           coalesce(a.published_at, a.created_at)
    FROM articles a
    JOIN sources s ON s.id = a.source_id
    LEFT JOIN article_zh z ON z.article_id = a.id
    WHERE coalesce(a.published_at, a.created_at) < now() - ${`${KEEP_DAYS} days`}::interval
    ON CONFLICT (id) DO NOTHING`;
  console.log(`归档 ${archived.count} 条快照`);

  // article_zh 靠外键级联删，不用单独处理。
  const removed = await sql`
    DELETE FROM articles
    WHERE coalesce(published_at, created_at) < now() - ${`${KEEP_DAYS} days`}::interval`;
  console.log(`清理 ${removed.count} 篇过期稿件，正文不再保留`);

  const [left] = await sql<Array<{ n: number }>>`SELECT count(*)::int AS n FROM articles`;
  console.log(`articles 现存 ${left.n} 篇（保留最近 ${KEEP_DAYS} 天）`);
} finally {
  await stopBoss();
  await closeDb();
}