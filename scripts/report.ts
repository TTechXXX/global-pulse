// 生成周报/月报（命令行 / 计划任务用）。
//
//   node --env-file=.env scripts/report.ts --kind weekly
//   node --env-file=.env scripts/report.ts --kind monthly --force
import { closeDb } from "@aihot/backend/db";
import { stopBoss } from "@aihot/backend/jobs/queue";
import { generateReport } from "../apps/api/src/lib/report-gen.ts";

const args = process.argv.slice(2);
const kind = (args.includes("--kind") ? args[args.indexOf("--kind") + 1] : "weekly") as "weekly" | "monthly";
const force = args.includes("--force");
const start = args.includes("--start") ? args[args.indexOf("--start") + 1] : undefined;
const end = args.includes("--end") ? args[args.indexOf("--end") + 1] : undefined;

try {
  const started = performance.now();
  const report = await generateReport(kind, { force, start, end });
  if (!report) {
    console.log(`${kind}: 该周期没有条目，跳过`);
  } else {
    console.log(`${kind}: ${report.title} · ${report.item_count} 条 · ${report.body_md.length} 字 · ${Math.round(performance.now() - started)}ms`);
  }
} catch (error) {
  console.log(`${kind}: 未生成 —— ${(error as Error).message}`);
  process.exitCode = 1;
} finally {
  await stopBoss();
  await closeDb();
}