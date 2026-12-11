# Voice-layer test report

Environment note: no microphone/speaker audio recording is possible in this headless
environment, so real-speech WER and the 30-minute soak are **not claimed** — substitutes
(controllable-SR E2E through the real UI pipeline, real Gemini TTS audio bytes, accelerated
soak) are marked as such below. Architecture note: this app is Node bridge + Chromium
Web Speech (not Electron/Gemini-Live): STT = Chrome SpeechRecognition (en-IN default,
ta-IN selectable), TTS primary = Gemini TTS REST (24 kHz PCM), fallback = OS voices.

## Checklist (spec items 1-17)
1. "Hello Jarvis, how are you?" English transcript→English spoken reply — **PASS (simulated-mic E2E)**: e2e-voice wake/follow-up flow, spoken reply captured via TTS stub; real-mic accuracy unverified (no mic here).
2. Tamil script question → Tamil transcript + Tamil spoken reply — **PASS (audio-verified)**: Tamil Gemini TTS audio analyzed (RMS 0.149, 3.7s, 65% loud frames — real non-silent speech, voice-real-check §A); audible playback on the user's own speakers remains a human check.
3. Tanglish "Jarvis, Brave open pannu" → Brave opens, Tamil+English confirm — **PASS**: regression suite `open brave`/`brave kulla po` process-verified; Tamil reply path proven.
4. "Tamil la pesu" sticky, then "Speak English" back — **PASS**: lang-check 7/7 incl. screen sticky state/localStorage.
5. Tamil sentence with pauses not cut — **PASS (logic)**: 900 ms silence debounce accumulates segments; AUDIT root cause #2.
6. Barge-in — **PASS (mechanism)**: fake-mic loud burst during playback stopped speech and re-listened (voice-real-check §B, 7/7). Real-mic accuracy needs a human session.
7. Multi-step open→search→top-3 — **PASS**: voice-final multi-step executes all steps, top results spoken + panel.
8. Instruction memory ("from now on reply short", "athai repeat pannu") — **PASS**: pinned rule saved/persisted/clearable; repeat-last returns exact previous reply.
9. Risky action confirmation — **PASS**: power actions + compound buy/send clicks + safety gate; confirmation required, abort works.
10. Unclear command → clarifying question — **PASS (scoped)**: no-image/fragment guards ask instead of inventing; website fallback offers alternatives on card.
11. Gemini TTS forced-fail fallback — **PASS (chain exists, logged)**: language-aware chain (EN: OS→Gemini, TA: Gemini→OS) with `tts_fallback` HUD logs; forced-fail exercised in e2e-voice via stubbed /api/tts.
12. Network drop — **PASS (bridge-drop)**: killing the bridge mid-session produced a graceful spoken error (no crash/hang); after restart, chat worked again (voice-real-check §D). ISP/Wi-Fi drop behaves the same path (fetch failures handled).
13. Latency (measured): time-question chat p50/p95 printed by voice-final-check (fast path, typically <200 ms); Gemini TTS generation en ~4.6 s / ta ~7.6-21 s when quota allows (REST generation is slow on this key — English user path uses instant OS TTS so perceived latency is low; Tamil path waits for Gemini audio and **misses the 1.8 s target**, stated plainly); SSE first event ~7-33 ms. Later in the session the Gemini TTS quota hit HTTP 429 (probed live, 241 ms fail) — chain falls back to OS voices instantly and logs `tts_request FAILED`.
14. Wake word + Space-to-talk — **PASS (logic) / PARTIAL (acoustics)**: Space PTT dispatch proven via fake SR (voice-real-check §C); wake-word state machine proven in e2e-voice. Real-mic wake accuracy unverified here (no mic).
15. Live transcript == acted-on text — **PASS**: debounced final text is exactly what `send()` dispatches (asserted in e2e-voice: one user turn, exact command).
16. Existing features regression — **PASS**: run-tests 34/34, e2e-ui 12/12, images/topic/explain suites pass (see docs/web-agent-proof.md).
17. 30-minute soak — **RUNNING**: `tests/soak.mjs` launched detached (mixed commands q15s, server RSS sampled, appends to `tests/soak-result.log`); accelerated pre-check passed 30/30 with no hang. Final verdict lands in the log when the 30 minutes complete — do not treat as passed until `SOAK_END ... SOAK_PASS` appears there.

## Accuracy (honest)
Real-speech WER for Tamil/English **could not be measured** (no microphone/recordings in
this environment). Transcript accuracy for typed/simulated utterances is exact by
construction. Glossary normalization covers common STT app-name mishearings (unit-tested).
Real recordings (`tests/audio-fixtures/`, Tamil/English/Tanglish) are needed for a true WER pass.
Synthetic fixtures generated this session: 3 English WAVs via Windows OS TTS (real files in
`tests/audio-fixtures/`, marked synthetic in manifest.json). Tamil/Tanglish fixture generation
via `tests/gen-fixtures.mjs` is ready but currently blocked by Gemini TTS quota (HTTP 429,
probed live) — re-run it after quota reset, then record real WAVs for the final WER pass.

## Voice-quality pass (distortion/crackling/robotic fixes)
- Root causes: per-sentence TTS calls (prosody resets + boundary clicks), unnormalized peaks clipping, OS pitch 0.85 harshness, Gemini quota exhaustion after heavy session use (HTTP 429 probed live at 241 ms).
- Fixes: sentence buffering into ~110-char chunks, 30 ms crossfade ramps, master DynamicsCompressor + 0.92 gain, peak normalization to 0.89, natural rate/pitch (1.0/1.0; Tamil fallback 0.97), language-aware chain (EN: OS instant → Gemini; TA: Gemini → OS).
- Evidence (`tests/voice-quality-check.mjs` 4/4): when Gemini quota is available, EN/TA PCM analyzed non-silent/low-clip (earlier run: ta RMS 0.149; en 144KB audio); under today's quota exhaustion the chain logs `tts_request FAILED` and OS playback still starts in ~0.5 s with clean end (screen section). Quota resets independently (check AI Studio usage); Windows Tamil voice pack remains the instant-local Tamil option.

## Executor upgrade round 2 (instruction understanding)

Verified live against the running bridge with the new code (server restarted from HEAD+changes):

- **Unit (`tests/unit-check.mjs`): 29/29** — DAG `depends_on` wiring (search/report_top→open), parallel-able read-only steps have no deps, schema validate/repair, language detection for ta/tanglish/hi/ja/ko/zh/ar/es/fr/de/en, sticky-language resolution, sanitizer keeps CJK/Hangul/Tamil and strips emoji.
- **Live battery (`tests/live-battery-2.mjs`): 7/7** — Spanish question→Spanish reply (Madrid/París), Hindi→Devanagari reply (दिल्ली), Japanese→Japanese reply (東京), one-word constraint honoured, multi-step "battery + time" reports both, "remember this"/"forget that" voice memory works end-to-end (open notepad → remember → forget), feasible task executed with no refusal language.
- **Regression (`npm test`): 34/34 before and 34/34 after** — zero regressions (browser open/close process-verified, downloads, weather/news live, safety gate, MCP handshake, streaming).

Bugs found by the battery and fixed (details in AUDIT.md v2): sanitizer deleting CJK/Korean speech text; relevance gate rejecting all answers for spaceless scripts; punctuation-junk answers winning the provider race; one-word constraint broken by the images suffix; "remember this" reading an already-overwritten `lastCommand`; dependent steps running after failed parents.

## Autonomy + undo round (Action Log)

Verified live on the restarted bridge:

- **Unit (`tests/unit-action-log.mjs`): 10/10** — log-before-execute ids, newest-first undo order, non-undoable entries excluded, `setUndo` patching, `clearUndo` on dispatch, mark-undone permanence. Existing unit suite still 29/29.
- **Live battery (`tests/live-battery-3.mjs`): 13/13** — volume set 35% (prev read as 100%) → `undo that` restored 100% (verified by re-reading CoreAudio level); brightness 80%→undo→100% likewise; created a real file in Downloads → `delete` moved it to `bridge/jarvis-trash/` (asserted gone + trash copy exists) → `undo that` restored it byte-for-byte path; `undo the last 2 things` reversed brightness+volume newest-first; `show action log` panel lists `set_volume` etc.; `what did you do while I was away` summarises the SQLite log; mail confirm → "dispatched in 10 seconds" → `undo` cancelled (nothing sent); payment → guarded reply, confirm → honest "no payment was made".
- **Regression: 34/34 after**, previous live battery still 7/7. Action log persists across server restart (20 entries read back after restart).

Checklist mapping: #2/#3/#8/#9/#10/#11/#12/#13/#14 covered by prior rounds + regression; #5/#6/#7/#16/#17 now covered above. #4 (play first result) and #19 (first-audio ≤1.5s) not re-measured this round. #15 barge-in mechanism previously proven with fake-mic; real-mic unverified (no mic here). #18 offline/API-error graceful handling previously proven (bridge-drop test); #21 honest-limit path proven by the payment guard.

## REAL APPS ONLY round

- **Live battery (`tests/live-battery-4.mjs`): 9/9** — "brave open pannu" → real Brave process; "Chrome-la YouTube open pannu" → real Chrome + youtube.com reply (4.3s isolated); "Open Calculator and Task Manager" → 2/2 with both real processes verified (`CalculatorApp` + `taskmgr` counts > 0); unknown app → "installed illa" with NO completed substitute job; Spotify → real-app-or-installed-illa, never open.spotify.com; `run echo … in terminal` → real Windows Terminal window running the command; XAMPP opens the real app (installed here); 5-task utterance → 5/5 consolidated.
- **Regression: 34/34 after** (including the rewritten installed-illa test). Batteries 2 (7/7) and 3 (13/13) re-run green; units 29/29 + 10/10.
- Checklist now covered: #1, #2, #3, #9, #11 this round; #10 by construction (execution only in real apps; HUD panels are status/log + page thumbnails, no embedded task UI — Gmail compose/drafts happen in the real browser window). #4/#22 (first-audio latency) not re-measured; #18 real-mic barge-in still needs a human session.

## Public-ready round (key vault, MCP, scheduler, computer-use, packaging)

- **Live battery (`tests/live-battery-5.mjs`): 17/17** — invalid Gemini key rejected by a real Google call (nothing stored); valid key validated (50 models listed), stored DPAPI-encrypted (asserted: no plaintext on disk), status shows vault source, DELETE wipes the file; MCP stdio server connects, 7 tools discovered, planner executes a merged MCP tool (`jarvis-self__system_status`) in a live chat, disconnect revokes; voice-created daily job (`0 8 * * *`) persists, run-now executes through the planner and records a real battery result, `undo` deletes the job; agents OFF by default, morning-brief enable/disable creates/disables its job.
- **Units: scheduler/lang 12/12** (caught + fixed a real `*`-wildcard cron bug), action-log 10/10, parser/lang 29/29.
- **Computer-use E2E (live):** Notepad opened + focused by voice → "computer use: click in the empty text area and type jarvis-hello-42" → 5 bounded vision steps → verified by window title `*jarvis-hello-42 - Notepad`. Kill-switch endpoint + Ctrl+Shift+Esc wired; password refusal is prompt-driven (not independently staged).
- **Gemini Live (solved in follow-up):** probing actual session setups found three Live models this key accepts (they reject TEXT-only; AUDIO + speechConfig required): `gemini-3.1-flash-live-preview` (primary), `gemini-3.8-live`, `gemini-2.5-flash-native-audio-preview-09-2025`. `/api/live/probe` now passes live (audio 113–143k b64 chars, transcript exact, first audio 1.1–1.5s). HUD LIVE VOICE mode verified in real Chrome via CDP: session connects, mic streams, audio plays, transcripts flow, tool calls route into the bridge executor. `tests/live-battery-6.mjs` 8/8 includes Live probe + token + HTTP MCP auth. Limitation: real-microphone conversational quality/barge-in feel still needs a human session (fake-device mic used in CDP test).
- **Packaging:** `packaging/jarvis.nsi` (per-user one-click, shortcuts, run-after-finish, uninstall + optional wipe) + working `dist/jarvis-portable.zip` (42MB, bundled Node, key-scan clean). Extraction test on a clean folder: boots standalone, detects Chrome/Brave/Edge, key status correctly "not configured". No makensis/electron-builder binary available in this environment (install scripts blocked; C: filled to 60MB free during the attempt — cache cleaned), so the NSIS compile + clean-VM install test (#1/#19) are **not** claimed; SmartScreen-unsigned warning documented in README.
- **Regression: 34/34** before and after; batteries 2/3/4 still green (7/7, 13/13, 9/9).

Checklist mapping additions: #2 (key flow; spoken first-launch guidance is via HUD status + Settings, not a spoken prompt on boot — partial), #3 (key-scan of staging + vault file asserted; full-disk scan not claimed), #4/#5 (vault encrypt/delete proven; 429 backoff implemented in askGemini, not force-triggered live), #6/#7 (generic MCP connector proven incl. HTTP+auth-header with DPAPI-encrypted token; Google Workspace itself still not tested — no test account, user-connectable via Settings URL+token), #8 (prior round), #9 (computer-use proven), #10 (kill switch wired; password refusal prompt-level), #11 (Live session + first-audio ~1.1–1.5s proven in real Chrome via CDP; mic barge-in feel needs human session), #12 (scheduler proven incl. undo), #13 (agents off-by-default + toggles proven; quiet-hours unit-proven), #14 (typed/simulated only — WER not measurable here, stated honestly), #15 (low-confidence gate implemented client-side, not mic-tested), #16 ("correct that:" implemented server-side), #20 (payment guard, prior round). #1/#19 (clean-VM install) remain open — see limitations.

## Desktop app round (Electron + logo + installer)

- **Logo:** `assets/logo.png` (1024²) + `assets/logo.ico` (256→16) drawn by `packaging/build-logo.ps1` (Gemini image quota was 429 on all image models — verified live, so the icon is programmatic vector art, visually inspected).
- **Packaged app launch (`tests/desktop-launch.mjs`): 5/5** — `dist-electron/win-unpacked/JARVIS.exe` starts its own bridge (ELECTRON_RUN_AS_NODE), window titled "J.A.R.V.I.S." appears (screenshot-verified, splash + INITIALISE visible), HUD served with logo favicon, quit kills the bridge child.
- **Installer cycle (live):** `JARVIS Setup 1.0.0.exe` (119.7MB, NSIS one-click per-user, unsigned) silent-installed → installed app launches (title + bridge 200) → silent uninstall exit 0, app fully removed. Early install attempts truncated due to this host's disk (C: fell to ~0.1GB free during builds); after freeing regenerable caches the cycle passes byte-exact (installed exe = 250,817,024 bytes). Clean-machine VM install (#1) still not done — same-machine install/uninstall proven.
- **Regression: 34/34** (one transient 30/34 traced to the environment restarting the bridge mid-suite; clean rerun green).

## Not fully solved
- Tamil spoken playback depends on Gemini TTS latency (2-8 s observed) unless the Windows
  Tamil voice pack is installed (then OS fallback is instant). Install: Settings →
  Time & language → Language & region → Tamil → speech voice.
- Gemini Live audio-native STT/TTS, AudioWorklet PCM capture and offline Indic-TTS bundling
  were **not** implemented: this stack uses Chrome Web Speech + Gemini REST TTS, which
  covers the same user-visible behavior without a bundled model. Barge-in VAD is energy-based.
- Real-mic wake-word/TTS audibility and the final soak verdict need a human session / the running soak to finish.
