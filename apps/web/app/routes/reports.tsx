// 周报 / 月报列表。生成按自然周期自动跑，这里也给两个手动重算按钮。
import { Form, Link, useLoaderData, useNavigation } from "react-router";
import type { Route } from "./+types/reports";
import { apiGet, API_BASE_URL } from "../lib/api.server";

interface ReportMeta {
  id: string;
  kind: "weekly" | "monthly";
  period_start: string;
  period_end: string;
  title: string;
  item_count: number;
  model: string | null;
  created_at: string;
  length: number;
}

export async function loader() {
  try {
    const data = await apiGet<{ reports: ReportMeta[] }>(`/api/live/reports?limit=40`);
    return { reports: data.reports };
  } catch {
    return { reports: [] as ReportMeta[] };
  }
}

export async function action({ request }: Route.ActionArgs) {
  const form = await request.formData();
  const kind = String(form.get("kind") ?? "weekly");
  const res = await fetch(`${API_BASE_URL}/api/live/reports`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ kind }),
    signal: AbortSignal.timeout(600_000),
  });
  if (!res.ok) {
    const detail = (await res.json().catch(() => null)) as { error?: string } | null;
    return { error: detail?.error ?? `接口返回 ${res.status}` };
  }
  return { error: null };
}

export default function ReportsIndex() {
  const { reports } = useLoaderData<typeof loader>();
  const nav = useNavigation();
  const busy = nav.state !== "idle";

  return (
    <div className="mx-auto w-full max-w-[900px] px-4 pb-16 pt-5">
      <header className="mb-4 flex flex-wrap items-end justify-between gap-2 border-b border-line pb-3">
        <div>
          <h1 className="text-[20px] font-semibold tracking-tight text-ink">周报 / 月报</h1>
          <p className="mt-0.5 text-[12px] text-ink-3">
            每周一出上周周报，每月 1 日出上月月报；也可以在这里手动重算。报告里的每条都带原文链接。
          </p>
        </div>
        <Link to="/" className="text-[12px] text-ink-3 underline decoration-line-strong underline-offset-2 hover:text-ink">
          ← 回热点台
        </Link>
      </header>

      <div className="mb-4 flex flex-wrap gap-2">
        <Form method="post">
          <input type="hidden" name="kind" value="weekly" />
          <button type="submit" disabled={busy}
            className="rounded-lg border border-line px-3 py-1.5 text-[12.5px] text-ink-2 transition hover:border-line-strong hover:text-ink disabled:opacity-40">
            重算上周周报
          </button>
        </Form>
        <Form method="post">
          <input type="hidden" name="kind" value="monthly" />
          <button type="submit" disabled={busy}
            className="rounded-lg border border-line px-3 py-1.5 text-[12.5px] text-ink-2 transition hover:border-line-strong hover:text-ink disabled:opacity-40">
            重算上月月报
          </button>
        </Form>
        {busy && <span className="self-center text-[12px] text-ink-3">正在让本地模型写，约 30-90 秒…</span>}
      </div>

      {reports.length === 0 ? (
        <p className="rounded-xl border border-line bg-surface p-6 text-[13px] text-ink-3">
          还没有报告。先点上面的「重算」，或等周一 / 每月 1 日自动生成。
        </p>
      ) : (
        <ul className="divide-y divide-line-soft rounded-xl border border-line bg-surface">
          {reports.map((report) => (
            <li key={report.id}>
              <Link to={`/reports/${report.id}`} className="group flex items-baseline gap-3 px-4 py-3 transition hover:bg-bg-muted">
                <span className={`shrink-0 rounded px-1.5 py-0.5 text-[10.5px] ${
                  report.kind === "monthly" ? "bg-accent-soft text-accent-ink" : "bg-bg-muted text-ink-3"}`}>
                  {report.kind === "monthly" ? "月报" : "周报"}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block truncate text-[14px] text-ink group-hover:text-accent">{report.title}</span>
                  <span className="mt-0.5 block text-[11.5px] text-ink-4">
                    {report.item_count} 条 · {Math.round(report.length / 100) / 10}k 字 · 生成于 {String(report.created_at).slice(0, 16).replace("T", " ")}
                  </span>
                </span>
                <span className="shrink-0 text-[11px] text-ink-4 group-hover:text-accent">阅读 →</span>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}