# „A heted” Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, repo default — CLAUDE.md §Claude-specific notes). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The weekly page „A heted” in the Boop iPhone app — Monday scene on Ma, Napló row, the page with decks, dock,
Heti tanulás step and reward screen — fed by existing server read models plus one small new read for the monthly
summary.

**Architecture:** One tiny backend read (`period_summary` by month). On the phone a hand-written lenient client over
`RawJSONClient` (the `DayReview` pattern), pure builders in BoopCore (week key, caps, ranking, numbers, streak,
reward), one `@Observable` store with cache-first `ServerCache` and per-week flags, and thin SwiftUI views moved from
the approved spike. Fact candidates go through `.319`'s `TudasClient` (no second client).

**Tech Stack:** Spring Boot + Liquibase-free read (backend), SwiftUI / BoopKit (BoopCore, BoopDesign Világos kit), XCTest.

**Spec:** `docs/superpowers/specs/2026-12-10-boop-a-heted-design.md` (§12 overrides §7) — parent
`2026-12-09-boop-ai-megjelenes-design.md` §5.4. Spike: branch `spike/boop-a-heted`, `ios/Boop/AHeted/AHetedSpike.swift`,
screens `docs/superpowers/plans/assets/2026-12-10-a-heted-spike/`.

## Global Constraints

- Hungarian copy, never emoji, never „Mezo”; Boop's voice. No score, XP or badges; the streak is the only count.
- Page rhythm #219–#221: full-width scenes, carousels with dots under bare heads, **a carousel is never inside a card**.
- Both looks (dark / light) via `VK` tokens; Dynamic Type up to accessibility sizes (decks and carousels fold to
  stacks via `VKSceneCarousel`'s rule), VoiceOver labels on every control, Reduce Motion = no sparks/confetti/breathing.
- Caps: patterns ≤ 3, candidates (facts + life events) ≤ 5; best first; the rest waits.
- Week = Monday–Sunday in the phone's calendar; keys are the reviewed week's Monday `yyyy-MM-dd`.
- Decisions held 4 s with „Visszavonom”, then sent; no offline queue — buttons disabled offline with „Döntéshez net kell”.
- Pattern verdicts: Igaz → `confirm`, Figyeljük → `monitor`, Nem rólam szól → `reject` (`POST /api/companion/pattern/{id}/decision`).
- Candidates: Igen → accept, Nem → reject, Pontosítom → refine (facts: `TudasClient.refineCandidate(id:text:)`;
  life events: accept with `refinedTitle`).
- No personal health values in fixtures, tests, docs; preview data invented (the spike's texts may be reused).

## Review Focus

1. **The week rolls over while the page is open or cached** (Sunday night → Monday): the card/page must switch to the
   new reviewed week, never show last week's decks as this week's. → Task 3 test `reviewedWeekRollsAtMondayMidnight`.
2. **A decision fails or the item was already decided elsewhere** (400 / 404 from the server): the card must not stay
   stamped as if saved; an already-decided item leaves the deck quietly. → Task 4 tests.
3. **Sections arrive at different times** (memoir Sunday 19:00, review Monday ~06:50 server time): a Monday-morning
   card with memoir only must not claim „0 kérdés” forever — it re-asks on return to the app. → Task 4 test
   `reloadAfterPauseFillsLateSections`.
4. **No Heti tanulás this week** (learning off / no row): the dock must not be locked and N must not count it. → Task 3.
5. **Sign-out / another account**: done flags, streak and caches must not leak across accounts. → Task 4 test.

---

### Task 1: Backend — monthly summary read

**Files:**
- Modify: `api/feature/companion/companion.yml` (new path + schema), the synced copy per `docs/features/_platform-api-backend.md` §7
- Modify: `backend/.../feature/companion/controller/CompanionController.java`, the companion memory service that reads `PeriodSummaryRepository`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/CompanionPeriodSummaryApiIT.java`

**Interfaces:**
- Produces: `GET /api/companion/memory/period-summary?granularity=month|week&start=yyyy-MM-dd`, operationId
  `getPeriodSummary` → 200 `PeriodSummaryResponse {granularity: string, periodStart: date, text: string}`;
  404 `PERIOD_SUMMARY_NOT_FOUND`; 400 on another granularity. Reads `findByCreatedByAndGranularityAndPeriodStart`.

- [ ] IT first: own month row → 200 with its text; none → 404; another user's row → 404; `granularity=year` → 400; soft-deleted row → 404.
- [ ] Run focused IT → FAIL; implement contract + controller + service method; run → PASS.
- [ ] `./mvnw -q test -Dtest='CompanionPeriodSummaryApiIT,ArchitectureTest' -Dmezo.test.use-testcontainers=true` → green; commit `feat(companion): monthly period-summary read (mezo-r36n9.320)`.
- [ ] Hot spot: `.319` also edits `companion.yml` — rebase on main right before this commit; if its branch is unmerged, message it which lines you added.

### Task 2: BoopCore — wires and client

**Files:** Create `ios/BoopKit/Sources/BoopCore/AHeted/{AHetedWire,AHetedClient}.swift`; Test `ios/BoopKit/Tests/BoopCoreTests/AHetedClientTests.swift`

**Interfaces:**
- Consumes: `RawJSONClient` (`raw.get/post(path, body, operationID:)`), `TudasClient` + `FactCandidate` (`.319`, `BoopCore/Tudas/`).
- Produces (all `Sendable`, lenient `decodeIfPresent`):
  - `AHetedMemoir {weekStart: String, title: String, paragraphs: [String]}`
  - `AHetedReview {weekStart: String, wentWell: String?, watchOut: String?}`
  - `AHetedPattern {id, title, mechanism: String?, status: String, belief: Double?, confidence: Double?, hits: Int, misses: Int, evidence: [String], lastDetectedAt: Date?, categoryLabel: String?}`
  - `AHetedLifeEvent {id, title, summary: String?, occurredOn: String?, createdAt: Date?}`
  - `AHetedMeWeekDay {date: String, score: Int?, trainingDone: Bool, logged: Bool}`
  - `struct AHetedClient { init(raw:); func memoirs() async throws -> [AHetedMemoir]; func review(monday:) async throws -> AHetedReview? /* 404 → nil */; func patterns() async throws -> [AHetedPattern]; func decide(pattern:, _ d: AHetedPatternDecision) async throws; func monthSummary(start:) async throws -> String? /* 404 → nil */; func lifeEvents() async throws -> [AHetedLifeEvent] /* kind == LIFE_EVENT */; func decide(lifeEvent:, accept: Bool, refinedTitle: String?) async throws; func meWeek(monday:) async throws -> [AHetedMeWeekDay] }`
  - `enum AHetedPatternDecision: String { case confirm, monitor, reject }`
- [ ] StubTransport tests per call: paths + operationIDs, 404 → nil for review / month summary, memoir body split on `\n\n`, non-LIFE_EVENT graph rows dropped, unknown fields ignored. → FAIL, implement, PASS, commit.

### Task 3: BoopCore — pure week logic

**Files:** Create `ios/BoopKit/Sources/BoopCore/AHeted/AHetedLogic.swift`; Test `.../AHetedLogicTests.swift`

**Interfaces (pure, calendar injected):**
- `aHetedReviewedWeek(today: Date, calendar: Calendar) -> String` (Monday of the last completed Mon–Sun week)
- `aHetedMonthStart(forReviewed monday: String) -> String?` (yyyy-MM-01 of the month before, only when monday+7 is the month's first Monday)
- `struct AHetedAsk: Identifiable, Equatable { enum Kind { pattern, fact, lifeEvent }; id: String; kind; eyebrow; title; detail: String?; icon: String; hits: Int; misses: Int }`
- `aHetedPatternAsks(_: [AHetedPattern], now: Date) -> [AHetedAsk]` — status proposed|monitoring, skip lastDetectedAt > 30 days, sort belief ?? confidence desc then newest, prefix 3
- `aHetedCandidateAsks(facts: [FactCandidate], events: [AHetedLifeEvent], reviewed: String) -> [AHetedAsk]` — weekly_review of `reviewed` first, then life events and merge and chat newest first, prefix 5
- `aHetedNumbers(days: [AHetedMeWeekDay], nightsMinutes: [String: Int]) -> [AHetedNumber]` (workouts + days, average sleep, best / hardest day by score — needs ≥ 3 scored days, check-in days); a tile without data is dropped
- `aHetedSteps(asks: Int, hasHeti: Bool) -> Int`, `aHetedStreak(done: Set<String>, latest: String) -> Int`, `aHetedReward(asks: [AHetedAsk], verdicts: [String: AHetedVerdict]) -> AHetedRewardSummary`
- `enum AHetedVerdict { yes, watch, no, refined(String) }`
- [ ] Tests: `reviewedWeekRollsAtMondayMidnight` (Sun 23:59 → previous Monday; Mon 00:00 → the week just ended), month rule (first Monday 2026-12-07 → „2026-11-01”, 2026-12-14 → nil), caps and order, 30-day skip, `noHetiMeansNoStep`, streak across a gap, numbers drop empty tiles, reward counts. FAIL → implement → PASS → commit.

### Task 4: BoopCore — the store

**Files:** Create `.../AHeted/AHetedStore.swift`; Test `.../AHetedStoreTests.swift`

**Interfaces:**
- `@MainActor @Observable final class AHetedStore { init(client: AHetedClient, tudas: TudasClient, cache: ServerCache, flags: AHetedFlags, clock: () -> Date, calendar: Calendar) }`
  - state: `week: AHetedWeek?` (memoir, review, month text, numbers, asks, kept patterns), `loading`, `offline`, `verdicts: [String: AHetedVerdict]`, `pending: Set<String>`
  - `func load(monday: String? = nil, force: Bool = false) async` (nil = reviewed week; cache-first `aheted/<monday>`, re-ask pause 10 min like `DayReviewStore`; past weeks cached without re-ask; decision sections only for the reviewed week)
  - `func answer(_ ask: AHetedAsk, _ v: AHetedVerdict)` (holds 4 s, then sends), `func undo(_ id: String)`
  - `var cardOpen: Bool` (today within the reviewed week's following Mon–Sun, not done, week has content), `var steps: Int`, `var answered: Int`, `var hetiReviewed: Bool`, `func markHetiReviewed()`, `func closeWeek()` (sets done, returns `AHetedRewardSummary`), `var streak: Int`
- `protocol AHetedFlags` with a per-account implementation in the per-user storage (keys `done/<monday>`, `heti/<monday>`); cleared on sign-out with the account's storage.
- [ ] Tests: hold-then-send (clock advanced 4 s → one POST), undo inside 4 s → no POST, server 400/404 → item removed from deck not stamped, network failure → verdict cleared + `offline`, `reloadAfterPauseFillsLateSections`, done + streak persist per account and not across, `cardOpen` false after `closeWeek()`. FAIL → implement → PASS → commit.

### Task 5: The page and its parts

**Files:** Create in `ios/Boop/AHeted/`: `AHetedPage.swift` (head, scroll, sections), `AHetedScenes.swift` (Számokban, hónap, történet, tanulságok, megtartott, Heti tanulás scene), `AHetedDeck.swift` (deck + card + stamp + sparks), `AHetedDock.swift` (glow tick bar + button + „+1”), `AHetedReward.swift` (dials, confetti, list), `AHetedSheets.swift` (Mire alapozom, Pontosítom).

**Interfaces:**
- Consumes: `AHetedStore` (environment), `TestadatokStore` (Heti tanulás data, `dismissCard()`), kit `VKDialRing`, `VKSceneCarousel`, `VKEyebrow`, `VKSceneBand`, `VKHeroPanel`, `vkTicksOn`.
- Produces: `AHetedPage(onClose: () -> Void, onHeti: () -> Void)`, `AHetedMaScene(onOpen:)`, `AHetedNaploRow(onOpen:)`.
- [ ] Port the spike's look 1:1 onto the store (round 6 screens are the reference); a section with nothing is not drawn; offline line + disabled buttons; ‹ › pages weeks back (memoir archive weeks only), › disabled on the reviewed week.
- [ ] Heti tanulás scene shows only when `TestadatokStore` has that week; its button calls `onHeti`; returning marks it reviewed and calls `dismissCard()`.
- [ ] Build the app target; commit.

### Task 6: Wiring, preview data, spike removal

**Files:** Modify `ios/Boop/Ma/MaPage.swift` (`.tanulas` slot: `AHetedMaScene` while `cardOpen`, else today's `MaTanulasScene`), `ios/Boop/Ma/MaSections.swift` (the slot also when `cardOpen`), `ios/Boop/Naplo/NaploPage.swift` (row at the top), `ios/Boop/Shell/VilagosShell.swift` (layer `aHeted`, its Heti tanulás opens `TDLayerStart.het` above it), `ios/Boop/RootView.swift` (live + preview + sign-out, one block), `ios/Boop/Connect/PreviewTransport.swift` (one line → `AHetedPreview.reply`), Create `ios/Boop/AHeted/AHetedPreview.swift`; Delete the spike file and its hooks.
- [ ] DEBUG flags `-previewAHeted card|page|reward|empty|offline`; README launch-flag rows.
- [ ] Simulator walk on the own device: card → page → answer all → Heti tanulás → close → reward → Napló row, both looks, largest Dynamic Type, smallest iPhone (SE), Reduce Motion; screenshots to `docs/superpowers/plans/assets/2026-12-10-a-heted-build/`.
- [ ] `xcodebuild test` BoopKit + Boop green; commit.

### Task 7: Docs and owner sources

- [ ] `docs/features/boop-ios.md` (dated entry + §Ma/§Napló), `docs/features/companion.md` (new read), feature-index row, milestone entry.
- [ ] Handbook page `docs/boop-handbook/10-ai/a-heted.md` (what, how, why, settings, data tables, what is left out) and the Heti tanulás page's „hol látod” line; `_funkciok.json` rows (weekly review, memoir, patterns, candidates, life events, period summary → app „kész”); `_kiadasok.json` row after the merge.
- [ ] `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs` → 0 errors / 0 stale; commit.

### Task 8: Ship

- [ ] Final fresh-context review (most capable model) of the branch; fix Critical/Important test-first; minors → bd under the epic.
- [ ] Rebase on origin/main (`.319`'s `TudasClient` must be on main — if not, wait for it; everything else is done meanwhile), gates again, `--no-ff` merge via detached HEAD, push, regenerate CODEMAP, ff the primary checkout.
- [ ] Deploy green for the merge commit; prod check: `GET …/period-summary?granularity=month&start=2026-11-01` answers for the owner (read-only SQL to confirm the row exists).
- [ ] Phone install (`ios/scripts/install-on-phone.sh`, announced to sibling sessions first), live walk.
- [ ] Notion once via `boop-notion-sync`; `check-beads-backup --fix`; bd close; Hungarian report.

## Kész, ha…

- [ ] Monday: the „A heted” scene sits in the Heti tanulás slot on Ma (Boop → A heted → Rutin → A mai napod) until „Kész a hetem”, then the normal Heti tanulás scene / nothing returns; no card on a week with nothing to show.
- [ ] The Napló row is there every day and opens the reviewed week; ‹ › pages earlier weeks.
- [ ] Every section of §12 draws from live data or is absent; „A hónapod” only on the month's first-Monday week.
- [ ] Decks: ≤ 3 patterns, ≤ 5 candidates incl. life events; each verdict stamps, sparks, steps on, is undoable for 4 s and reaches the server (checked in prod: the decided rows change status).
- [ ] Dock: tick bar fills per answer with growing glow, locked „Heti tanulás” until reviewed (only when that week has one), „Kész a hetem” → reward screen with the three dials and the list; streak counts.
- [ ] States: loading (cache first), empty, failed, offline (buttons off + line) — each seen in the simulator.
- [ ] UX bar: largest Dynamic Type (decks/carousels stack), VoiceOver labels on every control, Reduce Motion, iPhone SE width, both looks; smooth scroll on the page; nothing new at app launch beyond the Ma card's cached read.
- [ ] Parity: the Heti tanulás page and its marking unchanged; Ma's other sections unchanged.
- [ ] Gates: focused IT + ArchitectureTest (Testcontainers), BoopKit + Boop `xcodebuild test`, codemap, lint-docs.
- [ ] Docs + handbook + `_funkciok.json` + `_kiadasok.json` + Notion synced.
- [ ] Shipped: merged, deploy green with the version live, installed on the phone and walked.

## Amire most adsz engedélyt

- Merge to main, backend deploy (one new read-only server path), phone install.
- No production data change (reads only).
- Shared files edited by small additive changes: the Ma page and its section order logic, the Napló page top, the shell layer, `RootView`, the preview answers, the companion contract (`.319` edits it too — sequential, rebased).
- Waiting on `.319`'s fact client landing on main before the merge (no extra ask).
