// Checks industry/sources.json before it ships: fetches every RSS source the way the collector does
// (same crawler UA, same EGRESS_PROXY_URL route, same deadline) and reports the status, how many items
// the feed returned and the newest item's date. Exits 1 if any source fails, so a source list is never
// introduced on hope.
//
// Usage: EGRESS_PROXY_URL=http://127.0.0.1:7891 node scripts/verify-sources.ts [--json] [--timeout 30000]
// The proxy is optional: without it, requests go out directly (works where the domains are reachable).
import { readFileSync } from "node:fs";
import path from "node:path";
import { guardedFetch, HttpStatusError, requireOk } from "@aihot/backend/lib/http-fetch";
import { REPO_ROOT } from "@aihot/backend/config";

interface SeedSource {
  id: string;
  name: string;
  kind: string;
  config: Record<string, unknown>;
  tier?: string;
  selection_class?: string | null;
}

interface FeedItem { title: string; date: string | null }

const args = process.argv.slice(2);
const asJson = args.includes("--json");
const timeoutIndex = args.indexOf("--timeout");
const timeoutMs = timeoutIndex === -1 ? 30_000 : Number(args[timeoutIndex + 1]);
if (!Number.isFinite(timeoutMs) || timeoutMs <= 0) throw new Error("--timeout needs milliseconds");
const concurrencyIndex = args.indexOf("--concurrency");
const concurrency = concurrencyIndex === -1 ? 3 : Number(args[concurrencyIndex + 1]);
if (!Number.isInteger(concurrency) || concurrency < 1) throw new Error("--concurrency needs a positive integer");

/** RSS 2.0 <item> and Atom <entry>, the two shapes every feed in the pack uses. */
export function parseFeedItems(text: string): FeedItem[] {
  const blocks = text.match(/<(item|entry)\b[\s\S]*?<\/(item|entry)>/gi) ?? [];
  return blocks.map((block) => {
    const pick = (pattern: RegExp) => (block.match(pattern) ?? [])[1] ?? null;
    const title = (pick(/<title[^>]*>([\s\S]*?)<\/title>/i) ?? "")
      .replace(/<!\[CDATA\[|\]\]>/g, "").replace(/<[^>]+>/g, "").replace(/\s+/g, " ").trim();
    return { title, date: pick(/<(?:pubDate|published|updated|dc:date)[^>]*>([\s\S]*?)<\/(?:pubDate|published|updated|dc:date)>/i) };
  });
}

const { sources } = JSON.parse(readFileSync(path.join(REPO_ROOT, "industry/sources.json"), "utf8")) as { sources: SeedSource[] };

interface Result {
  id: string;
  name: string;
  tier: string;
  url: string | null;
  status: number | null;
  items: number | null;
  latest: string | null;
  ms: number;
  error: string | null;
  skippedBecause: string | null;
}

async function check(source: SeedSource): Promise<Result> {
  const started = Date.now();
  const base = { id: source.id, name: source.name, tier: source.tier ?? "T2" };
  const feedUrl = typeof source.config.feedUrl === "string" ? source.config.feedUrl : null;
  if (source.kind !== "rss" || !feedUrl) {
    // Listing and JSON sources need the configured selectors, not a bare GET: the admin's preview runs those.
    return { ...base, url: feedUrl, status: null, items: null, latest: null, ms: 0, error: null, skippedBecause: `kind=${source.kind} 用后台“试抓”验证` };
  }
  for (let attempt = 1; ; attempt++) {
    try {
      const res = requireOk(await guardedFetch(feedUrl, { timeoutMs, maxBytes: 8 * 1024 * 1024, headers: { accept: "application/rss+xml,application/atom+xml,application/xml,text/xml,*/*" } }), source.name);
      const items = parseFeedItems(res.text());
      const times = items.map((item) => Date.parse(item.date ?? "")).filter((time) => Number.isFinite(time));
      return {
        ...base, url: feedUrl, status: res.status, items: items.length,
        latest: times.length ? new Date(Math.max(...times)).toISOString() : null,
        ms: Date.now() - started, error: items.length ? null : "解析到 0 条：不是 RSS/Atom 或需要浏览器 UA", skippedBecause: null,
      };
    } catch (error) {
      // Measured here: with four workers the same feed intermittently fails with `fetch failed` through the
      // proxy and succeeds on an immediate retry (DNS-over-HTTPS and CONNECT both go through it). One retry
      // separates that transport flake from a feed that is actually down; an HTTP status is never retried.
      const retriable = !(error instanceof HttpStatusError) && attempt === 1;
      if (retriable) {
        await new Promise((resolve) => setTimeout(resolve, 1_000));
        continue;
      }
      return { ...base, url: feedUrl, status: null, items: null, latest: null, ms: Date.now() - started, error: (error as Error).message, skippedBecause: null };
    }
  }
}

const results: Result[] = [];
let next = 0;
async function worker() {
  while (next < sources.length) results.push(await check(sources[next++]!));
}
await Promise.all(Array.from({ length: concurrency }, worker));
results.sort((a, b) => Number(Boolean(a.error)) - Number(Boolean(b.error)) || a.id.localeCompare(b.id));

const failed = results.filter((result) => result.error);
if (asJson) {
  console.log(JSON.stringify({ proxy: process.env.EGRESS_PROXY_URL ?? null, failed: failed.length, results }, null, 2));
} else {
  for (const result of results) {
    const head = result.skippedBecause ? "SKIP" : result.error ? "FAIL" : "OK  ";
    const detail = result.skippedBecause ?? (result.error ? `ERR:${result.error}` : `${result.status} · ${result.items} 条 · 最新 ${result.latest?.slice(0, 16) ?? "未知"} · ${result.ms}ms`);
    console.log(`${head} ${result.tier.padEnd(4)} ${result.id.padEnd(28)} ${detail}`);
  }
  console.log(`\n${sources.length} 个信源：${results.length - failed.length - results.filter((r) => r.skippedBecause).length} 通过、${failed.length} 失败、${results.filter((r) => r.skippedBecause).length} 跳过（代理：${process.env.EGRESS_PROXY_URL ? "走代理" : "直连"}）`);
}
if (failed.length) process.exitCode = 1;