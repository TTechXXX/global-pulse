// 单份报告：把 Markdown 渲染成中文报告的样子。只支持我们自己会写的那几种语法
// （## / ### 标题、- 列表、**粗体**、[文字](链接)、--- 分隔），不引第三方渲染器。
import { Link, useLoaderData } from "react-router";
import type { Route } from "./+types/reports.$id";

interface Report {
  id: string;
  kind: "weekly" | "monthly";
  period_start: string;
  period_end: string;
  title: string;
  body_md: string;
  item_count: number;
  model: string | null;
  created_at: string;
}

export async function loader({ params }: Route.LoaderArgs) {
  const res = await fetch(`http://127.0.0.1:${process.env.API_PORT ?? "3001"}/api/live/reports/${params.id}`, {
    signal: AbortSignal.timeout(20_000),
  });
  if (!res.ok) return { report: null as Report | null };
  return { report: (await res.json()) as Report };
}

/** pg 的 date 会被序列化成完整时间戳，这里只取日期部分。 */
function iso(value: string): string {
  return String(value).slice(0, 10);
}

function inline(text: string, keyBase: string) {
  const nodes: Array<React.ReactNode> = [];
  const pattern = /(\*\*[^*]+\*\*)|(\[[^\]]+\]\((https?:\/\/[^)\s]+)\))/g;
  let last = 0;
  let match: RegExpExecArray | null;
  let i = 0;
  while ((match = pattern.exec(text)) !== null) {
    if (match.index > last) nodes.push(text.slice(last, match.index));
    if (match[1]) {
      nodes.push(<strong key={`${keyBase}-b-${i}`} className="font-semibold text-ink">{match[1].slice(2, -2)}</strong>);
    } else if (match[2] && match[3]) {
      const label = match[2].slice(1, match[2].indexOf("]"));
      // 纯数字的引用（模型写的 [12]）呈现成上标角标，读起来才知道那是原文出处。
      if (/^\d+$/.test(label)) {
        nodes.push(
          <a key={`${keyBase}-c-${i}`} href={match[3]} target="_blank" rel="noreferrer"
            className="mx-0.5 align-super text-[10.5px] font-medium text-accent no-underline hover:underline">
            {label}
          </a>,
        );
      } else {
        nodes.push(
          <a key={`${keyBase}-a-${i}`} href={match[3]} target="_blank" rel="noreferrer"
            className="text-accent underline decoration-accent/40 underline-offset-2 hover:decoration-accent">
            {label}
          </a>,
        );
      }
    }
    last = pattern.lastIndex;
    i += 1;
  }
  if (last < text.length) nodes.push(text.slice(last));
  return nodes;
}

function Markdown({ body }: { body: string }) {
  const blocks: Array<React.ReactNode> = [];
  let bullets: string[] = [];
  let key = 0;

  const flush = () => {
    if (bullets.length === 0) return;
    blocks.push(
      <ul key={`ul-${key++}`} className="my-2 space-y-1.5 pl-4">
        {bullets.map((item, i) => (
          <li key={i} className="list-disc text-[13.5px] leading-relaxed text-ink-2 marker:text-line-strong">
            {inline(item, `li-${key}-${i}`)}
          </li>
        ))}
      </ul>,
    );
    bullets = [];
  };

  for (const raw of body.split("\n")) {
    const line = raw.trimEnd();
    if (/^-\s+/.test(line)) { bullets.push(line.replace(/^-\s+/, "")); continue; }
    flush();
    if (!line.trim()) continue;
    if (/^#{3}\s+/.test(line)) {
      blocks.push(<h3 key={`h3-${key++}`} className="mt-5 text-[13.5px] font-semibold text-ink">{line.replace(/^#{3}\s+/, "")}</h3>);
    } else if (/^#{2}\s+/.test(line)) {
      blocks.push(<h2 key={`h2-${key++}`} className="mt-6 border-b border-line-soft pb-1 text-[15px] font-semibold text-ink">{line.replace(/^#{2}\s+/, "")}</h2>);
    } else if (/^---+$/.test(line)) {
      blocks.push(<hr key={`hr-${key++}`} className="my-6 border-line" />);
    } else {
      blocks.push(<p key={`p-${key++}`} className="my-2 text-[13.5px] leading-7 text-ink-2">{inline(line, `p-${key}`)}</p>);
    }
  }
  flush();
  return <>{blocks}</>;
}

export default function ReportDetail() {
  const { report } = useLoaderData<typeof loader>();
  if (!report) {
    return (
      <div className="mx-auto max-w-[820px] p-8 text-[13px] text-ink-3">
        没有这份报告。<Link to="/reports" className="text-accent underline">回列表</Link>
      </div>
    );
  }

  return (
    <div className="mx-auto w-full max-w-[820px] px-4 pb-16 pt-5">
      <header className="mb-5 border-b border-line pb-3">
        <div className="mb-1 flex items-center gap-2 text-[11.5px] text-ink-4">
          <span className={`rounded px-1.5 py-0.5 ${report.kind === "monthly" ? "bg-accent-soft text-accent-ink" : "bg-bg-muted text-ink-3"}`}>
            {report.kind === "monthly" ? "月报" : "周报"}
          </span>
          <span>{iso(report.period_start)} — {iso(report.period_end)}</span>
          <span>· {report.item_count} 条</span>
          <Link to="/reports" className="ml-auto underline decoration-line-strong underline-offset-2 hover:text-ink">全部报告</Link>
        </div>
        <h1 className="text-[21px] font-semibold tracking-tight text-ink">{report.title}</h1>
        <p className="mt-1 text-[11.5px] text-ink-4">
          由本地模型 {report.model ?? "—"} 撰写，条目与链接取自本地库；正文编号可点，直达原文。
        </p>
      </header>
      <article>
        <Markdown body={report.body_md} />
      </article>
    </div>
  );
}