// Composes the daily issue whose window covers the articles just analyzed, then prints the page address.
// Run: node --env-file=.env scripts/demo-daily.ts [YYYY-MM-DD]
import { closeDb } from "@aihot/backend/db";
import { stopBoss } from "@aihot/backend/jobs/queue";
import { composeDaily, dueDaily } from "@aihot/backend/reports/compose";
import { beijingDate } from "@aihot/contracts/time";

const date = process.argv[2] ?? dueDaily(new Date(Date.now() + 86400000));
try {
  const issue = await composeDaily(date, "本地演示");
  console.log(`daily ${issue.key}: ${issue.entries} entries (today is ${beijingDate(new Date())})`);
  console.log(`open http://127.0.0.1:3000/daily/${issue.key}`);
} finally {
  await stopBoss();
  await closeDb();
}