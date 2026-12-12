# Regeneráció v2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (inline; the project's default). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The daily recovery score is computed from the data that really arrives, exists on most days, and explains itself point by point.

**Architecture:** A new pure class computes score, contributors, state and warning from one new `BoopDay` input record. The brief service lays the fresh result over today's stored brief, as it already does for Terhelés. The phone reads one new nullable block and draws the approved Simulator spike.

**Tech Stack:** Java / Spring Boot backend, OpenAPI contract, SwiftUI app (`BoopKit`, `Boop`).

**Spec:** `docs/superpowers/specs/2026-12-12-boop-regeneracio-design.md` (approved 2026-12-12). **Spike:** branch `spike/boop-regeneracio`, `ios/Boop/Ma/RegenSpike.swift`; pictures `docs/superpowers/specs/2026-12-12-regeneracio-spike-*.png`.

**Start condition:** Terhelés (`feat/boop-terheles-szemelyes`) is on main; rebase first, then branch `feat/boop-regeneracio`.

## Global Constraints

- Wire key stays `forma`; every existing field stays; the new block is nullable. An app without the block and a server without it both keep working.
- Thresholds: ≥70 good, 50–69 okay, <50 tired. Reference point 70.
- Never a stand-in value for a missing signal. `70 + Σ points = score`, always.
- No migration, no production data write, no new model call per point of change. Past days are not recalculated on deploy.
- No medical claim. No emoji and no "Mezo" in visible text. No health values in code, docs, tracker, Notion or logs.
- `BoopTerheles` score, band table and `terheles` wire block are unchanged.
- Dynamic Type at the largest sizes, VoiceOver sentence per row, reduced motion; cached page opens instantly.

## Review Focus

1. A check-in closed with every item skipped (`quickExit`): counts as "no answer", not as 0 points. → Task 1
2. A night saved with 0 minutes or a sleep target of 0: the night is unknown, no crash and no 0-point night. → Task 1
3. A pulse that never varies (SD 0): the floor of 2 keeps one beat from swinging the score. → Task 1
4. The check-in filled in after the brief was made: the number moves at the next open, the words do not contradict it. → Task 2
5. The phone has the new app but yesterday's cached brief without the block: the page draws as before, no empty card. → Task 4

---

### Task 1: The calculation

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/boop/service/BoopRegeneracio.java`
- Modify (same package): `BoopDay.java`, `BoopDayAssembler.java`, `BoopScores.java`, `BoopTerheles.java` (one read method)
- Test: `BoopRegeneracioTest.java` (new), `BoopScoresTest.java`, `BoopDayAssemblerIT.java`, `BoopTerhelesTest.java`

**Interfaces — produces:**
```java
// BoopDay: one new field `RegenInputs regen` (never null; RegenInputs.EMPTY for the older constructors)
record RegenInputs(List<Integer> previousNights /* minutes, date-6..date-1, known only */,
                   List<Integer> restingHistory /* date-60..date-1, known only */,
                   Morning morning /* null = not answered */, Kimelo kimelo /* null = none */) {}
record Morning(Integer rested, Integer energy, Integer soreness, Integer stress, Boolean pain, Integer painIntensity) {}
enum Kimelo { BETEG, EGYEB }   // ILLNESS + STOMACH -> BETEG, every other reason -> EGYEB

// BoopRegeneracio
enum State { OK, ESTIMATE, NODATA }   enum Status { USED, MISSING, LEARNING }
record Contributor(String key, String label, Integer points, String detail, Status status) {}
record Result(Integer score, State state, int usedSignals, List<Contributor> contributors, String warning, Integer pulzus) {}
Result compute(BoopDay d, Integer yesterdayLoadPercent)

// BoopTerheles
public Integer yesterdayPercent(BoopDay d)   // yesterdayUnits on the same curve and the same personal 100 %; null when unknown
// BoopScores.Scores gains `BoopRegeneracio.Result regeneracio`; `forma` = result.score(), `pulzus` = result.pulzus()
```

- [ ] **Step 1: failing tests** for `BoopRegeneracio` (target 480 min; `p` = yesterday's load %):

| Test | Input | Expect |
|---|---|---|
| `allSignals` | 430 min, previous avg 410, z +0.5, p 40, check-in +3 | 83; points 6, 3, 1, 3; OK; used 4 |
| `noPulse` | 400, 410, p 40, check-in −4 | 72; points 4, null, 2, −4; pulzus MISSING |
| `estimate` | no last night, previous avg 410 (≥2 nights), p 40 | 77; ESTIMATE; used 2 |
| `oneOldNightIsNotEnough` | no last night, 1 previous night, no pulse | null, NODATA, used 0, every reason listed |
| `loadAndCheckinAloneGiveNoScore` | p 40, check-in +8 | null, NODATA |
| `shortNightCeiling` | 240 / 270 / 300 min, previous 480, p 10 | ≤49 / ≤62 / ≤74; the loss is in `alvas` |
| `pulseNeedsSevenReadings` | 6 earlier readings | pulzus LEARNING, detail names 6/7 |
| `constantPulse` | 20 equal readings, today +1 | sub-score 61 |
| `checkinScale` | all best / all worst / only rested=1 / all skipped | +10 / −10 / −10 / MISSING, 0 points |
| `kimelo` | base 80 with BETEG / EGYEB; base 40 with BETEG | 45 / 65 / 40 with 0 points |
| `warning` | z ≤ −1.5 with check-in ≤ −5; with night <70 %; alone | text / text / null |
| `zeroNightAndZeroTarget` | 0 min; target 0 | treated as unknown |
| `pointsAlwaysAddUp` | 10 000 seeded random inputs | `70 + Σ points == score`, 0 ≤ score ≤ 100 |

- [ ] **Step 2:** run `./mvnw test -Dtest=BoopRegeneracioTest` → fails to compile.
- [ ] **Step 3:** implement per spec §6 in this order: base, ceiling, check-in, kímélő cap, 0–100 clamp, remainder to the largest contributor.
- [ ] **Step 4: assembler test first, then code:** `RegenInputs` from the existing 60-day night read, the metric read widened to 60 days, the first slot of `CheckInPlanProperties` when `done`, and `RecoveryPeriodService.fuelDays` (a released day still counts). `baselineRestingHr` becomes the mean of `restingHistory`, null under 7 readings.
- [ ] **Step 5:** `BoopTerheles.yesterdayPercent` with a test on the common and the personal scale; `BoopScores` delegates; the 14-night gate, `MIN_NIGHTS_FOR_FORMA`, `nightsNeeded` and `mezo.boop.nights-needed` are deleted.
- [ ] **Step 6:** the boop unit tests and `BoopDayAssemblerIT` pass; commit `feat(boop): Regeneráció from the signals that arrive (mezo-r36n9.288.21)`.

### Task 2: Freshness, past days, words

**Files:** `BoopBriefService.java`, `RuleVerdicts.java`, `BoopVerdictWriter.java`, `BoopPrompts.java` + `BoopBriefHashTest`, `BoopBriefServiceIT`, `BoopRuleVerdictsTest`, `BoopPromptsTest`, `BoopVerdictWriterIT`

- [ ] **Step 1: failing ITs:** `latePulseMovesTheNumberWithoutAModelCall` · `lateCheckinMovesTheNumber` · `crossingAWordRefreshesTheWords` (good→okay changes the hash) · `pastDayKeepsItsStoredScoreAndBand` · `storedBriefWithoutTheBlockGetsItToday`.
- [ ] **Step 2:** today's read lays `state`, the `forma` and `pulzus` metric scores, the `regeneracio` block and `terheles` over the stored brief (also in the raced branch). A past day keeps all stored values and its Terhelés band comes from the stored forma.
- [ ] **Step 3:** today's hash suffix: `|regen:<good|okay|tired|none>,<ok|estimate|nodata>,<warning y/n>`. The past-day hash stays byte-identical (`BoopBriefHashTest`).
- [ ] **Step 4:** no score → headline „Ma még nincs elég adatom", the sentence names what is missing; `LEARNING_HEADLINE` goes away. The prompt lists the contributors and forbids quoting the score number; the rule sentences do not quote it either.
- [ ] **Step 5:** tests pass; commit.

### Task 3: Contract

**Files:** `api/feature/boop/boop.yml`, the bundled `api/openapi.yml`, `ios/BoopKit/Sources/BoopAPI/openapi.yaml`, `BoopBriefMapper.java`, mapper tests

**Produces:** `BoopBrief.regeneracio` (nullable) = `{state: ok|estimate|nodata, usedSignals: int, possibleSignals: int (4), warning: string?, contributors: [{key: alvas|pulzus|terheles|checkin|kimelo, label, points: int?, detail, status: used|missing|learning}]}`

- [ ] Mapper test: all four signals always listed, `kimelo` only while active; `forma` caption = „Becslés, N adatból" on an estimate, otherwise null. Implement, regenerate, commit.

### Task 4: The app

**Files:** `BoopCore/Morning/Brief.swift`, `BoopCore/Scores/DailyScores.swift`, `Boop/Ma/ScoreDetailContent.swift`, `ScoreDetailPage.swift`, new `Boop/Ma/RegeneracioCards.swift`, `Boop/Ritmus/Checkin/CheckinSummaryModel.swift`, `Boop/Connect/PreviewTransport.swift` (`-previewRegen full|nopulse|estimate|warning|nodata|absent`), `ios/README.md`; tests `DailyScoresTests`, new `BriefRegeneracioTests`, new `RegeneracioCardsTests`, the check-in summary tests

- [ ] **Step 1: failing tests:** block decodes and may be absent · an unknown future contributor key or status does not break the brief · no score with 20 known nights reads „Nincs mai adat", never „14/14" · estimate caption · row VoiceOver sentences („Alvás: 4 pont fel. …", „… nem számít bele") · the check-in summary row is titled „Regeneráció" and says how the morning check-in moved it.
- [ ] **Step 2:** rings use the block's state; without the block today's behaviour stays, except the 14/14 dots. `regeneracioNightsNeeded` is deleted.
- [ ] **Step 3:** build the page as in the approved spike (durations with non-breaking spaces, the two top cards equally tall, no „4 adatból 4" under the ring): week sleep + pulse cards, warning card, „Miből jött össze" card, ⓘ text. The HRV card and trend return only when HRV readings exist.
- [ ] **Step 4:** BoopKit and Boop `xcodebuild test` pass; commit.

### Task 5: Docs, checks, shipping

- [ ] `docs/features/boop-ios.md` §Formulas + milestone; `docs/boop-handbook/02-ma` Regeneráció page; `_funkciok`, `_dontesek`, `_jegyek`, `_kiadasok`; `docs/superpowers/research/boop-standalone/14-decisions.md`; codemap; docs lint.
- [ ] Gates below → fresh-context final review on the most capable model → fix → rebase, `--no-ff` merge, push, deploy, production check, phone install, one Notion sync, beads backup, delete the spike branch and my simulator.

## Amire most adsz engedélyt

Beolvasztás a fő változatba, feltöltés, a szerver élesítése, telepítés a telefonodra, egy Notion-frissítés. **Nincs éles adatmódosítás, nincs új költség, régi nap nem számolódik át.** Neked: a telepítéskor a telefon legyen feloldva és elérhető.

**Visszaállás:** a szerver előző változata egy lépésben visszatehető; adatot nem kell visszaállítani.

## Kész, ha…

- [ ] The seven promises of spec §1 each have a passing test, and the points add up for 10 000 random days.
- [ ] A late pulse and a late check-in show at the next open without a model call; a past day keeps its score.
- [ ] Every spike state checked on the Simulator: full, no pulse, estimate, warning, no data, older server, offline; smallest iPhone width, largest text size, VoiceOver labels, reduced motion, dark and light.
- [ ] Parity: every other card and control of the Regeneráció page, the Ma rings, the Alvás and Terhelés pages are unchanged.
- [ ] Backend focused ITs + `ArchitectureTest` with testcontainers; BoopKit + Boop tests; codemap; docs lint 0 errors / 0 stale.
- [ ] Main green, deploy green, live version checked, today's live brief has the block and its points add up (values not recorded), the app on the phone and walked through.
- [ ] Docs, handbook, decision, release and ticket rows; Notion check exits 0.
