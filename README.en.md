<p align="center">
  <img src="docs/assets/banner-global-pulse.png" alt="Global Pulse" width="100%">
</p>

<p align="center"><b>Open it and you get a globe. Red dots sit where things are happening.</b><br>
47 public sources · local 9B model writes the Chinese · 7-day retention · auto weekly and monthly reports</p>

**Global Pulse** turns the open-source [AIHOT](https://github.com/KKKKhazix/AIHOT) engine into a globe-first news desk that runs entirely on one Windows machine.

- **Globe home page** — a full-page 3D earth (globe.gl) on white; every country's hotspot is a red dot sized by article count. Drag to spin, click a country to slide out its items with original links.
- **Talk to the model** — "show me finance today" re-plans keywords, topics and the time window, then answers from real rows in the database.
- **Fully local** — [Ollama](https://ollama.com) with `qwen3.5:9b` writes Chinese titles, summaries and topic tags. No API keys, nothing leaves the machine.
- **7-day lifecycle** — articles older than a week are compressed into lightweight snapshots and deleted from the main table; a weekly report is generated every Monday, a monthly report on the 1st of each month.
- **One-command install** — `deploy/install-windows.ps1` brings Node, PostgreSQL, Ollama, the 9B model, the database, the web build and the scheduled tasks, and needs no admin rights.

```powershell
git clone https://github.com/TTechXXX/global-pulse.git
cd global-pulse
powershell -ExecutionPolicy Bypass -File deploy\install-windows.ps1
```

Then open <http://127.0.0.1:3000/>.

Chinese documentation: [README.md](README.md) · [运行手册](docs/运行手册.md) · engine notes [docs/architecture.md](docs/architecture.md).

MIT licensed. Engine © 数字生命卡兹克 / AIHOT.