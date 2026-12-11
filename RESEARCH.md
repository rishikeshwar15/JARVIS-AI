# J.A.R.V.I.S. — State-of-the-Art Research Compilation

_Compiled 2026-12-09 from current papers, benchmarks and technical notes. Every design
decision in `bridge/server.js` / `src/` is mapped to the research it comes from, with the
remaining gaps listed as a prioritised build roadmap._

---

## 1. Executive summary — where the field is in 2026

1. **Short desktop/browser tasks are largely solved; long workflows are not.**
OSWorld (369 real desktop tasks, execution-graded) went from ~12% (2024) to 72–86%
(2025–26, human baseline ~72%), but OSWorld 2.0's 108 long-horizon workflows
(median ~1.6 h human time, ~318 tool calls for the best agent) drop the best system
to ~21–78% depending on scorer, and **no agent finished tasks over ~163 minutes**.
Lesson for JARVIS: reliability on 1–5 step commands (open, search, download) is
achievable now; multi-app long workflows need checkpointing, step budgets and
recovery, not just better clicking. (arXiv:2404.07972 OSWorld 1.0; arXiv:2606.29537 OSWorld 2.0)
2. **Voice has converged on one architecture:** streaming cascaded pipeline
(ASR → endpointing → LLM → sentence-streamed TTS) targeting <800 ms perceived latency,
with end-to-end speech-to-speech models (OpenAI Realtime, Gemini Live) at 200–500 ms
as the premium alternative. (arXiv:2508.04721; LiveKit/Introl engineering notes, 2025)
3. **Tool access is standardising on MCP** (Model Context Protocol): Host ↔ Client ↔
Server, JSON-RPC over stdio/SSE, `tools/list` discovery. N×M integrations become N+M.
4. **GUI grounding is still the hard technical problem.** On ScreenSpot-Pro
(professional apps, tiny targets) the best published accuracy is ~62%
(UI-TARS 1.5, arXiv:2501.12326); DOM/accessibility-tree agents avoid grounding
entirely where available — which is why browser CDP (DOM) beats screenshot-clicking
for web tasks, and native screen agents (UI-TARS) are the frontier for desktop apps.
5. **Safety is structural, not prompted:** least-privilege tools, allowlists,
approval gates scaled to irreversibility, audit logs, kill switch. (NIST/OWASP agent
guardrail guidance, 2025–26)

---

## 2. Reference architecture (what production JARVIS systems look like)

```
                 ┌──────────────────────── ORCHESTRATOR ────────────────────────┐
                 │  ReAct / tool-calling loop: Thought → Action(tool) →       │
   voice/text ──▶│  Observation → … → final answer.  Plan-and-Execute wrapper  │
                 │  for multi-step goals.  Memory: session history + job log. │
                 └──────┬───────────────┬───────────────┬─────────────┬────────┘
                        │               │               │             │
                 ┌──────▼──────┐ ┌──────▼──────┐ ┌──────▼─────┐ ┌───▼────────────┐
                 │ SAFETY GATE │ │ BROWSER     │ │ DESKTOP OS │ │ PERCEPTION     │
                 │ risk tiers, │ │ CDP/DOM     │ │ processes, │ │ screenshot,    │
                 │ approval,   │ │ navigate/   │ │ shortcuts, │ │ UIA tree,      │
                 │ audit log   │ │ click/fill/ │ │ StartApps, │ │ DOM snapshot   │
                 │             │ │ download    │ │ files      │ │                │
                 └─────────────┘ └─────────────┘ └────────────┘ └────────────────┘

Voice path:  mic ─▶ streaming ASR (partials) ─▶ VAD/semantic endpointing ─▶ final text
             LLM tokens ─▶ sentence streaming ─▶ TTS ─▶ speaker (barge-in stops)
Brain path:  provider race (fast cloud) → local model (Ollama) → knowledge APIs
Observability: every tool call emits activity events (SSE) + job records (status)
```

Core agent loop (ReAct, Yao et al. 2022, arXiv:2210.03629): the model alternates
reasoning and tool calls, observing real results each step. Modern reasoning models
internalise the "thought" but the loop — *act, observe, verify* — is unchanged.
Plan-and-Execute wraps it for long tasks: decompose first, execute step-by-step with
checkpoints (Reflexion-style retry on failed observations).

---

## 3. Key papers & technical notes

### 3.1 Desktop / computer-use agents
| Work | Link | Takeaway for JARVIS |
|---|---|---|
| OSWorld (2024) | arXiv:2404.07972 | 369 real tasks, execution-based grading (no LLM judge). Copy this: grade our commands by *result* (process running? file downloaded? page title?), not by reply text. |
| OSWorld 2.0 (2026) | arXiv:2606.29537 | Long-horizon failure mode: agents loop/stall after ~150 min. Need step budgets, checkpoints, give-up-with-report. |
| UI-TARS (ByteDance, 2025) | arXiv:2501.12326 | Native screenshot GUI agent, unified action space, reflective online traces. 24.6 OSWorld @50 steps, 46.6 AndroidWorld. Future local GUI brain candidate (7B) — too heavy for this laptop today. |
| Windows Agent Arena (2024) | — | Windows 11 VM twin of OSWorld; relevant since this project is Windows-only. |
| ScreenSpot / ScreenSpot-Pro | — | Grounding benchmarks; pro apps are hardest (targets ~0.07% of screen). Progressive cropping (ScreenSeekeR) +254% — crop-then-click strategy. |
| CogAgent / UFO lineage | — | UIA-tree + screenshot hybrid agents for Windows. Our path: UIA/AppActivate + process API now, screenshot grounding later. |

### 3.2 Browser agents
| Work | Link | Takeaway |
|---|---|---|
| WebArena (2023) | arXiv:2307.13854 | Self-hosted SaaS clones, reproducible end-to-end tasks. Best signal for "can it navigate SaaS UIs". |
| Mind2Web (NeurIPS 2023) | arXiv:2306.06070 | 2,350 real-site tasks, step-level action prediction. MindAct's two-stage design (small model ranks candidate elements → LLM picks) is exactly our DOM find-by-text approach, generalised. |
| Mind2Web 2 (NeurIPS 2025) | — | Long-horizon live-web synthesis, Agent-as-Judge tree rubrics. |
| Online-Mind2Web (2025) | — | Live-site execution; most agents <40% — real-web drift is brutal; verify results, don't trust clicks. |
| VisualWebArena | — | Screenshot-only agents; useful when DOM is unavailable (canvas apps). |
| BrowseComp (2025) | arXiv:2504.12516 | Hard browsing/retrieval questions — the "find me the correct link" problem class. |
| BrowserGym | — | Unified harness wrapping the above behind one interface — model for our own regression suite. |

**Architecture conclusion:** DOM/CDP-first (structured, reliable), screenshot grounding
only as fallback. Our CDP implementation (`bridge/server.js`: navigate, evaluate-click,
fill, download-behaviour) follows MindAct's principle without the ML ranker yet.

### 3.3 Voice pipeline (2025–26 SOTA)
| Work | Link | Takeaway |
|---|---|---|
| Low-latency end-to-end voice agents (2025) | arXiv:2508.04721 | Streaming ASR + quantized LLM + real-time TTS, sentence-level streaming; sequential chaining = cumulative delay. |
| LiveKit voice agent architecture (2025) | livekit.com/blog | Latency budget: transport <50 ms, STT first partial 100–200 ms, LLM TTFT 200–400 ms, TTS first audio 100–300 ms → perceived <1 s. |
| OpenAI Realtime / Gemini Live (S2S) | vendor docs | 200–500 ms, prosody preserved; tool-calling maturity varies — cascaded pipeline still wins on observability/control. |

**Our current pipeline** is cascaded browser-native (Web Speech API ASR/TTS) with
wake-word + push-to-talk. Research-prescribed upgrades: (a) stream LLM sentences to
TTS instead of waiting for full reply, (b) VAD-based endpointing instead of fixed
recognition windows, (c) barge-in (user speech stops TTS), (d) local Whisper for
offline/Tamil robustness (see §3.5).

### 3.4 Agent architecture: tool calling, planning, memory, MCP
| Work | Link | Takeaway |
|---|---|---|
| ReAct (2022) | arXiv:2210.03629 | Thought→Action→Observation loop; still the operating pattern. |
| AgentArch (2025) | arXiv:2509.10769 | Orchestration strategy + memory architecture drive more variance than model choice on enterprise tasks. |
| MCP specification (2025–26) | modelcontextprotocol.io | Host/Client/Server, JSON-RPC, `tools/list` discovery, transports stdio + streamable HTTP. Wrap our bridge tools as an MCP server → any MCP host (Claude Desktop, Cursor…) can drive this laptop. |
| LangGraph 1.0 (2025) | — | Production ReAct/plan-execute runtimes; reference for adding durable checkpoints. |

### 3.5 Tamil / Tanglish speech (directly relevant here)
| Work | Link | Takeaway |
|---|---|---|
| Whisper (Radford et al. 2022) | arXiv:2212.04356 | 680k h multilingual ASR; strong zero-shot base for Tamil. |
| Indic code-switched ASR (2022) | arXiv:2203.16578 | wav2vec2 multilingual + LID-before-monolingual routing: +5–51% from language-ID routing. Mirror of our auto language detect. |
| Biswas et al., Interspeech 2025 (PIER) | — | Fine-tuning Whisper-large on MUCS code-mixed data: MER 52.0→28.8; language-prompt effect matters. |
| AsyncSwitch (2025) | arXiv:2506.14190 | Synthetic code-mixed speech (translation+alignment+splicing) to augment Tamil-English training. |
| LoRA/QLoRA Tamil-English ASR (2026) | Springer EAAI | Parameter-efficient Whisper adaptation for Tanglish — the practical route to a small local Tanglish ASR. |
| LT-EDI 2025 Tamil ASR shared tasks | aclanthology.org 2025.ltedi | Dialect/speaker robustness; WER ~24–40% on hard spontaneous Tamil — set expectations, keep browser ASR (en-IN handles Tanglish well) as primary. |

### 3.6 Safety & permissions (non-negotiable for a desktop agent)
Risk-tiered autonomy (2025–26 consensus, NIST/OWASP-aligned):
- **Read/draft** → run freely, log everything.
- **Reversible writes** (open app, download file, create doc) → run + log + undo path.
- **External/irreversible** (send message, delete, payments, publish) → human approval
  gate showing exactly what will happen; destructive tools off by default.
- Policy enforced **outside** the model (allowlists, schema validation of tool args,
  least-privilege credentials), audit log of prompts/tool-calls/decisions, kill switch.
- Web content is untrusted input: page text must never grant new permissions
  (prompt-injection / "lethal trifecta" — private data + untrusted content + exfiltration channel).

---

## 4. Mapping: research → this codebase → gap

| Component | Research pattern | ✅ Implemented (`bridge/server.js`, `src/`) | 🔲 Gap / next step |
|---|---|---|---|
| Brain | Provider race + fallback chain | Claude CLI (if loggedIn) → Groq → Gemini 3.5-flash-lite → Ollama llama3.2:1b → Pollinations → Wikipedia/DDG; ~0.7–1.1 s measured | Streaming tokens to TTS (sentence-level) |
| Orchestration | ReAct loop | Deterministic intent router (regex) + brain fallback | True tool-calling loop: LLM chooses tools with JSON schemas, observes results, retries — replaces regex growth |
| Browser | CDP/DOM agent (MindAct principle) | System Chrome/Brave via CDP: navigate, search, click-by-text, fill+submit, downloads with behaviour API + progress events | Element ranking, multi-tab sessions, screenshot fallback (VisualWebArena style) |
| Desktop OS | StartApps/UWP + process API | App catalog (shortcuts + exe paths + `Get-StartApps`), open/close/switch, launch verification by process check | UIA tree control inside apps (buttons/text fields), window management API |
| Downloads | Official-source resolution | Official pages map + on-page installer link detection + download monitor job | Generic app resolver (search → official domain verify → installer) for any app name |
| Voice | Streaming cascaded pipeline | Web Speech ASR (wake word + Space PTT), en-IN/ta-IN, Tamil auto-reply + Tamil TTS voice pick | VAD endpointing, barge-in, local Whisper (Tanglish LoRA) offline path |
| Memory | Episodic + scratchpad | Session history (client), jobs/activity log (server) | Persistent summaries, user preferences, task templates |
| Observability | Execution-based grading (OSWorld) | SSE activity feed + jobs with real statuses; replies only after verification | Own task-suite harness (BrowserGym-style) with pass/fail per command, run on every change |
| Safety | Risk-tiered gates | Safe-by-default: no delete/send; downloads never auto-run installers; permission status surfaced | Approval modal for irreversible actions, tool allowlist config, audit export |
| Tools protocol | MCP | REST + SSE internal API | **MCP server wrapper** exposing same tools (`tools/list`) for Claude Desktop/Cursor reuse |

---

## 5. End-to-end build roadmap (prioritised)

**Phase 1 — Harden what exists (testing):** BrowserGym-style regression suite:
fixed command list (EN/Tamil/Tanglish × open/close/switch/search/link/download/fill/click)
graded by execution results (process alive, file exists, page title). Run after every change.
_This is the single highest-value next step — it converts "works on my test" into measured reliability._

**Phase 2 — Tool-calling orchestrator:** Replace regex intent growth with a ReAct loop:
tools as JSON schemas (`open_app`, `browser_navigate`, `browser_click`, `download_app`,
`system_status`, …), model picks tool → bridge executes → observation back to model →
final spoken answer. Keep deterministic fast-paths (maths, time, system) as tools too.
Add step budget (e.g. 12) + checkpoint log per OSWorld-2.0 lesson.

**Phase 3 — Voice streaming:** Sentence-stream Groq/Gemini tokens into TTS; VAD
endpointing; barge-in. Optional local Whisper node service for offline Tamil/Tanglish.

**Phase 4 — Desktop depth:** Windows UIAutomation bridge (Python `uiautomation` or
native) for in-app control (click text field in any app, read window text);
screenshot + Set-of-Marks grounding fallback for canvas apps.

**Phase 5 — MCP server + safety gate:** Expose bridge tools over MCP (stdio) so any
MCP host can drive this laptop; approval modal + allowlist config + audit export.

**Constraints to respect:** Windows-only APIs are features, not bugs (PDF guide);
C: free space is tight (~0.2 GB at last check) → zero-download design (system
Chrome CDP, built-in WebSocket) stays; any heavy model (UI-TARS-7B, Whisper-large)
needs an explicit space/budget decision first.

---

## 6. Key references (clickable)

- OSWorld — https://arxiv.org/abs/2404.07972
- OSWorld 2.0 — https://arxiv.org/abs/2606.29537
- UI-TARS — https://arxiv.org/abs/2501.12326
- WebArena — https://arxiv.org/abs/2307.13854
- Mind2Web — https://arxiv.org/abs/2306.06070
- BrowseComp — https://arxiv.org/abs/2504.12516
- ReAct — https://arxiv.org/abs/2210.03629
- AgentArch — https://arxiv.org/abs/2509.10769
- Voice agents (arXiv:2508.04721) — https://arxiv.org/abs/2508.04721
- Whisper — https://arxiv.org/abs/2212.04356
- Indic code-switched ASR — https://arxiv.org/abs/2203.16578
- AsyncSwitch — https://arxiv.org/abs/2506.14190
- MCP — https://modelcontextprotocol.io
- LiveKit voice architecture — https://livekit.com/blog/voice-agent-architecture-stt-llm-tts-pipelines-explained

---

## 7. Implementation status (2026-12-09, verified by `tests/run-tests.js` — 29/29)

- ✅ **Phase 1 test harness** — `tests/run-tests.js` (`npm test`): 29 execution-graded tests
  (process/file/job/page-title checks), exit codes 0/1/2.
- ✅ **Phase 2 orchestrator** — Groq function-calling loop (`runToolLoop`, 12 tools:
  open/close/switch app, web search, open website, download, find link, system status,
  weather, news, read-window UIA, add task) with observation feedback + step cap;
  deterministic fast-paths retained above it.
- ✅ **Phase 3 streaming** — `/api/chat/stream` Groq token SSE → browser speaks
  sentence-by-sentence as tokens arrive; Space = barge-in (cancels speech).
- ✅ **Phase 4 desktop depth (start)** — UIA window-text reading (`read_window`);
  app catalog from shortcuts + exe paths + `Get-StartApps`; close/switch via process API.
- ✅ **Phase 5 MCP + safety** — `bridge/mcp-server.js` (stdio MCP: initialize,
  tools/list, tools/call) forwarding to the bridge; safety gate blocks
  delete/send/pay intents with a PERMISSION panel + audit log entry, never silently.
- 🔲 Next frontier per research: screenshot grounding fallback (UI-TARS-class model),
  persistent long-term memory, local Whisper Tanglish ASR.
