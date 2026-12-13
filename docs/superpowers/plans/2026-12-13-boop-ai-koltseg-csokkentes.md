# Boop AI cost per user — reduction Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cut the AI cost of an average Boop user (15 chat questions, 4 meals a day, 10 recipes a month) from ~42 USD/month to ~16 USD/month, with no visible quality loss on deep questions.

**Architecture:** Three independent levers, each shippable alone, in this order: (1) config only: background features move to the cheap model, and the degrade threshold moves to 20 USD; (2) explicit prompt-cache breakpoints on the stable prefix of every OpenAI request, because GPT-5.6 implicit caching only hits byte-identical prompts; (3) a cheap classifier sends simple chat requests (logging, creating, short look-ups) down the existing `AnswerMode.FAST` path.

**Tech Stack:** Spring Boot, Spring AI 2.0.1 (on the official `openai-java` SDK, Chat Completions), OpenAI `gpt-5.6-terra` / `gpt-5.6-luna`.

**Spec:** folded into this plan (owner rule: a small invisible server change may fold spec + plan into one OK, no spike). Evidence: bd `mezo-r36n9.451` (notes + comment), the cost model artifact https://claude.ai/artifact/TX3cgTsK4L3Q6XuffMgmVu. Driving issue: `mezo-r36n9.453`.

## Measured facts this plan rests on

- Prices (llm_log `pricing_snapshot`): terra 2.0 / 12.0 USD per M tokens in / out, luna 0.2 / 1.2; cached read = 0.1x input. Cache write on GPT-5.6 = 1.25x input (30m).
- 30 days, owner: 13.39 USD. 62 % of all cost is uncached input, 26 % reasoning output. Terra cache share 24 %.
- A chat question today = 6.5 c (planner `conversation_plan` ~21k input tokens + `stream` ~13k, both terra). In the log the 1st and 2nd question of a burst read 0 cached tokens, the 3rd read 86 % and cost 2.6 c instead of 7.5 c.
- Background per day (steady 11-29..12-12): hypothesis 14 c, feed 3x4 c when it runs, character 5 c, brief 2.6 c, other nightly 2.4 c, weekly 1.5 c.
- OpenAI docs (developers.openai.com prompt-caching guide + Chat Completions reference, read 2026-12-13): Chat Completions accepts `prompt_cache_options: {mode: "implicit"|"explicit", ttl: "30m"}` for gpt-5.6+; an explicit breakpoint is `"prompt_cache_breakpoint": {"mode": "explicit"}` on a **content part** (array-form `content`, not a plain string), allowed on system/developer text parts; max 4 breakpoint writes per request (implicit mode uses one); implicit mode writes only at the end of the latest eligible message, so a static leading system message is NOT reusable on its own. `ttl: "12h"` is Responses-API only — out of scope.

## Global Constraints

- Production provider stays `openai`; tests keep `provider: gemini` — every OpenAI-only behaviour needs a unit test that does not call the network.
- Config keys in maps are bracket-quoted (`"[proactive_feed]"`), otherwise the binder splits on dots.
- `companion_hypothesis` and `companion_chat` stay on terra in Task 1 (owner: quality of observations and deep answers comes first).
- The chat prompt layout (volatile context after the user message, mezo-r36n9.391 / mezo-renhu) does not change; Task 2 only adds a marker.
- No personal data in config, logs, cache keys or tests; test messages are invented and marked.
- Owner-visible strings: Hungarian, never "Mezo", never emoji.
- ArchUnit layer rules; regenerate `docs/CODEMAP.md` when a covered file changes.

## Review Focus

1. **A user with the budget already past degrade** — every call must still go to luna; the new feature overrides must not beat the degrade branch (they don't: degrade is checked first in `LlmModelRouter.modelFor`). Pin with a router test.
2. **A request whose system prompt is a plain string under 1,024 tokens** — the breakpoint marker must not break the call (OpenAI ignores sub-minimum prefixes); the rewrite must keep the text byte-identical.
3. **A streamed chat answer** — the marker must reach the streaming request too, and `stream_options.include_usage` must survive (cost rows depend on it).
4. **A misclassified deep question** ("miért fáradok el délután?") sent to FAST — the classifier must default to ADAPTIVE on any doubt, error, timeout or unparsable answer.
5. **The user explicitly picked a mode** (THINKING or FAST in the app) — the fast path must never override an explicit choice.

---

### Task 1: Background features on the cheap model; degrade at 20 USD (config only)

**Files:**
- Modify: `backend/src/main/resources/application.yml` (`mezo.companion.llm.openai.feature-models`, ~line 886; `mezo.llm-log.budget.degrade-at-percent`, ~line 789)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/llm/LlmModelRouterTest.java`, `backend/src/test/java/io/mrkuhne/mezo/feature/companion/llm/LlmModelRoutingIT.java`

**Interfaces:**
- Consumes: `LlmModelRouter.modelFor(LlmProvider, ModelTier, CallKind)` (unchanged).
- Produces: nothing new; config only.

- [ ] **Step 1: Write the failing tests**
  - `LlmModelRoutingIT#productionYmlMovesBackgroundFeaturesToLuna`: with `provider=openai` and the real yml, inside an `LlmCallContext` for each of `proactive_feed`, `proactive_weekly_review`, `proactive_memoir`, `proactive_prediction`, `proactive_challenge`, `proactive_weekly`, `character`, `character_edition`, `companion_fact_merge`, `companion_profile`, `modelFor(OPENAI, SMART, SMART)` returns `"gpt-5.6-luna"`; for `companion_hypothesis` and `companion_chat` it returns `"gpt-5.6-terra"`.
  - `LlmModelRouterTest#degradeBeatsFeatureOverride`: a table with `featureModels = {"proactive_feed": "x-model"}`, budget level DEGRADED → returns the chat model, not `x-model`.
- [ ] **Step 2: Run, expect FAIL** — `cd backend && ./mvnw -q test -Dtest='LlmModelRouterTest,LlmModelRoutingIT' -Dmezo.test.use-testcontainers=true` → the IT fails on `proactive_feed` (terra). `degradeBeatsFeatureOverride` may already pass (it pins existing behaviour).
- [ ] **Step 3: Set config**
  - `feature-models`: the ten slugs above → `gpt-5.6-luna`, each bracket-quoted, with a comment citing `mezo-r36n9.451`/`.453` and the 14-day cost figures.
  - `degrade-at-percent: 67` (67 % of the 30 USD cap = 20.10 USD; the owner's "about 20 USD, then the cheap model"). Leave `throttle-cron-at-percent: 90` and `stop-at-percent: 100`. Update the yml comment history.
- [ ] **Step 4: Run, expect PASS** (same command).
- [ ] **Step 5: Commit** — `feat(api): background AI features on the cheap model, degrade at 20 USD (mezo-r36n9.453)`

### Task 2: Explicit prompt-cache breakpoint on the stable prefix

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/PromptCacheMarker.java`
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/OpenAiCompanionLlm.java` (`optionsFor` ~line 105, or the hook chosen in Step 1)
- Modify: `backend/src/main/resources/application.yml` (`mezo.companion.llm.openai.prompt-cache`)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/config/CompanionProperties.java` (the `Tier` record gains `PromptCache promptCache`)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/llm/PromptCacheMarkerTest.java`, `OpenAiCompanionLlmOptionsTest.java`

**Interfaces:**
- Produces: `final class PromptCacheMarker` with `static ObjectNode mark(ObjectNode chatCompletionsBody, int leadingSystemMessages)`. It sets `prompt_cache_options = {"mode":"implicit"}` and, on each of the first `leadingSystemMessages` messages that have `role` `system` or `developer` and sit before any other role, converts string `content` to `[{"type":"text","text":<same string>}]` and adds `"prompt_cache_breakpoint":{"mode":"explicit"}` to the LAST text part. Never more than 3 explicit breakpoints (the 4th write slot belongs to implicit mode). Never touches other messages. Returns the same node.
- Config: `CompanionProperties.Llm.Tier.PromptCache(boolean enabled, Map<String,Integer> leadingSystemMessages)` — default `enabled: true`, per-feature count of leading system messages to mark, default 1; `"[companion_hypothesis]": 2` (critique/revise carry the shared weekly context as the 2nd system message, stable across a night's hypotheses).

- [ ] **Step 1: Find the hook (spike, max 1 h, notes into the bd issue)** — in Spring AI 2.0.1 / `openai-java`, find how to (a) add a top-level body field and (b) change a message's `content` to array form with an extra property on a part. Decision rule, in order: an official per-request hook (`OpenAiChatOptions` extra body + SDK `additionalProperties` on the content part); else a request interceptor on the SDK's HTTP client (`com.openai` `HttpClient` wrapper or OkHttp interceptor) that applies `PromptCacheMarker.mark` to the JSON of `POST /v1/chat/completions` only, for both the blocking and the streaming client. The marker class stays pure either way, so Steps 2–5 do not depend on the choice.
- [ ] **Step 2: Write the failing tests** (`PromptCacheMarkerTest`)
  - `marksLastTextPartOfLeadingSystemMessage`: body `{"messages":[{"role":"system","content":"S"},{"role":"user","content":"U"}]}`, count 1 → `messages[0].content == [{"type":"text","text":"S","prompt_cache_breakpoint":{"mode":"explicit"}}]`, `messages[1]` unchanged, `prompt_cache_options.mode == "implicit"`.
  - `keepsTextByteIdentical`: a system string with Hungarian accents, newlines and `{}` → the part's `text` equals the input exactly.
  - `marksTwoLeadingSystemMessagesForHypothesis`: count 2 on `[system, system, user]` → both system messages marked.
  - `stopsAtFirstNonSystemMessage`: `[system, user, system]` with count 2 → only `messages[0]` marked (the trailing volatile context is never marked).
  - `neverExceedsThreeBreakpoints`: count 5 on five leading system messages → exactly 3 marked.
  - `alreadyArrayContentGetsMarkerOnLastTextPart`: array content with an `image_url` part last → marker on the last `text` part.
  - `OpenAiCompanionLlmOptionsTest#streamingKeepsIncludeUsageWithCacheOptions`: the streamed request body still has `stream_options.include_usage == true` and carries `prompt_cache_options`.
- [ ] **Step 3: Run, expect FAIL** — `./mvnw -q test -Dtest='PromptCacheMarkerTest,OpenAiCompanionLlmOptionsTest'`.
- [ ] **Step 4: Implement** `PromptCacheMarker.mark` (Jackson tree, no string surgery) and wire it through the hook from Step 1, reading `promptCache().enabled()` and the per-feature count via `LlmCallContextHolder` (unknown feature → 1). `enabled: false` = byte-identical request to today.
- [ ] **Step 5: Run, expect PASS**, plus `GeminiCompanionLlmPromptOrderTest` and `SpringAiCompanionLlmLanguageTest` unchanged-green (Gemini path untouched).
- [ ] **Step 6: Commit** — `feat(api): explicit prompt-cache breakpoint on the stable prefix (mezo-r36n9.453)`

### Task 3: Simple chat requests down the fast path

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FastPathClassifier.java`
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java` (where `AnswerMode.ofWire(...)` is computed, ~lines 316 and 394)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/config/CompanionProperties.java` + `application.yml` (`mezo.companion.conversation.fast-path.enabled`, default `true` in prod, `false` in the test profile)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/service/FastPathClassifierTest.java`, `ChatServiceFastPathTest.java` (or the nearest existing ChatService unit test)

**Interfaces:**
- Consumes: `GearClassifier.CheapCompletion` (reuse the functional interface: `String complete(String systemPrompt, String userMessage)`), `AnswerMode`.
- Produces: `FastPathClassifier` with `public AnswerMode effectiveMode(String userMessage, AnswerMode requested)`:
  - `requested != ADAPTIVE` → `requested` (explicit choice wins, Review Focus 5).
  - fast path disabled → `ADAPTIVE`.
  - otherwise one cheap-tier call under `new LlmCallContext("companion_chat", "fast_path_classify", ...)` with `PROMPT`; the answer `SIMPLE` → `FAST`; `DEEP`, anything else, an exception or a blank answer → `ADAPTIVE`.
- `PROMPT` (Hungarian, fixed copy): SIMPLE = record something (meal, drink, weight, sleep, workout, mood), create or change a plan item or workout, a short question about own logged data ("mennyi fehérjét ettem ma?"), greetings and thanks. DEEP = why/how questions, advice, analysis over days, feelings, anything ambiguous. Answer exactly one word.
- The stored `answer_mode` on the assistant message stays the REQUESTED mode (the app's mode chip must not change); the effective mode is set on the thread via `AnswerMode` for the turn only, and logged once at DEBUG.

- [ ] **Step 1: Write the failing tests** (`FastPathClassifierTest`, fake `CheapCompletion`)
  - `explicitModeWins`: requested THINKING, fake returns SIMPLE → THINKING; requested FAST, fake returns DEEP → FAST.
  - `simpleGoesFast`: requested ADAPTIVE, fake returns `"SIMPLE"` (also `" simple\n"`) → FAST.
  - `doubtStaysAdaptive`: fake returns `"DEEP"`, `"talán"`, `""`, or throws → ADAPTIVE each.
  - `disabledStaysAdaptive`: property off, fake returns SIMPLE → ADAPTIVE and the fake is never called.
  - `ChatServiceFastPathTest#storesRequestedModeNotEffective`: a SIMPLE turn with requested ADAPTIVE → the assistant row's `answerMode` is `adaptive`; during the turn `AnswerMode.current() == FAST`.
- [ ] **Step 2: Run, expect FAIL** — `./mvnw -q test -Dtest='FastPathClassifierTest,ChatServiceFastPathTest'`.
- [ ] **Step 3: Implement** `FastPathClassifier` (`@Component`, gated like `TurnGearRouter` on the companion switch) and call `effectiveMode` in `ChatService` at both `AnswerMode.ofWire` sites, before the turn sets `AnswerMode` on the thread.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Quality check with the real models (owner-free, before merge)** — a labelled set of 30 invented owner-style messages (20 simple: e.g. "ettem két tojást pirítóssal", "rögzítsd a mai futásomat 5 km", "holnapra tegyél be egy lábnapot"; 10 deep: e.g. "miért vagyok fáradt délután?") run once against `gpt-5.6-luna` through `FastPathClassifier` (a manual `@Tag("live")` test, skipped in CI). Pass: every DEEP → ADAPTIVE, ≥ 16/20 SIMPLE → FAST. Then 5 SIMPLE messages end to end through the FAST chat path on the dev profile with the real key: each produces the right action card. Results into the bd issue.
- [ ] **Step 6: Commit** — `feat(api): simple chat requests take the fast path (mezo-r36n9.453)`

### Task 4: Docs, gates, ship, live measurement

**Files:**
- Modify: `docs/features/companion.md` (model routing, prompt cache, fast path), `docs/boop-handbook/10-ai/melyik-ai-mire.md`, `docs/boop-handbook/10-ai/koltsegkeret-es-naplo.md`, `docs/boop-handbook/_kiadasok.json`, `docs/boop-handbook/_dontesek.json` (owner decision: ~20 USD/user target, degrade at 20 USD), `docs/CODEMAP.md` (regenerated)

- [ ] **Step 1: Docs** — feature doc sections for the three levers; handbook pages in Hungarian business language (what changed, why, what the user feels: simple requests answer faster, follow-up suggestions are not offered on them); decision row.
- [ ] **Step 2: Gates** — `cd backend && ./mvnw -q test -Dtest='LlmModelRouterTest,LlmModelRoutingIT,PromptCacheMarkerTest,OpenAiCompanionLlmOptionsTest,FastPathClassifierTest,ChatServiceFastPathTest,ArchitectureTest' -Dmezo.test.use-testcontainers=true` → all green; then the full suite in the background with testcontainers (the change touches every OpenAI call); `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] **Step 3: Merge and deploy** — `git pull --rebase`, local `--no-ff` merge onto `origin/main` from a detached HEAD, `git push origin HEAD:main`; wait for `deploy` green; `kubectl get deploy backend -n mezo` image tag = the release version.
- [ ] **Step 4: Live check, day 0** — after 3 real chat questions and one night: `llm_log_history` shows `proactive_feed`/`character`/`proactive_*` rows served by `gpt-5.6-luna`; chat rows carry nonzero `cached_tokens` on the FIRST question of a burst; `fast_path_classify` rows exist; no new ERROR rows.
- [ ] **Step 5: Live check, day 3** — per-question chat cost (all `companion_chat` cost / `conversation_plan` count, deep and fast separately) and background cost per day vs the baseline in this plan; record in `mezo-r36n9.453` and update the cost model artifact. Target: deep question ≤ 4.5 c, fast ≤ 1 c, background ≤ 0.20 USD/day.
- [ ] **Step 6: Close** — `_kiadasok.json` row (merge sha), Notion sync once, `node scripts/check-beads-backup.mjs --fix`, commit, push, `bd dolt push`; Hungarian report to the owner.

## Kész, ha…

- [ ] Background features run on the cheap model in production (llm_log `served_model`), hypotheses and deep chat stay on terra.
- [ ] Degrade threshold is 20.10 USD (yml + a router/budget test).
- [ ] Chat and hypothesis requests carry the cache breakpoint; first-question cache share > 50 % in llm_log within 3 days.
- [ ] Simple requests go FAST (≥ 16/20 on the labelled set, 0 deep questions misrouted); explicit app modes untouched; the app's mode chip unchanged.
- [ ] No behaviour change outside these three levers; streamed rows still have token counts and cost.
- [ ] Gates green: focused tests + `ArchitectureTest` with testcontainers, full suite, codemap, lint-docs 0/0.
- [ ] Docs: `docs/features/companion.md`, two handbook pages, decision row, release row.
- [ ] Shipped: merged to main, deploy green, pod on the release version, day-0 and day-3 live checks recorded with numbers.
- [ ] UX bar: no app change — Dynamic Type / VoiceOver / screens not applicable; latency of a simple request not worse than today (FAST is faster).

## Amire most adsz engedélyt

- Merge to main, push, and deploy the server to production (three times, once per lever, or once at the end if the levers finish together).
- Production configuration change: the cheaper-model switch at 20 USD instead of 21 USD. No production data is changed.
- A small cost for the quality check with the real AI (Task 3 Step 5): under 0.50 USD.
- No app (iPhone) change, no install needed.
