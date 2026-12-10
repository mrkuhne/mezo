# Boop — deeper context in the chat (design)

- **Date:** 2026-12-09 · **Issue:** `mezo-r36n9.321` (epic `mezo-r36n9`, slice B8, build order #4)
- **Parent spec:** `2026-12-09-boop-ai-megjelenes-design.md` §5.1 last row („What it knows at every question … deepening
  is `mezo-r36n9.321`”).
- **Owner decisions (2026-12-09, this session):** money and mail look-ups are left out for now („Igen, hagyjuk ki”);
  approach A — always in the context („mehet az A”). **#222 (2026-12-10, „Negyedik ikon a válasz alatt”):** when an
  answer used council output, a fourth icon „Szakértők” appears under it; a tap shows the experts' short verdicts,
  not the debate; still no council page.
- **Size:** a server change plus one small app change. Simulator spike: branch `spike/boop-szakertok-ikon`
  (`fe0ee3661`), screenshots in the shared notes folder (`321-szakertok-valasz.png`, `321-szakertok-lap.png`).

## 1. Intent and why

The owner should feel that Boop's answers are better informed. Nothing new appears on screen. Today every chat
question carries the day, confirmed facts, people and recalled memories. It does not carry two things the server
already produces. The first is the relationship map (knowledge graph), which is built for every question and then
thrown away on the conversation path. The second is the experts' portrait of the owner ([Karakter] dossier), which is
reachable only through a tool. Separately, the nightly pattern search ignores the watch and the day capacity, so
patterns like „on low-step days you sleep worse” can never be found.

## 2. Goals, non-goals, anti-goals

**Goals**
- Every chat question gets the graph slice relevant to the question and the [Karakter] dossier, on both the
  synchronous and the streamed paths.
- The nightly pattern search can correlate the watch (steps, resting heart rate, active energy, exercise minutes,
  HRV) and the day capacity with what the owner logs. New finds flow into „A heted” like every other proposed pattern.

**Non-goals**
- Money (Pénz) and mail (Levél) tools. There is no data (1 money transaction, 0 mails in production on 2026-12-09)
  and both areas are hidden. They become a follow-up issue for when those areas return.
- A live council for each question. That would be up to 20 AI calls per question. The nightly dossier is reused
  instead.
- Fixing the graph's growth (`mezo-r36n9.322`). Diagnosis: the graph is not broken. It grows only from owner
  approvals, and the app has had no approval surface since 2026-11-12. „A heted” (`.320`) and „Mit tud rólam Boop”
  (`.319`) restore that.

**Anti-goals**
- Anything visible beyond the #222 icon: no new card, notification or page.
- Money or mail data in the ambient context.
- A noticeably slower or costlier answer. The budget is about +3 Ft per question.

## 3. Constraints

- Production data on 2026-12-09, last 60 days, owner: steps 60/60 days, resting HR 21, active energy 43, exercise
  minutes 11, HRV ~0, daylight 0. The pattern gate (min-n 8, 60-day lookback) silently skips pairs without data, so
  adding thin metrics is harmless and they start working once data arrives.
- Current chat cost is ~$0.05 per question (planner + answer, smart tier, ~12k prompt tokens). The 30-day total for
  all AI was $11 of the $30 cap. The graph block is capped at 800 tokens and the dossier by `maxTotalChars`.
- Parallel work: `.313` (chat photos, `feat/boop-chat-kep`) edits ChatService's send/prepare/toTurns paths, not
  `routeAndAssemble` / `conversationContext`. Agreed: whoever merges second rebases.
- ArchUnit: companion never imports capacity, so the capacity series goes through `CapacityContextPort`, which the
  capacity feature implements.

## 4. Approaches

| Approach | What | Trade-off |
|---|---|---|
| **A. Always in the context (picked)** | Graph slice + [Karakter] dossier appended to every conversation question | ~+3 Ft/question. Boop always answers with the background |
| B. Only through tools | Boop decides when to look | Cheaper, but that is today's state for the graph and Boop rarely reaches for it |

Money and mail tools were offered separately and left out (see Non-goals).

## 5. Design

### 5.1 Chat context (ChatService, conversation path)
- `routeAndAssemble`, conversation branch: pass `memory.graphBlock()` next to `memory.memoriesBlock()`. The graph
  block is already resolved by `chatMemoryContextAdapter.resolve`. When recall is off or fails it is `""`.
- `conversationContext`: append `characterBlock(userId)` after the facts block. The bean may be absent, which
  gives `""`. This also covers the other caller (`ChatService:479`).
- Order: … facts → [Karakter] → [Emlékek] → graph → people/forget blocks. Volatile content stays out of the stable
  voice prompt, so the cache is unaffected.

### 5.2 Pattern search
- New `MetricKey`s (domain BODY/TRAIN, NUMBER): `STEPS`, `RESTING_HR`, `ACTIVE_KCAL`, `EXERCISE_MIN`, `HRV_MS`
  (source „Óra (Apple Health)”), read from `daily_metric` via `DailyMetricRepository` (companion already reads it
  in `DayTools`). `DAY_CAPACITY` (source „Napi kapacitás”) is the day's capacity ratio through a new
  `CapacityContextPort.ratioSeries(owner, from, to)`, backed by `CapacityDayService.history` (stored or rule scores
  only, never starts the model).
- New pairs in `mezo.companion.patterns.pairs` (Hungarian title / mechanism / question / when-texts like the
  existing ones). Builder's call on exact wording and lag:
  steps → next sleep quality · steps ↔ mood · resting HR ↔ energy · combined load → next-day resting HR ·
  active energy ↔ daily kcal · HRV ↔ energy · day capacity ↔ energy · day capacity ↔ training RPE.

### 5.3 „Szakértők” icon (#222, the AI decides which views were used — owner 2026-12-10: „Igen, AI döntse el”)
- **Server:** after the answer, in the background, `CouncilAttribution.attributeLater(...)` (the
  `FollowUpSuggester` pattern: own small pool, time box, never delays the answer, skipped in fast mode) sends the cheap
  model the question, the answer and the dossier's claims numbered with their expert, and asks which ones the answer
  actually relied on (numbers only, or none). The used claims are written onto the answer row's recalled-memories
  disclosure as items of kind `council_claim` (label = the expert's Hungarian name, gist = the claim text), max 3,
  with a narrow update (the photo-note precedent) so it never races the turn's own write. The dossier lines come from
  a new `CharacterPromptSource.claims(userId)` (character implements it: the same ACTIVE, non-sensitive, ranked claims
  the [Karakter] block renders, with expert key and id). No contract change: the item kind is a free string.
- Cost: one cheap call per answer with ~1–2k tokens, about +0.5 Ft per question.
- **App:** the after-answer poll (`pollFollowUps`) also picks up `council` from the re-read answer, so the icon
  appears 1–3 s after the answer like the suggested questions. `ChatModels` splits `council_claim` out of the memories
  into `ChatMessage.council`; `ChatAnswerView` shows the fourth pill (new drawn icon `kaja-ikon-experts`, an amber card
  with three figures); with four pills the reactions move to their own line (they do not fit one row on the smaller
  iPhones); `ChatDetailSheet.council` lists the expert name (amber) and the verdict. VoiceOver: „Szakértők, N vélemény”.

### 5.4 Findings that shape it (production, 2026-12-10)
- Council: 34 of 36 conferences in 30 days changed nothing; 20 ACTIVE claims, mostly from September. The icon will
  be rare until the council produces more. The Szkeptikus fix (`.323`, v3.75.2) may help. Re-check after a week and
  open a bug if it stays silent.
- Prompt caching: ~1 question a day, so the cache (minutes) almost never hits: 0 % on the answer, 8 % on the plan.
  It is worth under $1 a month, so it is left alone.
- Recall: memory items ~17 % selected, facts ~34 %, graph edges 1 of 419. There is no „Nem ide illik” feedback yet.

## 6. Prior art (researcher, 2026-12-09; search summaries only)
- **Adopted — a small curated profile in every answer, the rest fetched on demand; derived scores, not raw streams:**
  ChatGPT memory layers (<https://www.gigazine.net/gsc_news/en/20251226-reverse-engineered-chatgpt-memory-system>),
  Oura Advisor (<https://support.ouraring.com/hc/en-us/articles/39512345699219/>). Capacity goes in as a ratio, the
  watch as daily aggregates.
- **Adopted — council in one call, not a fan-out:** Solo Performance Prompting (<https://arxiv.org/pdf/2307.05300>),
  „Rethinking Mixture-of-Agents” (<https://arxiv.org/html/2502.00674v1>). This is why the nightly dossier is reused.
- **Noted — the graph's accuracy gain over good retrieval is unproven** (<https://arxiv.org/abs/2601.07978>,
  <https://arxiv.org/abs/2501.13956>). The graph block is cheap here because it is already computed and capped, so
  it is included. Its value grows with the approvals that `.320` brings back.
- Money and email privacy practices were not researched, because those tools are out of scope.

## 7. Codebase terrain (investigator, 2026-12-09)
- Context: `feature/companion/service/ChatService.java` `routeAndAssemble` (:581), `conversationContext` (:631),
  `characterBlock` (:1000); `memory/service/ChatMemoryContextAdapter.java` `ChatMemoryPayload.graphBlock`.
- Dossier: `feature/character/service/CharacterPromptAssembler.java` via the `CharacterPromptSource` port.
- Patterns: `service/MetricKey.java`, `service/MetricSeriesService.java:104`, pairs in `application.yml`
  (`mezo.companion.patterns.pairs`), `PatternDetectionService` nightly at 02:40.
- Capacity: `capacity/service/CapacityDayService.history`, `CapacityContextAdapter`, port
  `companion/port/CapacityContextPort`.
- Tests to extend: `companion/graph/ChatServiceGraphBlockIT`, `companion/ChatServiceAmbientRecallIT`,
  `companion/MetricSeriesServiceIT`, `capacity/service/CapacityContextAdapterIT`.
- Traps: full `ArchitectureTest` (layer and slice rules), regenerate CODEMAP after every merge, Testcontainers for
  ITs, a new MetricKey may be pinned by exhaustive lists or label maps (check `MetricKey` consumers).

## 8. Left to the builder
The attribution prompt wording and time box, the expert display names (the catalogue's Hungarian names).
Pair wording and lags, metric labels, the exact position of the blocks, and whether a metric needs a minimum value
filter (for example 0 steps on a day the watch was off counts as missing).
