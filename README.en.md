<p align="center">
  <img src="docs/assets/banner-global-pulse.png" alt="Global Pulse" width="100%">
</p>

<p align="center"><b>Open it and you get a globe. Red dots sit where things are happening.</b><br>
47 public feeds · a local 9B model writes the Chinese · 7-day retention · weekly on Monday · monthly after a full 28 days</p>

<p align="center">
  <a href="#what-it-is">What it is</a> ·
  <a href="#what-it-looks-like">Looks</a> ·
  <a href="#install">Install</a> ·
  <a href="#what-runs-daily">Daily run</a> ·
  <a href="#known-limits">Limits</a> ·
  <a href="README.md">中文</a>
</p>

<h2 id="what-it-is">What it is</h2>

A news desk that runs on your own machine. The home page is not a list, it is a globe: each country gets a red dot, sized by how many stories it has.

It reads 47 hand-picked public feeds. No recommender, no accounts. Chinese titles and one-line summaries are written by a 9B model on the same box, and nothing leaves it.

There are trade-offs here. What you get is public feeds, not the whole internet. What it writes is "something happened here", not why it matters. Deeper judgement needs a bigger model, or a person.

<h2 id="what-it-looks-like">What it looks like</h2>

The whole page is the globe. No sidebar, no login box. A small line at the top left says how many items are in the database and how many countries they cover. Drag to spin, scroll to zoom.

![Globe home](docs/地球首页.png)

Click a country and a drawer slides out with its latest items: time, source, topic, Chinese title, one-line summary, and a link to the original.

Top right has four things: time window (today / last two days / this week), the feed, chat, and settings. You can just tell it what you want. "Show me finance today" turns both the globe and the drawer to finance. "Only tech" leaves the tech dots.

<h2 id="install">Install</h2>

Windows 10/11, ordinary user rights, no Windows service registered.

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
```

Nine steps, none of them need you:

| Step | What it does |
| --- | --- |
| 1 | Finds Node 24 (downloads and unpacks into `tools\node` if missing) |
| 2 | Finds PostgreSQL 17/18 (extracts the official installer with `--extract-only` — no service, no admin) |
| 3 | `initdb` and creates `globalpulse` on port 5433, listening on 127.0.0.1 only |
| 4 | Fetches the network component used for collecting (official release, by CPU class) |
| 5 | Installs Ollama silently |
| 6 | Gets `qwen3.5:9b`: reuses an existing model store, otherwise `pull`, or `-ModelPackage your.gguf` for offline |
| 7 | Writes `.env` with a random admin password and session key |
| 8 | `npm ci`, builds the web app, migrates the database, writes `ops\paths.ps1` |
| 9 | Registers two scheduled tasks, starts everything, checks the API |

Then open <http://127.0.0.1:3000/>. Start, stop and status are `ops\start.ps1`, `ops\stop.ps1`, `ops\status.ps1`.

To install on a machine without internet, drop `node-v24-*.zip`, `postgresql-*.exe` and `OllamaSetup.exe` into `deploy\cache\`; local files win over downloads. That folder is gitignored.

Other switches: `-SkipModel`, `-SkipDownloads`, `-DataDir D:\gpdata`, `-NoTasks`, `-SkipInstall`, `-Force`.

<h2 id="what-runs-daily">What runs every day</h2>

| When | What | Where |
| --- | --- | --- |
| Every 30 minutes | Collect 47 feeds, then fill in Chinese titles and topics | `ops\refresh.ps1` (scheduled task) |
| End of each refresh | Anything older than 7 days becomes a snapshot and leaves `articles` | `scripts\maintain.ts` |
| Monday | Weekly report for last week | `scripts\report.ts --kind weekly` |
| 1st of the month | Monthly report; skipped unless 28+ days are archived | `scripts\report.ts --kind monthly` |

Snapshots keep title, Chinese title, one-line summary, topic, country, source link. Body and images are not archived. Reports live in `pulse_reports`, unique on `kind + period_start`, so recomputing a period overwrites it. The page is `/reports`.

Counts, country rankings and every URL inside a report are assembled by code from real rows. The model writes only the connective prose, and cites as `[n]`. That split is deliberate: keep the numbers out of the model's hands and it cannot invent them.

Regenerate one by hand:

```powershell
node --env-file=.env scripts\report.ts --kind weekly
node --env-file=.env scripts\report.ts --kind monthly --force
node --env-file=.env scripts\maintain.ts --dry
```

<h2 id="small-model">Feeding a 9B model</h2>

A small model can do this work, but only if you feed it to its taste. Things that bit:

qwen3.5 keeps thinking on by default. Through Ollama's `/v1`, `chat_template_kwargs.enable_thinking=false` does nothing — the tokens burn in reasoning and `content` comes back empty. Send `reasoning_effort: "none"` instead; that is what `LLM_EXTRA_JSON` is for.

Ask for JSON and it tends to return a single object rather than an array. Use `response_format: json_object` and wrap the payload as `{"items":[...]}`.

Eight articles per batch. Larger batches start dropping items mid-stream; better to run more rounds.

Chat goes two passes: first only plan keywords, topic and time window; then write one or two sentences over rows the database actually returned.

<h2 id="globe">How the globe is built</h2>

[globe.gl](https://github.com/vasturiano/globe.gl) on top of three-globe, textures stored locally (`earth-blue-marble.jpg`, `earth-topology.png`), white background, no atmosphere glow, dots on the points layer, rings for the pulse.

Three traps, all written up in the [operations manual](docs/运行手册.md):

- A top-level `import "globe.gl"` kills server rendering with `window is not defined`. It has to be a dynamic `await import`.
- Never let React own the globe container's children, or `removeChild` blows up. Give it a dedicated empty div.
- A blank first paint is usually `requestAnimationFrame` being throttled. Render one frame right after mount, then a few delayed repaints.

<h2 id="config">Config</h2>

`.env`, generated by the installer:

| Key | Meaning |
| --- | --- |
| `DATABASE_URL` | `postgres://postgres@127.0.0.1:5433/globalpulse` |
| `EGRESS_PROXY_URL` | Optional single egress for collection; empty means direct |
| `LLM_BASE_URL` / `LLM_MODEL` | Defaults to `http://127.0.0.1:11434/v1` and `qwen3.5:9b`; swap models here |
| `LLM_EXTRA_JSON` | `{"reasoning_effort":"none"}` — do not delete |
| `ADMIN_PASSWORD` | Password for `/admin`, generated and printed at install time |
| `COLLECT_ENABLED` / `MODEL_CALLS_ENABLED` | Master switches; turn off while tweaking the UI |

<h2 id="layout">Layout</h2>

```
apps/api        Fastify API (/api/live, /api/live/chat, /api/live/reports)
apps/web        React Router site (globe home / reports / picks / admin)
modules/        domain modules: sources, selection, clustering, daily digest
scripts/        collect · localize · maintain · report · migrate
ops/            start · status · stop · refresh (what the scheduled task calls)
deploy/         install-windows.ps1, Caddyfile
docs/           operations manual, architecture, deployment, selection notes
```

Stack: Node.js 24, TypeScript, React Router (SSR), Fastify, PostgreSQL 17, pg-boss, Tailwind, globe.gl, Ollama.

<h2 id="known-limits">Known limits</h2>

- Full-text extraction. Many sites publish only a title and an RSS summary, so summaries stay thin. Fixing that means a rendering fallback for anti-bot sites; it is not done.
- The 9B model. Fine for rewriting and tagging, weak on long-form analysis. Swapping it costs two lines in `.env`, paid in RAM and VRAM.
- Eight fixed topic labels: geopolitics, politics/diplomacy, economy/finance, tech/AI, energy/climate, society, public health, other. More granularity means extending the table and touching the database.
- The first month almost never has a monthly report; it needs 28 days of archive.
- The one-command installer is Windows only. Everything else is cross-platform, but Linux and macOS have to be set up by hand from the manual.

<h2 id="relation">Relation to AIHOT</h2>

The engine is [AIHOT](https://github.com/KKKKhazix/AIHOT) by 数字生命卡兹克 (MIT): collection, selection, clustering, reports, admin. This repo adds a globe home page, a seven-day lifecycle with automatic weekly and monthly reports, and a fully local model, then folds deployment into one command.

<h2 id="license">License</h2>

[MIT](LICENSE). Upstream copyright belongs to 数字生命卡兹克. Do not reuse the AIHOT name or logo; rename it and the site is yours.