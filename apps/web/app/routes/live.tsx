// 系统首页：整页只有一颗地球（白底）。
// 红点按国家聚合、按稿量决定大小；点红点，右侧滑出该国的热点流；右上角放时间窗、新闻流、对话和设置。
// 所有筛选都写进地址栏（?country=&topic=&kw=&hours=&panel=），可以后退、可以收藏。
// 中文标题与摘要由本地模型离线补好（article_zh），这一页只负责呈现。
import { useEffect, useMemo, useRef, useState } from "react";
import { Link, useFetcher, useLoaderData, useRevalidator, useSearchParams } from "react-router";
import type { Route } from "./+types/live";
import { apiGet, API_BASE_URL } from "../lib/api.server";
import { Globe, type GeoPoint } from "../components/Globe";

interface LiveItem {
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

interface ChatAnswer {
  reply: string;
  keywords: string[];
  topics: string[];
  countries: string[];
  hours: number;
  keyword: string;
  topic: string;
  country: string;
  items: LiveItem[];
  count: number;
}

const WINDOWS: Array<[label: string, hours: string]> = [["今天", "24"], ["近两天", "48"], ["本周", "168"]];

export async function loader({ request }: Route.LoaderArgs) {
  const url = new URL(request.url);
  const kw = url.searchParams.get("kw") ?? "";
  const topic = url.searchParams.get("topic") ?? "";
  const country = url.searchParams.get("country") ?? "";
  const hours = url.searchParams.get("hours") ?? "48";
  const panel = url.searchParams.get("panel") ?? "";
  const query = `/api/live?kw=${encodeURIComponent(kw)}&topic=${encodeURIComponent(topic)}&country=${encodeURIComponent(country)}&hours=${hours}&limit=120`;
  const [list, meta, geo] = await Promise.all([
    apiGet<{ items: LiveItem[] }>(query).catch(() => ({ items: [] as LiveItem[] })),
    apiGet<{ counts: Array<{ topic: string; count: number }> }>(`/api/live/topics?hours=${hours}`).catch(() => ({ counts: [] })),
    apiGet<{ points: GeoPoint[]; total: number }>(`/api/live/geo?hours=${hours}`).catch(() => ({ points: [], total: 0 })),
  ]);
  return {
    items: list.items,
    counts: meta.counts ?? [],
    points: geo.points ?? [],
    geoTotal: geo.total ?? 0,
    kw,
    topic,
    country,
    hours,
    panel,
  };
}

export async function action({ request }: Route.ActionArgs) {
  const form = await request.formData();
  const message = String(form.get("message") ?? "").trim();
  const kw = String(form.get("kw") ?? "");
  const topic = String(form.get("topic") ?? "");
  const country = String(form.get("country") ?? "");
  const history = JSON.parse(String(form.get("history") ?? "[]")) as Array<{ role: string; content: string }>;
  if (!message) return { error: "说一句话，比如「今天看金融」", answer: null };
  try {
    const res = await fetch(`${API_BASE_URL}/api/live/chat`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ message, kw, topic, country, history }),
      signal: AbortSignal.timeout(200_000),
    });
    if (!res.ok) {
      const detail = (await res.json().catch(() => null)) as { error?: string } | null;
      return { error: detail?.error ?? `接口返回 ${res.status}`, answer: null };
    }
    return { error: null, answer: (await res.json()) as ChatAnswer };
  } catch (error) {
    return { error: `对话失败：${(error as Error).message}`, answer: null };
  }
}

const SUGGESTIONS = ["今天看金融", "只看中东局势", "科技与 AI 有什么", "全部最新"];

export default function GlobeDesk() {
  const { items, counts, points, geoTotal, kw, topic, country, hours, panel } = useLoaderData<typeof loader>();
  const [, setParams] = useSearchParams();
  const fetcher = useFetcher<typeof action>();
  const revalidator = useRevalidator();
  const [messages, setMessages] = useState<Array<{ role: "user" | "assistant"; content: string }>>([]);
  const [pending, setPending] = useState<string | null>(null);
  const appliedRef = useRef<ChatAnswer | null>(null);
  const chatRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const timer = setInterval(() => { if (revalidator.state === "idle") revalidator.revalidate(); }, 120_000);
    return () => clearInterval(timer);
  }, [revalidator]);

  useEffect(() => {
    const data = fetcher.data;
    if (!data?.answer) return;
    const answer = data.answer;
    if (appliedRef.current === answer) return;
    appliedRef.current = answer;
    setMessages((prev) => [...prev, { role: "assistant", content: answer.reply }]);
    setPending(null);
    setParams((cur) => {
      const next = new URLSearchParams(cur);
      if (answer.keyword) next.set("kw", answer.keyword); else next.delete("kw");
      if (answer.topic) next.set("topic", answer.topic); else next.delete("topic");
      if (answer.country) next.set("country", answer.country); else next.delete("country");
      next.set("hours", String(answer.hours));
      return next;
    }, { replace: true, preventScrollReset: true });
  }, [fetcher.data, setParams]);

  useEffect(() => {
    if (fetcher.state !== "idle" && pending) return;
    if (!fetcher.data?.error) return;
    setMessages((prev) => [...prev, { role: "assistant", content: `⚠️ ${fetcher.data?.error}` }]);
    setPending(null);
  }, [fetcher.data, fetcher.state, pending]);

  useEffect(() => { chatRef.current?.scrollTo({ top: chatRef.current.scrollHeight, behavior: "smooth" }); }, [messages, pending]);

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => { if (event.key === "Escape") patch({ panel: null }); };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  });

  const shown = useMemo(() => (fetcher.data?.answer ? fetcher.data.answer.items : items), [fetcher.data, items]);
  const activeKeywords = kw ? kw.split(",").filter(Boolean) : [];
  const activeTopics = topic ? topic.split(",").filter(Boolean) : [];
  const activeCountries = country ? country.split(",").filter(Boolean) : [];
  const countryName = activeCountries.length
    ? points.find((p) => p.code === activeCountries[0])?.name ?? activeCountries[0]
    : null;

  function patch(next: Record<string, string | null>) {
    setParams((cur) => {
      const params = new URLSearchParams(cur);
      for (const [key, value] of Object.entries(next)) {
        if (!value) params.delete(key); else params.set(key, value);
      }
      return params;
    }, { replace: true, preventScrollReset: true });
  }

  function toggleTopic(value: string) {
    const next = activeTopics.includes(value) ? activeTopics.filter((v) => v !== value) : [value];
    patch({ topic: next.join(",") || null });
  }

  function send(text: string) {
    const message = text.trim();
    if (!message || fetcher.state !== "idle") return;
    setMessages((prev) => [...prev, { role: "user", content: message }]);
    setPending(message);
    const form = new FormData();
    form.set("message", message);
    form.set("kw", kw);
    form.set("topic", topic);
    form.set("country", country);
    form.set("history", JSON.stringify(messages.slice(-6)));
    fetcher.submit(form, { method: "post" });
  }

  const filterLabel = countryName ?? (activeTopics.length ? activeTopics.join("、") : activeKeywords.length ? activeKeywords.join("、") : "全球");

  return (
    <div className="fixed inset-0 overflow-hidden bg-white">
      <div className="absolute inset-0">
        <Globe
          points={points}
          selected={activeCountries[0] ?? null}
          onSelect={(code) => patch({ country: code, panel: code ? "feed" : null })}
          total={geoTotal}
          height="fill"
        />
      </div>

      {/* 左上：状态 */}
      <div className="pointer-events-none absolute left-6 top-5">
        <h1 className="text-[21px] font-semibold tracking-tight text-ink">环球热点</h1>
        <p className="mt-1 text-[12px] text-ink-4">
          {geoTotal} 条热点 · {points.length} 个国家 · 近 {hours} 小时
        </p>
        {filterLabel !== "全球" && (
          <button type="button" onClick={() => patch({ country: null, topic: null, kw: null, panel: null })}
            className="pointer-events-auto mt-2 inline-flex items-center gap-1.5 rounded-full border border-line bg-white/90 px-2.5 py-1 text-[11.5px] text-ink-2 shadow-sm hover:border-ink-3">
            <span className="h-1.5 w-1.5 rounded-full bg-[#ff2d20]" />
            正在看：{filterLabel}
            <span className="text-ink-4">×</span>
          </button>
        )}
      </div>

      {/* 右上：控制条 */}
      <div className="absolute right-5 top-5 flex flex-wrap items-center justify-end gap-1.5">
        <div className="flex items-center gap-0.5 rounded-full border border-line bg-white/90 p-0.5 shadow-sm">
          {WINDOWS.map(([label, value]) => (
            <button key={value} type="button" onClick={() => patch({ hours: value })}
              className={`rounded-full px-2.5 py-1 text-[11.5px] transition ${
                hours === value ? "bg-ink text-white" : "text-ink-3 hover:text-ink"}`}>
              {label}
            </button>
          ))}
        </div>

        <button type="button" onClick={() => patch({ panel: panel === "feed" ? null : "feed" })}
          className={`rounded-full border px-3 py-1.5 text-[11.5px] shadow-sm transition ${
            panel === "feed" ? "border-ink bg-ink text-white" : "border-line bg-white/90 text-ink-3 hover:text-ink"}`}>
          新闻流
        </button>
        <button type="button" onClick={() => patch({ panel: panel === "chat" ? null : "chat" })}
          className={`rounded-full border px-3 py-1.5 text-[11.5px] shadow-sm transition ${
            panel === "chat" ? "border-ink bg-ink text-white" : "border-line bg-white/90 text-ink-3 hover:text-ink"}`}>
          对话
        </button>

        <details className="group relative">
          <summary className="flex h-[30px] w-[30px] cursor-pointer list-none items-center justify-center rounded-full border border-line bg-white/90 text-ink-3 shadow-sm transition hover:text-ink [&::-webkit-details-marker]:hidden">
            <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7">
              <circle cx="12" cy="12" r="3.2" />
              <path d="M19.4 15a1.7 1.7 0 0 0 .34 1.87l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.7 1.7 0 0 0-1.87-.34 1.7 1.7 0 0 0-1 1.55V21a2 2 0 0 1-4 0v-.09a1.7 1.7 0 0 0-1.1-1.55 1.7 1.7 0 0 0-1.87.34l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06A1.7 1.7 0 0 0 4.6 15a1.7 1.7 0 0 0-1.55-1H3a2 2 0 0 1 0-4h.09A1.7 1.7 0 0 0 4.6 8.9a1.7 1.7 0 0 0-.34-1.87l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.7 1.7 0 0 0 1.87.34H9a1.7 1.7 0 0 0 1-1.55V3a2 2 0 0 1 4 0v.09a1.7 1.7 0 0 0 1 1.55 1.7 1.7 0 0 0 1.87-.34l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.7 1.7 0 0 0-.34 1.87V9a1.7 1.7 0 0 0 1.55 1H21a2 2 0 0 1 0 4h-.09a1.7 1.7 0 0 0-1.51 1z" />
            </svg>
          </summary>
          <div className="absolute right-0 top-9 w-[286px] rounded-xl border border-line bg-white p-3 shadow-xl">
            <p className="mb-1.5 text-[10.5px] uppercase tracking-[0.16em] text-ink-4">方向</p>
            <div className="mb-3 flex flex-wrap gap-1">
              {counts.map((c) => (
                <button key={c.topic} type="button" onClick={() => toggleTopic(c.topic)}
                  className={`rounded border px-1.5 py-0.5 text-[11px] transition ${
                    activeTopics.includes(c.topic) ? "border-[#ff2d20] bg-[#ff2d20]/8 text-[#c81f14]" : "border-line text-ink-3 hover:text-ink"}`}>
                  {c.topic} <span className="text-ink-4">{c.count}</span>
                </button>
              ))}
            </div>

            <p className="mb-1.5 text-[10.5px] uppercase tracking-[0.16em] text-ink-4">热点国家</p>
            <div className="mb-3 flex flex-wrap gap-1">
              {points.slice(0, 12).map((point) => (
                <button key={point.code} type="button" onClick={() => patch({ country: point.code, panel: "feed" })}
                  className={`flex items-center gap-1 rounded border px-1.5 py-0.5 text-[11px] transition ${
                    activeCountries.includes(point.code) ? "border-[#ff2d20] bg-[#ff2d20]/8 text-[#c81f14]" : "border-line text-ink-3 hover:text-ink"}`}>
                  <span className="h-1 w-1 rounded-full bg-[#ff2d20]" />
                  {point.name} <span className="text-ink-4">{point.count}</span>
                </button>
              ))}
            </div>

            <div className="space-y-1 border-t border-line pt-2 text-[11.5px]">
              <Link to="/reports" className="block rounded px-1 py-1 text-ink-3 hover:bg-ink/4 hover:text-ink">→ 周报 / 月报</Link>
              <Link to="/picks" className="block rounded px-1 py-1 text-ink-3 hover:bg-ink/4 hover:text-ink">→ 精选流</Link>
              <Link to="/all" className="block rounded px-1 py-1 text-ink-3 hover:bg-ink/4 hover:text-ink">→ 全部稿件</Link>
              <Link to="/admin" className="block rounded px-1 py-1 text-ink-3 hover:bg-ink/4 hover:text-ink">→ 后台</Link>
            </div>
            <p className="mt-2 border-t border-line pt-2 text-[10.5px] leading-relaxed text-ink-4">
              稿件本体留 7 天，之后只留标题、摘要和原文链接的快照；红点大小按该国稿件数。
            </p>
          </div>
        </details>
      </div>

      {/* 抽屉 */}
      {panel && (
        <div className="absolute inset-y-0 right-0 z-20 flex w-full max-w-[430px] flex-col border-l border-line bg-white/97 shadow-2xl backdrop-blur-md">
          <div className="flex items-center justify-between border-b border-line px-3.5 py-2.5">
            <div className="flex items-center gap-2">
              <span className="text-[12.5px] font-medium text-ink">
                {panel === "chat" ? "编辑对话" : `热点流 · ${filterLabel}`}
              </span>
              <span className="text-[10.5px] text-ink-4">{panel === "chat" ? "本地 qwen3.5:9b" : `${shown.length} 条`}</span>
            </div>
            <button type="button" onClick={() => patch({ panel: null })}
              className="rounded px-1.5 text-[13px] text-ink-4 hover:text-ink">✕</button>
          </div>

          {panel === "feed" ? (
            <div className="flex-1 overflow-y-auto">
              {shown.length === 0 ? (
                <p className="p-5 text-[12.5px] leading-relaxed text-ink-3">
                  这个方向和时间窗里还没有稿件。把时间放宽到「本周」，或在对话里换个说法。
                </p>
              ) : (
                <ul className="divide-y divide-line">
                  {shown.map((item) => (
                    <li key={item.id} className="px-3.5 py-2.5 hover:bg-ink/2">
                      <div className="flex flex-wrap items-baseline gap-x-2 text-[10.5px] text-ink-4">
                        <span className="tabular-nums">{item.published_at ?? "—"}</span>
                        <span className="truncate">{item.source}</span>
                        {item.topic && <span className="rounded bg-black/5 px-1 text-ink-3">{item.topic}</span>}
                        {item.country && <span>· {item.country}</span>}
                      </div>
                      <a href={item.url} target="_blank" rel="noreferrer"
                        className="mt-0.5 block text-[13.5px] font-medium leading-snug text-ink hover:text-[#c81f14]">
                        {item.title_zh || item.title}
                      </a>
                      {(item.summary_zh || item.excerpt) && (
                        <p className="mt-0.5 line-clamp-2 text-[11.5px] leading-relaxed text-ink-3">{item.summary_zh || item.excerpt}</p>
                      )}
                      <div className="mt-1 flex items-center justify-between gap-2">
                        <span className="truncate text-[10px] text-ink-4">{item.title_zh ? item.title : ""}</span>
                        <a href={item.url} target="_blank" rel="noreferrer" className="shrink-0 text-[10.5px] text-ink-3 underline decoration-ink-4/40 underline-offset-2 hover:text-ink">
                          原文 ↗
                        </a>
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          ) : (
            <>
              <div ref={chatRef} className="flex-1 space-y-2.5 overflow-y-auto px-3.5 py-3">
                {messages.length === 0 && (
                  <div className="space-y-2">
                    <p className="text-[12.5px] leading-relaxed text-ink-3">说一个方向，我把地球上的镜头拉过去。比如：</p>
                    <div className="flex flex-wrap gap-1.5">
                      {SUGGESTIONS.map((s) => (
                        <button key={s} type="button" onClick={() => send(s)}
                          className="rounded-full border border-line px-2.5 py-1 text-[12px] text-ink-3 hover:border-ink-3 hover:text-ink">{s}</button>
                      ))}
                    </div>
                  </div>
                )}
                {messages.map((m, i) => (
                  <div key={i} className={m.role === "user" ? "flex justify-end" : "flex justify-start"}>
                    <p className={`max-w-[92%] whitespace-pre-wrap rounded-2xl px-3 py-2 text-[13px] leading-relaxed ${
                      m.role === "user" ? "bg-ink text-white" : "bg-black/5 text-ink"}`}>{m.content}</p>
                  </div>
                ))}
                {pending && <p className="text-[12px] text-ink-4">正在按「{pending}」重排…</p>}
              </div>
              <ChatBox onSend={send} busy={fetcher.state !== "idle"} />
            </>
          )}
        </div>
      )}
    </div>
  );
}

function ChatBox({ onSend, busy }: { onSend: (text: string) => void; busy: boolean }) {
  const [text, setText] = useState("");
  return (
    <form className="flex items-end gap-2 border-t border-line px-3 py-2.5"
      onSubmit={(e) => { e.preventDefault(); onSend(text); setText(""); }}>
      <textarea value={text} onChange={(e) => setText(e.target.value)} rows={1}
        placeholder="今天看金融 / 只看美国 / 全部最新"
        onKeyDown={(e) => { if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); onSend(text); setText(""); } }}
        className="max-h-24 min-h-[36px] flex-1 resize-none rounded-lg border border-line bg-white px-2.5 py-2 text-[13px] text-ink outline-none placeholder:text-ink-4 focus:border-ink-3" />
      <button type="submit" disabled={busy || !text.trim()}
        className="h-[36px] shrink-0 rounded-lg bg-ink px-3 text-[12.5px] font-medium text-white disabled:opacity-40">发送</button>
    </form>
  );
}

export function ErrorBoundary() {
  return (
    <div className="p-6 text-[13px] text-ink-3">
      地球没加载出来。<Link to="/" className="text-accent underline">重试</Link>
    </div>
  );
}