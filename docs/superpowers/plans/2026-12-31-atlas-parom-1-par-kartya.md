# Atlas Párom 1 — Pár-kártya (solo) — plan

Date: 2026-12-31 · Issue: `mezo-r36n9.607.1` (feature `mezo-r36n9.607`, AI trap `mezo-r36n9.607.1.1`) · Spec:
[`2026-12-30-atlas-parom-design.md`](../specs/2026-12-30-atlas-parom-design.md) §3a, §3b, §4, §5, §7, §9 · Decision: #TBD
· Branch: `feat/parom-kartya` (look: `spike/parom-kartya`, thrown away) · **Waits for one owner OK: the look and this
plan together. Nothing below is built before it.**

**Goal:** he turns on „Párom” in the account sheet, enters his partner's start days, and gets one hand-written idea a
day, the rough stage and the rough date of the next period, on a Ma card and on the Párom page.

**Shape:** the server only stores (his rows: the setting, the start days, the feedback). The stage, the range and the
day's idea are computed on the phone by pure functions in `BoopCore/Parom`. Every screen draws from one small summary
value (`ParomSummary`: state, stage, range, source `solo`), which is the same value step 3 will fill from the linked
partner's shared summary, so the screens do not change then.

## 1. What is in front, behind a door, left out (from spec §3a, §3b; the look shows it)

| | In front | Behind a door | Left out |
|---|---|---|---|
| Ma card | the day's idea (lead) · the stage in everyday words · the whole card opens the page | — | day number |
| Párom page | **hero** (drawn pink evening, the couple, the stage as the headline) · the day's idea with „Bejött” · „Nem jött be” · another idea (the one tinted card) · **cycle board**: the ring with today, next period as a range, three weeks as a small calendar with the expected days as one band, „Ma jött meg neki” · three picture tiles that open the doors | what worked · what Atlas knows about the partner (the existing person page) · earlier start days · how the estimate works („i”) · settings with „Mindent törlök” | symptoms, mood, notes, fertile days, „late” |

Not in this step (spec §8): the partner's message, linking, the partner's own page, AI-written tips.

## 2. Assumptions, in one place

The numbers of the estimate are **starting proposals, not measured**. They live in one value, `CycleAssumptions`
(`BoopCore/Parom/CycleEstimator.swift`), and nowhere else; a change there needs no other edit.

| Assumption | Start value |
|---|---|
| Cycles the length is taken from | the last 6 (median) |
| Length while fewer than 2 own cycles are known (fewer than 3 start days) | 28 days |
| Range of the next start | the person's own spread, at least ±2 days; ±3 days while the 28 is used |
| A gap that is not a cycle (a missed entry) | shorter than 15 or longer than 60 days: skipped |
| Stages on one cycle | menstruáció: days 1–5 · a ciklus közepe: 4 days centred 14 days before the expected start · between them „az azt követő napok” · after it „a menstruáció előtti napok” |
| Range passed with no new start | „Most nem tudom, hol tart”, no stage, no notification |
| Notification | 09:00 on the first day of a stage, queued at most 3 days ahead |
| Tips | at most one a day · the same one not within 14 days · „Nem jött be” halves that kind's weight in that stage, „Bejött” doubles it |
| The partner's name in any text | only as it stands, or with an ending that follows vowel harmony alone (-nak/-nek, -nál/-nél, -ról/-ről; a tested function, a final a/e lengthens); never with -t or -val/-vel, the sentence is written around it; a name the function cannot inflect falls back to „a párod” |

## 3. Tasks (each: failing test first where there is logic, then code, then commit)

1. **Estimator** — `BoopCore/Parom/{CycleAssumptions,CycleEstimator,ParomSummary}.swift`. Pure:
   `(startDays, regular, today) → ParomSummary` and the next stage changes. Tests: 0, 1, 2, 3 and 6+ start days,
   irregular spread, a skipped gap, a passed range, „no regular cycle”, a start entered today, midnight and DST edges.
2. **Tips** — `BoopCore/Parom/{ParomTips,TipPicker,NameForms}.swift`: the hand-written Hungarian set (about 60: every
   stage × every kind, plus a no-regular-cycle group and one „tanult” sentence per kind), and the picker as a pure
   function of (day, stage, feedback, shown today). Tests: one a day and stable through the day, no repeat in 14 days,
   weights move with feedback, „another idea” never returns the same, the set has no day number / mood claim / gendered
   word (a word-list test), name forms for vowel- and consonant-final names.
3. **Server** — new package `feature/partner` (controller · service · entity · repository · mapper), contract
   `api/feature/partner/partner.yml`: `GET /api/partner`, `PUT /api/partner` (person id or a new name, consent
   required), `POST` · `DELETE /api/partner/starts`, `POST` · `DELETE /api/partner/feedback`, `DELETE /api/partner`
   (everything). Three **new, empty** tables through Liquibase (`1.1.0/script/`): `partner_profile` (one per user:
   person, consent time, regular cycle, the two switches, mode `solo`), `partner_cycle_start` (date, `client_ref`),
   `partner_tip_feedback` (tip, stage, kind, verdict, day, `client_ref`); all owned rows, removed with the account.
   No change to any existing table or row; a new person is created only when he types a new name, through the
   existing people service. Tests: `PartnerControllerIT` (set-up, consent refusal, idempotent repeats, future date
   refused, another user sees nothing, delete leaves no row and keeps the person), `ArchitectureTest`.
4. **App data** — `BoopCore/Parom/{ParomClient,ParomWire,ParomStore}.swift`: a hand-written lenient client (as
   `Testadatok`), cached in `ServerCache` (`parom/state`), writes through the shared `Outbox` (new kinds: start day,
   start day removed, feedback) so marking works offline. Tests with `StubTransport`: cache first, queue and replay,
   a refused write is shown and rolled back.
5. **Screens** — `ios/Boop/Porcelan/Parom/`: `PParomPage` (+ idea card, cycle card with the ring, doors), the sheets
   (how it estimates · settings · „Mikor jött meg?”), the two door pages, `PParomSetup` (five steps), `PParomMaCard`;
   one row in `Keret/PAccountSheet.swift`; the card in `Ma/PMaPage.swift` after the weekly-learning card; „Amit Atlas
   tud” pushes the existing person page. Every state of the look: not enough data, unknown, no regular cycle,
   **The page after the owner's second look** (2027-01-02: „nagyon gyenge… kéne a hero rajz, mint a Ma oldalon…
   egyedi grafikák… szebb dashboard feeling”), as the spike shows it: (1) a hero like Ma's — the drawn landscape
   `PCLandscapeScene.rose` behind the header (a new drawing in `PCLandscapeDrawings.swift`, mirrored into
   `docs/superpowers/research/atlas-tajak/tajak.js`), the existing couple picture `pc-fig-udvozles-p`, the stage as
   the headline, one quiet line; the couple goes at accessibility sizes, and is smaller under 390 pt of width;
   (2) the idea card, the page's only tinted card; (3) the cycle board: ring + „A következő menstruáció várhatóan” +
   the range, and `three weeks from this Monday` as a small calendar (today ringed, the expected days one pink band
   with the drop at its start; hidden from VoiceOver, the range line says it); (4) the doors as picture tiles
   („Ami bejött” with the clay icons of the kinds that worked, „Kezdőnapok” with drops, „Amit Atlas tud …” with
   two facts), stacked at accessibility sizes; a tile's picture never sets its width.
   loading, error, offline. The page is **a registered route of the shell** (pushed, with swipe-back): a
   `navigationDestination(isPresented:)` hung on Ma's own stack in the spike, so the build does not use one there.
   A DEBUG preview root (`-previewParom`) replaces the spike; the three spike files and the DEBUG hooks in
   `PMaPage`, `PAccountSheet` and `RootView` are deleted.
   Changed by the look review (2026-12-31) and kept in the build: the setup asks „Rendszeres a ciklusa?” before the
   start day and skips the day when the answer is no; no day is preselected anywhere a start day is first entered;
   the ring shows four separate stages, a drop where the period starts and a dot with „ma”; no ring while the stage
   is unknown; „Mindent törlök” asks in an alert with „Mégse”; with no regular cycle the settings hide the
   stage notification. Kit follow-up found on the way: the step bar says „a 5-ből” (should be „az 5-ből”).
6. **Notification** — `ios/Boop/Parom/ParomNotifier.swift`: local, one per stage change, 08:00–21:00, counted in the
   same daily cap as the wall's rings (`Nap/WallNotifier.swift`), text „Van egy ötletem mára.”, the tap opens the
   Párom page; rescheduled at app open and after every start day; switching off or „Mindent törlök” removes the queue.
   Tests: the planner as a pure function (what is queued for which day, nothing when unknown or off).
7. **Colour and icons** (owner, 2026-12-31, after the first look: „fontos, hogy egy rózsazsínes csajosabb mutatója
   legyen és cuki kis ikonjai”) — Párom gets its **own pink hue**, a sixth one beside the five area hues: `PCHue.blush`
   and `PCSkin.parom` in `BoopDesign/Porcelan/PCTokens.swift`, the kit's rose turned to pink at the same lightness
   and strength, so it does not outshout the others. It colours the lead card, the ring, the state line and the
   marks; the main button keeps the app's own action colour. `kanon.md` §2 gets the line (it says five hues today).
   The **pink icon set** is nine recoloured copies of existing clay icons (heart, drop, mug, food, clipboard, speech
   bubble, star, clock, calendar; `pc-ico-parom-*`, keys in `PCIconSet.keys`, a line in `kepek.md`): no picture is
   generated, nothing is spent. Newly drawn icons only on his word (about 1 cent each from the picture budget).
8. **Own walk + review** — every changed screen on the smallest iPhone at the largest text, VoiceOver, swipe-back,
   empty state, reduced motion; then the fresh-context review on the most capable model, Critical and Important fixed.
9. **Docs** — `docs/features/partner.md` (new), `docs/features/boop-ios.md`, the feature index row, roadmap row and
   milestone entry, `atlas` skill §6, the decisions log, `docs/CODEMAP.md`, `lint-docs`.
10. **AI trap (last, after a fresh `git fetch` and rebase)** — `mezo-r36n9.607.1.1`, starts with failing tests. Shaped
    by the Atlas memória session's answer (2026-12-31, read from the code, checked here against it):
    (a) `feature/partner` registers no source with the companion: no day source, no note source, no graph edge, no
    tool; a test proves a set-up partner leaves the chat context byte-identical.
    (b) **The word list goes into `companion/service/Sensitivity.java`**: a new special subject `cycle` in
    `SPECIAL_SUBJECTS`. It is the floor under every stored label, and the people read path
    (`PeopleRecall`, `PeopleSnapshotBlock`) decides by the words alone, so a person fact like „Panninak megjött” is
    then told back only when the question names the subject; `OpenAreas.of()` picks the subject up with no edit, and
    Atlas's own messages (`OpenAreas.PROACTIVE`) never carry it.
    (c) In `StructuredFactGate.judge()` a guard that **drops** (new reason code) a claim with cycle words about
    someone else that the model mislabelled as `self`. `judge()` only keeps or drops, so nothing is moved there.
    (d) Read, and add a rule only if needed: `MemoryLabeller`, `LifeEventExtractionService`,
    `LifeEventCandidateService`, `TextSignalService`, `DailySummaryJob` (a summary may reword the sentence).
    Tests: `SensitivityTest` cases (Hungarian and English, self vs another person, the false friends „mezociklus”,
    „gyógyszerciklus”, „alvásciklus”, „megjött neki a csomag / a kedve”, „PMS” inside a longer word; whole-word stems
    end with `$`), one `judge()` case, and integration cases beside `SensitivityGateSurfacesIT` and
    `SensitivityGateProactiveIT`: a food question and a self-started message do not carry the partner's cycle fact, a
    question naming the subject does. Then `AtlasMemoryScenarioSensitivityGateEvalIT` unchanged, to show it is no
    worse. **No new scenario in `eval/memory/atlas-v1`** (it would mean re-recording every row).
11. **Ship** — gates, merge, deploy, install, live check (§6).

## 4. Shared one-writer files this plan needs, and who has them now (2026-12-31)

| File | Why | Now |
|---|---|---|
| `api/generate/merge.yml`, `api/openapi.yml`, the app's synced contract (`BoopAPI`) | the new contract file | only `mezo-r36n9.216` lists them, untouched since 2026-12-02: free in practice; regenerate right before the merge |
| Liquibase `1.1.0_master.yml` | one include line | nobody |
| `ResetDatabase.java` | three tables in the truncate list | `mezo-r36n9.216`, as above |
| `BoopCore/Ritmus/Outbox.swift`, `RitmusClient.swift` | three new kinds | nobody |
| `Porcelan/Ma/PMaPage.swift` | the card | `mezo-r36n9.603` („mire való” lines) is writing it: the card goes in as one separate block, added last, after a rebase |
| `Porcelan/Keret/PAccountSheet.swift` | one row | nobody |
| `BoopDesign/Porcelan/PCTokens.swift`, `PCIcons.swift`, `PCLandscape.swift`, `PCLandscapeDrawings.swift`, `kanon.md`, `kepek.md` | the pink hue, the pink icon keys, the pink landscape | nobody lists them; the Porcelán epic (`mezo-r36n9.421`) is their home: one small additive block each |
| `ios/Boop/RootView.swift`, the shell's route list | the DEBUG preview root, the notification tap, the Párom route | `mezo-r36n9.495` lists it, untouched since 2026-12-18 |
| `companion/service/Sensitivity.java`, `StructuredFactGate.java` and their tests | task 10 | free: the Atlas memória session answered that nothing of its work touches them (its open PR 701 changes `FactExtractionService`, `PersonFactExtractionService`, `PersonFactService`, `PersonFactRepository`, `MentionDetectionService`: refresh from main if task 10 has to touch one of those); „A heted” (`.599`, `.606`) owns other companion files |

**The two AI sessions were told on 2026-12-31** what task 10 changes and in which files.
- *Atlas memória* answered the same day: the gate class alone is not enough, the word list belongs in `Sensitivity`;
  no overlap with its work; no new row in the recorded memory test set; running last after a main refresh is fine.
  Task 10 follows this answer.
- *AI egy forrás* (`mezo-r36n9.585`): the message is queued, no answer yet. Task 10 stays the last task on a freshly
  rebased main; if its answer arrives, it is written here and followed.

`ios/Boop.xcodeproj` and `BoopKit/Package.swift` are not touched (new Swift files need no project edit).

## 5. Kész, ha…

- [ ] The estimate's tests pass for 0, 1, 2, 3 and 6+ start days, irregular cycles, a skipped gap and a passed range;
      the numbers of §2 stand in one value.
- [ ] One idea a day, stable through the day, never the same within two weeks; „Bejött” and „Nem jött be” move the
      next choices (test); „Visszavonom” takes the answer back.
- [ ] The setup does not start without „Tud róla, és rendben van vele” (the app and the server both refuse).
- [ ] Every screen of the approved look, with: not enough data, „Most nem tudom, hol tart”, no regular cycle, empty
      doors, loading, error, offline (marking offline is sent later).
- [ ] No day number, fertile day, „late” or mood claim in any text; no emoji, no „Mezo”/„Boop”; the lock screen says
      only „Van egy ötletem mára.”; at most one notification per stage change, inside the daily cap.
- [ ] „Mindent törlök” leaves no row in the three tables and no queued notification; the person and what Atlas knows
      about them stay.
- [ ] Another account can read nothing of it (isolation test).
- [ ] The AI trap: the failing test of task 10 is green; a set-up partner changes nothing in the chat context; nothing
      about the cycle appears in prompts or logs.
- [ ] Smallest iPhone at the largest text, VoiceOver on every control, swipe-back from every pushed page, reduced
      motion; cached content shows at once, fresh data loads behind it; nothing heavy at app launch.
- [ ] Parity: every control, row and route of Ma and of the account sheet works as before.
- [ ] Gates: focused ITs + `ArchitectureTest` with Testcontainers; `xcodebuild test` for BoopKit and Boop;
      `gen-codemap`; `lint-docs` 0 errors / 0 stale.
- [ ] Docs of task 9.
- [ ] Shipped: merged to main, `deploy` green and the version live, the production database shows the three new
      tables with 0 rows right after the deploy, the app installed on the phone; the final report states merged ·
      deployed · installed separately.

## 6. Amire most adsz engedélyt

1. **Beolvasztás** a fő ágba (app, szerver, leírások).
2. **Szerverkiadás.** Vele három **új, üres** tábla jön létre: a Párom beállítása, a kezdőnapok, a tippekre adott
   visszajelzések. **Meglévő éles adathoz nem nyúl:** egyetlen meglévő tábla vagy sor sem változik. Új személy csak
   akkor keletkezik, ha a beállításnál te írsz be új nevet.
3. **Telepítés a telefonodra.**
4. **A közös fájlok** módosítása a 4. pont szerint, köztük a Ma oldal, a fiók lap és az AI ténykapuja (utolsó
   feladatként, friss fő ágon).
5. **Új, hatodik szín az appban:** a Párom saját rózsaszínje (a többi terület színe nem változik). A rózsaszín
   ikonok a meglévők átszínezett másolatai, pénzbe nem kerülnek.

Nem része: a telefonodon és a szerveren lévő adataid módosítása. Az első valódi kezdőnapot te írod be az appban.
