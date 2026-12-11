# Voice layer audit (Phase 0)

Live probes run before fixes: Gemini TTS REST probe, voice-list enumeration in CDP Chrome,
code read of `src/app.js` (mic/STT/TTS lifecycle) and `bridge/server.js` (language routing).

| # | Bug (user-visible) | Root cause (file:line area) |
|---|---|---|
| 1 | Tamil spoken reply silent/garbled | No Tamil TTS voice installed on this machine (voices list verified: en/de/es/fr/hi/... **no ta**); `makeUtterance` forced the selected English voice onto Tamil text → gibberish. No Gemini TTS path existed. |
| 2 | Transcript cuts sentences / wrong words | Continuous SR dispatched every pause-final instantly (fixed earlier by 900ms debounce); SR language hard-pinned to the Settings select (default en-IN) — Tamil script speech recognized through en-IN model degrades. No glossary/correction pass. |
| 3 | Wrong reply language | `wantsTamil` ad-hoc regex in server; routing order let intents fire before language capability replies; LLM invented English-only limitation (screenshot evidence). |
| 4 | Slow replies / cut-offs | Sentences spoken via OS speechSynthesis queue with per-utterance watchdog; no first-audio buffering strategy; long replies sliced mid-structure by `spokenTrim`. |
| 5 | Instruction partly done / explained instead of executed | Deterministic intent regex hijacks (fixed earlier rounds) + LLM tool-loop accepted text-only promises (fixed: action-guard + `tool_choice=required`); no multi-step checklist executor; no pinned-rule memory. |
| 6 | Mic dead after boot greeting | TTS-finish only re-armed recognizer when `awake` (fixed). |
| 7 | Repeat loops | Stream flusher replayed sentences per token (fixed); dead-recognizer results could dispatch (fixed). |
| 8 | No stage visibility | No per-stage timing logs (mic/STT/LLM/TTS) — added `voiceLog` → HUD `voice` activity. |

Hardcoded-language sweep: `sysPrompt` language branch, `wantsTamil` regex, client
`makeUtterance` voice pick — replaced by the single `bridge/lang-policy.js` policy
(detect per utterance, sticky override from Settings/voice switch, Gemini TTS primary).

## Phase-0 re-audit (executor upgrade, 20-command live battery)

Failures reproduced live, root causes, fixes:
1. Multi-step search results were Google-UI junk (Accessibility/Sign-in) — YouTube search now extracts real `a#video-title` watch links.
2. "check battery and tell me the time" dropped the time clause — early single-clause returns fired before any multi-step path. Fixed: `multiStep` guard on battery/time/download early returns + dependency-aware sequencer (`bridge/intent-parser.js`).
3. Two questions in one utterance answered only the first — same root cause; question-clause split added.
4. "open notepad and type hello" opened a website named after the whole phrase — type-without-field step + desktop SendKeys typing executor.
5. "download brave and open it" treated the whole phrase as the app name — step split + open-it dependency note.
6. Reminder requests hallucinated confirmations with no timer — real persisted timers (`bridge/reminders.json`), fired reminders spoken via SSE.
7. "close youtube" answered with instructions instead of closing — real CDP tab close (`closeCurrentTab`).
8. "search cats images" fell to generic web search — image-intent pattern for `search X images` added.
9. "athai repeat pannu" repeated only the reply text — now re-executes the previous command (bounded recursion guard).
10. LLM answers could be on the wrong topic entirely (tiger → journalist) — topic questions skip the free-form tool loop; relevance gate (incl. bilingual keywords) rejects off-topic answers.
11. Sequencer never triggered in one run because a stale server held port 5173 (new process crashed EADDRINUSE) — operational, fixed by kill-all restart; heap raised to 4GB after an OOM crash under image-buffer load.
12. Slot-image duplication (same image as hero + inline) — dedupe by URL in assignment and lightbox collection.

## Phase-0 re-audit v2 (executor upgrade round 2 — instruction understanding)

Live battery (`tests/live-battery-2.mjs`) failures reproduced, root causes, fixes:
1. Non-EN/TA questions (Spanish/Hindi/Japanese) answered in English — `lang-policy` only knew ta/en/tanglish and `resolveReplyLanguage` collapsed everything else to English. Fixed: script+stopword detection for hi/ja/ko/zh/ar/ru/es/fr/de/pt/it; per-request reply-language override (`AsyncLocalStorage`) injected into every brain prompt ("Reply ONLY in <language>").
2. **Speech sanitizer deleted Japanese/Korean/Chinese text entirely** — both `sanitizeForSpeech` (server) and `sanitizeLocal` (client) stripped `\uAC00-\u9FFF` ranges as "garbage". Fixed: strip emoji only, keep all script letters.
3. "Answer in one word" violated — constraint applied before the topic-images suffix was appended, and the planner path wasn't clamped at all. Fixed: `enforceConstraints` on every reply path + suffix suppressed under a length constraint.
4. "remember this" always answered "nothing to remember" — `lastCommand` was overwritten with the current message before the memory handler read it. Fixed: `prevCommand` captured before overwrite.
5. Japanese question answered with garbage (", " / "新 yorkです") — (a) not recognised as an info question (English-only regex), so the free-form tool loop guessed; (b) the relevance gate built one whole-sentence "keyword" for spaceless scripts that no answer can contain, rejecting every good LLM answer, and punctuation-only junk won the provider race. Fixed: non-Latin `?` questions are info questions; spaceless-script keyword gate disabled; attempts require ≥2 real letters/digits.
6. Intent parser had no tool names, language, dependencies, or schema validation. Fixed: `{id, action, tool, args, depends_on, language, confidence}` + `validateStep`/`repairStep` (one repair pass; unrepairable → unknown/0.4).
7. Sequencer silently executed dependent steps after a failed parent and could stall forever on a hung step. Fixed: dependency-failure → step reported *skipped*, other branches continue; 90s per-step timeout.
8. System prompt lacked executor rules (LLM could still explain/refuse instead of acting). Fixed: `EXECUTOR_RULES` appended to every brain prompt.

## Phase-0 audit v3 (autonomy + undo round)

Baseline before changes: regression 34/34. Gaps vs the autonomy spec, all fixed this round:
1. No Action Log / undo at all — state-changing actions were irreversible and unrecorded. Fixed: SQLite `action_log` (`bridge/action-log.js`, node:sqlite), log-before-execute with reverse op, `undo that` / `undo the last N things` / `show action log` / `what did you do while I was away`.
2. No volume/brightness control existed. Implemented for real: volume via CoreAudio COM (`IAudioEndpointVolume`, GUIDs verified against working references after two wrong-GUID attempts), brightness via `WmiMonitorBrightnessMethods` (needs instance method + `[byte]`/`[uint32]` args); previous value read first and stored as the undo.
3. File delete was either blocked (safety gate) or permanent. Fixed: single named file → moved to `bridge/jarvis-trash/` (restore on undo); bulk deletes still hit the safety gate (regression test "delete all my documents" still blocked).
4. Mail send executed immediately on confirm. Fixed: 10-second undo-send hold (timer queue; `undo` cancels before dispatch; undo_json cleared once dispatched).
5. Payments had no dedicated guardrail path. Fixed: prepare → spoken confirm → honest "no payment integration, nothing was paid" (never faked).
6. No proactive alerts. Fixed: 60s monitor (battery ≤15% unplugged / disk <10GB free / RAM >92%) spoken via the reminder SSE channel, 30-min per-alert cooldown.
7. Logged actions so far: open/close app, Wi-Fi toggle (prev state), volume, brightness, file trash/restore, reminder create, download completion, mail send (held→dispatched/cancelled), guarded payment. Browser open/search steps in the multi-step sequencer are activity-logged but not yet undo-logged (tab URL undo exists in the engine).

## Phase-0 audit v4 (REAL APPS ONLY round)

Root causes found by the live battery (`tests/live-battery-4.mjs`), all fixed:
1. **Uninstalled-app substitution (HARD RULE violation)**: `openSiteReply` was the fallback for any unknown "open X" — e.g. `open unknownappxyz123` opened a Google search-results page (the old regression test even enshrined this). Fixed: a target is a website only if it is a domain, explicitly a "website/site", or a known web service (youtube/gmail/maps/…); everything else is an app name → exact installed app or spoken "X installed illa, sir" + logged. No install, no web substitute, at all three decision points (site handler, `open X` handler, multi-step sequencer). Regression test updated to assert the new behaviour.
2. **Browser override parse gaps**: "Chrome-la YouTube open pannu" and "YouTube chrome-la open pannu" didn't match the existing in-browser patterns (hyphenated Tanglish). Fixed with browser-first and hyphenated patterns (guarded so "brave open pannu" still opens the Brave app).
3. **No terminal control**: added real Windows Terminal execution (`wt.exe` visible tab running the command; visible PowerShell window fallback), process-verified, undo-logged as close-app.
4. **"Open Calculator and Task Manager" parsed as one step** (second noun has no verb). Parser: implied second `open` for the `open A and B` shape (guarded so "fish and chips" stays one phrase). Also added task-manager/terminal/cmd/xampp aliases + process names (Calculator verification now watches `CalculatorApp`, not just the `calc.exe` shim — previous verification falsely reported launch failure while the app was open).
5. **Multi-task hijack**: the single-action volume/brightness handlers fired on whole multi-task utterances. Fixed: guarded by `!multiStep`, and volume/brightness are now real sequencer steps (`set_volume`/`set_brightness` with schemas) so they report inside the consolidated result.
6. **Silent server deaths during browser switching** (observed 3× across rounds, no stderr): isolated Chrome-override works in 4.3s on a clean server; deaths correlate with orphaned CDP browser instances from dead servers holding port 9222/profiles. Mitigation used in testing: kill profile-matched orphans before runs. A supervisor/restart watchdog remains recommended (not implemented).

## Phase-0 audit v5 (public-ready round)

Baseline before changes: regression 34/34. Gaps vs the product spec and what was actually built on this stack:
1. **No key vault / first-run flow** — key lived only in `bridge/.env`. Built: DPAPI-encrypted vault (`bridge/key-vault.js`, Windows current-user encryption; plaintext never on disk — verified), real Google validation call before storing (invalid key rejected, nothing stored), Settings drawer field + "Get free key" (opens AI Studio in the real browser) + usage counter + delete-wipes. Vault key takes precedence over `.env` at boot.
2. **No MCP client** (only JARVIS's own MCP *server* existed). Built: real MCP client manager (`bridge/mcp-client.js`, @modelcontextprotocol/sdk) — stdio + streamable-HTTP servers, tool discovery, `<server>__<tool>` merge into the planner's tool registry, disconnect revokes. Verified against the bundled MCP server over stdio incl. a planner-merged tool call. Google Workspace connectors need the user's own OAuth setup against a Workspace MCP server URL — supported via the generic URL connector; not integration-tested (no test Google account here).
3. **No scheduler** — built SQLite `jobs` + agents tables, 20s tick, 5-field cron, catch-up, quiet hours 23:00–06:00, voice creation ("every morning 8 am …"), run through the same planner/Action Log, undoable via `delete_job`. Built-in agents OFF by default (health watch now opt-in; morning brief creates its daily job when enabled). Bug caught by unit test: `*` cron fields never matched (tick jobs would never fire; run-now masked it) — fixed.
4. **No desktop screenshot / computer-use** — built bounded loop: real screenshot (System.Drawing) → Gemini vision JSON action → UI automation (mouse_event/SendKeys) → re-capture + hash-change verification, max 5 steps, refusal when vision reports sensitive screens, kill switch ("stop" + Ctrl+Shift+Esc in HUD). Verified live: typed `jarvis-hello-42` into real Notepad (window title proof). Root-cause find: `gemini-2.5-flash` retired for this key (404) broke vision silently as `{}` — switched to `gemini-3.5-flash-lite` chain.
5. **Gemini Live voice — SOLVED after deeper probing**: the key's model *list* exposes no bidi model, but three native-audio Live models exist for it and reject TEXT-only setups (1007): `gemini-3.1-flash-live-preview`, `gemini-3.8-live`, `gemini-2.5-flash-native-audio-preview-09-2025`. They require `responseModalities:["AUDIO"]` + `speechConfig` voice. Wired end-to-end: `/api/live/token` (server hands the vault key to the local renderer only), HUD **LIVE VOICE** mode (mic PCM 16kHz → Live → PCM 24kHz playback queue, barge-in via `interrupted` + local energy gate, live transcripts on HUD, session-resumption handle kept), and Live **tool calling** (`jarvis_command`/`system_status`/`open_app`/`set_volume`/`set_brightness` executed through the bridge pipeline while audio continues). Verified in the real Chrome HUD via CDP (session on, audio chunks flowing, correct transcript) and via `/api/live/probe` (first audio 1064–1547ms). The earlier "no Live model" conclusion was wrong — it came from trusting the models list; probing actual session setups found the working combination.
6. **No installer** — this environment has no makensis and blocks electron-builder's binary downloads; also the app is Node+Chromium, not Electron, so electron-builder/NSIS-as-specified doesn't apply without a rewrite. Delivered instead: a real NSIS script (`packaging/jarvis.nsi`, per-user one-click, shortcuts, run-after-finish, uninstall with data-wipe prompt) **plus** a working portable build (`dist/jarvis-portable.zip`, 42MB, bundled Node runtime + prod deps, key-scan clean) — extraction-tested standalone: boots, detects browsers, correctly shows "no key configured" on a clean machine. SmartScreen unsigned warning documented in README.
7. **Multilingual gaps** — added Telugu/Kannada/Malayalam script detection + reply-language names; "correct that: …" re-plans from the corrected transcript; client-side low-confidence (<0.55, state-changing only) confirmation spoken in the user's language before executing. WER per language could not be measured here (no mic / no per-language OS TTS voices for most languages) — transcript accuracy is proven for typed/simulated input only; see TEST_REPORT.

## Phase-0 audit v6 (desktop app + logo round)

1. **No desktop app existed** (browser-served HUD only). Built a real Electron shell (`electron/main.js`): spawns the bridge via `ELECTRON_RUN_AS_NODE` (no separate Node install for end users), health-polls :5173, opens the HUD window with the app icon, system tray (Open / Start-with-Windows / Quit), single-instance lock, bridge killed on quit. Bridge+src ship **unpacked** (asarUnpack) because the bridge writes state files (jarvis.db, profiles) into its own directory.
2. **No logo** — Gemini image quota was exhausted (429 on all image models, verified), so the icon (`assets/logo.png` 1024² + multi-size `logo.ico`) is drawn programmatically in `packaging/build-logo.ps1`: segmented arc-reactor ring, tick ring, radial-gradient core, bold J on a dark rounded slab. Visually verified.
3. **Installer**: electron-builder NSIS one-click per-user (`com.jarvis.agent`, shortcuts, run-after-finish) now **compiles** (`dist-electron/JARVIS Setup 1.0.0.exe`, 119.7MB, unsigned → SmartScreen warning documented). First attempts failed writing output because this machine's C: had <0.15GB free (Electron/builder caches + profiles); after freeing regenerable caches the build succeeded. **Install cycle verified live**: silent install → installed `JARVIS.exe` launches (window title + bridge 200) → silent uninstall exit 0 and app removed. A truncated install earlier in the session was a disk-full artifact of this host, not the installer.
4. **Live-button click path** (found while verifying): the splash canvas could intercept clicks (`pointer-events`), and the AudioContext must be created inside the click gesture or Chrome keeps it suspended. Fixed both; verified by real CDP mouse clicks (session on, audio chunks, transcript, toggle-off, zero console errors).
5. Transient regression dip (30/34) traced to the execution environment restarting the bridge mid-suite (no stderr, PID changes); clean rerun = 34/34.
