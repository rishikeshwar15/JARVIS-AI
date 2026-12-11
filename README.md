# J.A.R.V.I.S. — Public-ready voice agent (Windows)

A calm, witty, proactive butler-AI that **executes real tasks in real installed apps**
(Brave/Chrome/Edge, File Explorer, Windows Terminal, Notepad, XAMPP, …), keeps an
**Action Log with undo** for every state-changing action, and talks in Tamil, English,
Tanglish, Hindi, Telugu, Malayalam, Kannada, Spanish, French, German, Portuguese,
Arabic, Russian, Japanese, Korean, Chinese and more.

> No API key is bundled with this app. You bring your own **free Gemini API key** —
> stored encrypted on your PC (Windows DPAPI), validated against Google before saving,
> deletable anytime from Settings.

## Install (double-click)

**Option 1 — installer (when built):** run `dist\JARVIS-Setup.exe` (NSIS, per-user,
no admin). Desktop + Start Menu shortcuts are created and the app launches after
install. Uninstall offers to wipe your local data (key vault, action log, memory, jobs).
The installer is currently **unsigned**, so Windows SmartScreen may show a warning —
choose *More info → Run anyway*. (To sign: `signtool sign /fd SHA256 /a dist\JARVIS-Setup.exe`
with your code-signing certificate, then rebuild.)

**Option 2 — portable (works today):** unzip `dist\jarvis-portable.zip` anywhere and
double-click `Start JARVIS.bat`. Node runtime and dependencies are bundled — no
terminal steps needed.

**Option 3 — from source:** Node.js 20+, `npm install`, then `Start JARVIS.bat`
(or `npm start`).

Auto-update: the NSIS build is electron-updater-ready; the portable build updates by
replacing the folder (your `bridge\jarvis.db`, key vault and settings live in
`bridge\` and survive a folder replacement if you keep that folder).

## First run — your free Gemini key (2 minutes)

1. JARVIS opens the HUD at `localhost:5173`. Press **S** for Settings.
2. In **Gemini API key**, click **Get free key** — AI Studio opens in your real browser
   (`aistudio.google.com/apikey`). Create a free key and copy it.
3. Paste it back and click **Validate & save**. JARVIS makes a real Google API call to
   verify it, then stores it **encrypted for your Windows user only** (DPAPI). The key
   never appears in logs, URLs or files in plaintext.
4. **Delete key** wipes it instantly. Free-tier limits are handled gracefully: on
   rate-limit (429) JARVIS backs off, falls to the next model, and tells you.
   Your Gemini call count is shown in Settings.

Without a key JARVIS still works partially (local Ollama if installed, Claude Code
login if present, Wikipedia/DuckDuckGo, and all offline device control).

## Connectors (MCP)

Settings → **MCP connectors**: add any MCP server by stdio command
(e.g. `node C:\path\to\server.js`) or HTTP URL. JARVIS connects with a real MCP
client, discovers the server's tools, and merges them into its planner — so a
multi-task command can mix built-in tools and connector tools in one DAG.
**Disconnect** closes the connection and removes the server (access revoked).
Writes through connectors follow the same Action Log + undo model.

## Scheduled tasks & proactive agents

Say: *"Every morning 8 AM, check battery and tell me the time."* — a real cron job is
created (SQLite), runs through the same planner/executor, is logged, spoken, and
undoable. Built-in agents (**morning brief**, **system health watch**) are **OFF by
default**; enable them in Settings. Quiet hours 23:00–06:00 defer jobs; missed jobs
catch up on the next launch tick.

## Privacy

- Stored **only on your PC**: encrypted API key, action log (`bridge\jarvis.db`),
  pinned rules, reminders, scheduled jobs, browser profiles.
- Sent to Google's Gemini API: your spoken/text commands (to think and speak).
  Screenshots are sent to Gemini only during an explicit "computer use" command,
  kept in memory, and never stored unless you ask.
- No telemetry, no ads, no data selling. **Wipe everything**: uninstall with data
  wipe, or delete the `bridge\jarvis.db`, `*.dpapi`, `*.json` state files.

## Computer use & safety

- *"Computer use: click … and type …"* runs a bounded (max 5 steps) screenshot →
  vision → UI-action loop on real apps. It refuses password/banking/lock/payment
  screens. **Kill switch:** say "stop", press Esc, or **Ctrl+Shift+Esc**.
- Payments/purchases are **never auto-executed**: JARVIS prepares, waits for one
  spoken "confirm", and (having no payment integration) still does not pay — it tells
  you honestly.
- Every state-changing action is logged *before* execution with a reverse operation:
  say **"undo that"**, **"undo the last 3 things"**, **"show action log"**, or
  **"what did you do while I was away?"**

---

# J.A.R.V.I.S. — Build Your Own JARVIS Assistant

A voice assistant with an Iron-Man screen (matches the *Build Your Own JARVIS* visual guide).
Talk in **English, Tamil or Tanglish** — JARVIS replies in English, out loud, and shows the
result on screen at `localhost:5173`.

## How it works

```
You ──speak/type──▶ Screen (src/, Chrome) ──▶ Bridge (bridge/server.js, Node)
                                                  │            │
                                          Claude Code CLI   Windows laptop
                                          (your login)      status · Wi-Fi · apps · folders
```

Two halves run on your laptop. The only paid account needed is Claude — the bridge reuses
your **Claude Code login** (`claude -p`), so no API key is required; usage counts against
your Claude plan. Laptop control, news, weather and tasks also work fully offline/locally.

## Setup (Part 3 of the guide — once)

1. Install **Node.js 20+ LTS** from nodejs.org, confirm `node --version`.
2. Install Claude Code: `npm install -g @anthropic-ai/claude-code`
3. Log in once: run `claude`, log in in the browser, then `/exit`.
4. Optional (never required): set `SERPER_API_KEY` (faster news, serper.dev) or let the
   browser voice handle speech — ElevenLabs is not needed; the built-in voice list in
   Settings includes Google UK English Male when available.

## Run (Part 4)

Double-click **`Start JARVIS.bat`** → Chrome opens `http://localhost:5173` → click
**INITIALISE** → Allow microphone → say **“Hey Jarvis”**.

* Keys: `Space` talk without the wake word · `C` type · `S` settings · `Q` mute · `V` voice
* Stop: close the black window.

## Talk (Part 5)

| Say | What happens |
|---|---|
| “Ennoda laptop charger, RAM, battery ellam sollu” | Speaks + shows System Status panel |
| “Today AI updates enna?” / “Today cricket score enna?” | Live news/sports panel |
| “Inniku weather eppadi irukku?” | Weather for your location (geolocation) |
| “Downloads folder open pannu” | Opens the folder |
| “Wi-Fi off pannu” / “Wi-Fi on pannu” | Switches Wi-Fi |
| “Antigravity open pannu” / “VS Code open pannu” | Opens the app |
| “Add a task: call the client at 5” / “show my tasks” | Task list (saved in `bridge/tasks.json`) |
| “Hey Jarvis, Claude open panni Diwali products UI website panni thaa” | Opens Claude desktop app, new chat, types & sends your request live. Hands off keyboard for ~5 s. (“cloud”/“cloth” are understood as Claude.) |
| “Build me a to-do list app” | Builds quietly in background, saves to `%USERPROFILE%\JARVIS Projects\…`, opens when done. Ask “project status?” anytime |

### Real browser automation (CDP, system Chrome/Brave — no extra download)

Voice and chat both execute real tasks in a controlled browser window:

- “Search for cricket score” / “Google ISRO” → navigates Google search live
- “Open youtube” / “open github.com” → real navigation
- “Give me the link for X” → searches, verifies the URL actually responds, returns it
- “Download Brave” (also Chrome, VS Code, Spotify, Discord, Telegram, VLC, OBS, Python,
  Node.js, Git, Zoom…) → opens the official page, finds the real Windows installer link,
  downloads it into `Downloads`, and monitors completion
- “Type mars mission in search box” → fills + submits the page search box
- “Click <button text>” → clicks a matching button/link on the current page
- “Scroll down / up / to the top”, “go back”, “forward”, “refresh” → real page navigation
- “Type <text> in the <field name> field” → fills that form field by label/placeholder

### Images setup (get a free Pexels/Unsplash key)

Topic answers show a hero image + inline images with captions and sources, fetched live.
Works **without any key** via Wikimedia Commons → Openverse → Bing/DuckDuckGo fallbacks.
For higher-quality curated photos add ONE free key (either is enough) in **Settings (S) → Image section**, or in `bridge/.env`:

- **Pexels (recommended, instant):** https://www.pexels.com/api/ → create free account → copy API key → paste into `PEXELS_API_KEY`.
- **Unsplash:** https://unsplash.com/developers → New Application → copy Access Key → `UNSPLASH_ACCESS_KEY`.
- **Google CSE (optional):** create a Programmable Search Engine, enable the Custom Search API in Google Cloud, then set `GOOGLE_CSE_API_KEY` + `GOOGLE_CSE_CX`.

Keys stay on the bridge (Settings fields never show them back). Verify anytime with **Settings → Test image search**.

### Universal website access (any public site, no fixed list)

Architecture, driver decisions and limitations: `docs/web-agent.md`. Real-browser evidence
(spike, resolver battery, interactions, voice e2e): `docs/web-agent-proof.md`. Audit of what
used to be hard-coded/demo-like: `docs/web-audit.md`.

“Open HP website”, “open microsoft.com”, “visit bbc news”, “open <anything> in Edge” —
voice or chat. Resolution chain: explicit domain → known-site fast path → **verified**
domain guess (`hp` → `https://www.hp.com`, HTTP-checked) → scored web-search result →
last resort opens the search-results page. It never dead-ends on “could not find this
website”. Local/private addresses (`localhost`, `192.168.…`, `file:`) are refused.

**Multi-browser:** Settings (S) → *Browser for websites*: Auto / Chrome / Brave / Edge /
Firefox (saved in `bridge/browser-pref.json`, or say “…in Brave”). Chrome, Brave and Edge
are driven over CDP with their own automation profile, so clicks/forms/scroll work in the
browser you picked. Firefox has no CDP page control, so JARVIS launches Firefox with the
real URL — navigation is real there, in-page automation is not claimed. If the picked
browser is not installed, it falls back to the controlled browser and says so.
`GET/POST /api/browsers` exposes availability + preference. Every resolution, navigation
and job (`completed/failed`, final URL + page title) streams to the Live Activity panel (A).

The **Live Activity panel** (bottom-left, toggle `A`) streams every navigation, search,
click, download and job status (running / completed / failed / needs-your-click) in real
time via SSE (`/api/activity/stream`, history at `/api/activity`, jobs at `/api/jobs`).
Nothing is simulated: statuses come from the actual browser/download events.

General questions use a brain chain — **no Claude plan needed**: Claude Code login (if
signed in) → free keys if set (`GEMINI_API_KEY` from Google AI Studio, or `GROQ_API_KEY`
from groq.com — both have free tiers) → Ollama local model on `localhost:11434`
(`OLLAMA_MODEL`, e.g. `qwen2.5:0.5b` for a small download) → Wikipedia + DuckDuckGo
instant answers (no key, factual questions like “capital of Tamil Nadu?”).
Recognition language (English (India) /
Tamil (India) / …) is in Settings (`S`) — English (India) usually understands Tanglish best.

## Voice setup (English + Tamil)

- Speak **Tamil, Tanglish or English** — replies come back in your language (auto-detect
  per utterance). Say **"Tamil la pesu"** or **"Speak English"** any time to switch the
  reply language stickily (Settings → Reply language mirrors it).
- Spoken replies use **Gemini TTS first for Tamil** (real Tamil speech) and the instant OS
  voice for English, each falling back to the other automatically — every step is logged
  in the Live Activity panel (`mic_open`, `stt_partial/final`, `lang_detected`, `intent`,
  `llm_first_token`, `tts_request/fallback`, `playback_end`, barge-in).
- Barge-in: just start speaking while JARVIS replies — playback stops and it listens.
- For instant local Tamil speech without the Gemini round-trip, install the Windows Tamil
  voice once: Settings → Time & language → Language & region → Tamil → add speech voice.
  (Not required: Gemini Tamil TTS works without it, just a few seconds slower.)
- Test evidence and honest limitations: `TEST_REPORT.md`; root causes: `AUDIT.md`.

## Safe by default

JARVIS can look at system status and do the everyday actions above. Risky actions
(deleting files, sending messages) stay switched off unless you enable them in Settings.

## Layout

```
Start JARVIS.bat   double-click to run
bridge/server.js   the brain: Claude CLI + Windows control + news/weather APIs (zero deps)
src/index.html     the screen: Iron-Man UI, wake-word voice, panels, settings
src/app.js · style.css
```
