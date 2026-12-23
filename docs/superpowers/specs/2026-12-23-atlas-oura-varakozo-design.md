# Atlas: the Oura ring's data put to use + one honest waiting state — design

Date: 2026-12-23 · Issue: `mezo-r36n9.526` (epic `mezo-r36n9`) · Size: large (two owner OKs: this document; then the
look together with the plan) · **Approved by the owner 2026-12-24 („Mehet így”, decision #318)** · Research: [`../research/oura/2026-12-23-oura-adatok-es-varakozo-allapotok.md`](../research/oura/2026-12-23-oura-adatok-es-varakozo-allapotok.md)

## 1. Intent

Owner (verbatim, 2026-12-23): „Vettem egy oura ringet, nézzük meg mivel tudjuk bővíteni az appot így már adatok
szempontból. Illetve tetszik hogy megjeleníti az oura app hogy mennyi idő múlva lesz adata miről - olyan mint egy kis
achievement".

Two things follow from it:

1. **The ring's data should work for him where the app already has a place for it**, and a second device must not
   make any number wrong.
2. **Where Atlas waits for enough data, it should say so**: what it collects and how far it is, in the slot where the
   result will appear, so that waiting reads as something to look forward to and never as an empty or broken page.

### What the owner decided (verbatim)

| Question | His words |
|---|---|
| Direction (A ring correctness + shared waiting tile · B tile only · C Oura cloud) | „A irány mehet" |
| What he wears next to the ring | „Gyűrű + óra edzéshez" → the ring wins for sleep, the watch wins for workouts |
| Where the waiting state shows | „na ezt gondoljuk át. én lehet azt választanám, hogy mindenhol legyen ott helyben, ouranal most tetszik ,hogy látom hogy várom ezeket az adatokat." then, to the variant with two guardrails: „Mehet így" |

The two guardrails he accepted: (1) where a result needs a real pattern and not only days, the tile promises no
result, and when the data is complete with nothing to say it leaves one quiet line; (2) a tile appears only where the
result has a fixed slot. No separate collecting page.

## 2. Goals, non-goals, anti-goals

**Goals**
- G1 The ring's night heart rate feeds the Regeneráció score and the day capacity when no resting heart rate arrives.
- G2 One real workout counts once in burned energy and in the day's movement, whichever devices recorded it.
- G3 Mindful minutes are not double counted; a late ring sync still reaches the daily rows.
- G4 One shared waiting tile in Atlas · Porcelán, used everywhere a real data threshold exists, with the true count.
- G5 The three cards that are hidden today while they wait get the tile in their own slot.
- G6 No visible promise without a rule behind it (the start page's "14th night").

**Non-goals**
- Connecting to Oura's cloud (direction C). Oura's API agreement (effective 2026-06-08) forbids feeding API data to
  any AI model and keeping it longer than strictly necessary; research note §1.3.
- A page of tiles; Oura's own scores next to Atlas's Regeneráció and Terhelés.
- A rule that turns a raised respiratory rate into a kímélő-mód proposal: its own issue after this ships.
- Night pulse as an experiment metric; separating daily vitals by source; the old (pre-Porcelán) look, which keeps
  today's waiting texts (my call: the old screens are removed at the rebuild's closing step, and the tile is a new
  Porcelán element).
- Any production data change. Duplicate workout rows stay stored; they are resolved when read.

**Anti-goals** (would make this a failure even if it works)
- A badge, streak, confetti, push notification or any count that resets or scolds when a day is missed (gamification
  was retired by the owner, 2026-11-11).
- A tile that promises a result which then never comes.
- Pages that grow long with elements that only wait (IZLES #292 rules 1, 3, 9): the tile is one row, never a card.
- A second score, or a number the app invents.

## 3. Approaches

| | Approach | Trade-off |
|---|---|---|
| **A (chosen)** | Ring correctness first (invisible), then one shared waiting tile placed in every real waiting slot | the most work (about three days), touches about a dozen Porcelán screens in their waiting state only |
| B | The waiting tile only | cheaper; the ring's night pulse stays stored and unused, duplicate workouts can inflate the food budget |
| C | Oura cloud connection | the only route to Oura's scores, HRV and temperature; needs a developer application and sign-in by the owner; the terms bar Atlas from reasoning over the data and from keeping history |

Within A, where the tile shows: (i) only where a waiting text exists today, (ii) those plus one collecting place,
(iii) **in place everywhere, in the future card's slot (chosen by the owner)**. (iii) is affordable because only
three cards are truly hidden today.

## 4. Part A — the ring's data

### A1 Night pulse as the resting-pulse fallback

- The phone already computes the mean heart rate over the winning night's asleep intervals and uploads it as
  `sleep_log.sleeping_hr` (`HealthSync.swift:183`); nothing reads it. Oura does not write a resting heart rate to
  Apple Health (its own list, 2026-12-02), so today the Regeneráció pulse signal and the capacity's pulse factor
  would simply stay empty with the ring.
- New pure rule, one place, used by both consumers: for a target day pick **one kind** of pulse, `resting`
  (`daily_metric.resting_hr`) if the day has it, else `night` (`sleep_log.sleeping_hr` of that wake day). The
  baseline is built **only from history of the same kind**; the two are never mixed in one baseline or comparison.
  The existing minimums stay: 7 readings for Regeneráció (`BoopRegeneracio.MIN_PULSE_READINGS`), 5 days for capacity
  (`CapacityDayService.java:54`).
- Consumers: `BoopDayAssembler` (history at `:149-157`, into `BoopRegeneracio`) and `CapacityDayService`
  (`:181-206`). Where the pulse signal is named to the user it says „éjszakai pulzus” when the night kind is in use.
- Shown: the Alvás page's night sheet gets the night pulse as one more fact of the night.
- Experiments, patterns and the chat context keep reading `resting_hr` only (a kind change in the middle of an
  experiment would fake an effect). `CapacityDayService`'s `DayRead.restingHr` also flows into the season's load
  model: the builder checks that reader and keeps it on `resting_hr` unless the same one-kind rule can be applied.

### A2 One workout per overlapping time window

- Pure function over a day's wearable workouts: two rows belong together when their overlap is at least half of the
  shorter one. From a group keep one: a row **not** written by a ring app wins over a ring app's row (same app list
  as `SleepNightBuilder.sourceRank`: oura, ultrahuman, ringconn), then the one with energy, then the longer.
- Applied **before** every reader of a day's workouts, so no consumer has its own tie-break: `BurnedEnergy.of`
  callers (`BoopDayAssembler.java:179`, `KajaDayService.java:285`), the session load in `BoopDayAssembler.java:482`
  (duplicates inflate Terhelés today), `DayMovementHealthAdapter` (`:42-44` keeps the largest energy per session
  today, which would let a ring row beat the watch), `WatchWorkoutEnergyAdapter.java:35` (the workout-finish energy
  figure), and any list of the day's workouts the app shows.
- Rows are not deleted or changed.

### A3 Smaller fixes on the phone

- Mindful minutes: the union of the sessions' time, not the sum of durations (`HealthKitReader.swift:136-146`).
- Daily rows and heart-rate buckets are re-read for the last 7 days instead of 2 (`HealthSync.swift:211, 329`), so a
  ring that syncs late still lands in `daily_metric`. Builder: confirm the extra queries are cheap, else keep 2 days
  for buckets and 7 for daily rows.

### A4 First night with the ring: one read-only check

When ring rows first appear in production, list which measurements carry the ring's bundle (presence only, no values
copied anywhere) and correct research note §1.1 and `docs/features/boop-ios.md`. If a resting heart rate does arrive
after all, A1 needs no change: the `resting` kind simply wins.

The owner's own steps, outside the build: turn on Apple Health sharing in the Oura app, keep the Oura membership
active (the sharing needs it), wear the ring at night.

## 5. Part B — the waiting state

### B1 The tile (Atlas · Porcelán kit)

Two sizes of one element. **Slot size:** one row in the slot of a future card or section, full width (#311),
flatter than a card (#312). **Inline size:** when the wait sits inside something that stays (one vital among
several, a load dial, a row of a list, a value on a stat card), the element stays and only its waiting line changes
to the same grammar: the quiet icon state, the `n / N` count, at most one short sentence. The slot size:

```
◔  Heti összevetés                      4 / 6 edzésnap
   Hat edzésnap után a saját szokásodhoz mérlek.
```

- Left: the future card's own icon, quiet. Title: the future card's title. Right: the count. Below: one whole
  sentence in Atlas's voice saying what the result will be.
- **States:** `collecting` (count + sentence) · `noFinding` (no count, one line: „Megnéztem, egyelőre nem látok
  összefüggést.”) · `ready` (the tile is gone, the real card is there, with a small standing „új” mark until he has
  seen it once; the mark is remembered on the phone per place).
- **The count** is `n / N` with its unit, taken from the real rule. A gate with two conditions shows both
  („9 / 14 nap · 2 / 5 értékelés”). For a wait of 14 or fewer, short segments are drawn under the title; longer waits
  show only the number.
- **Wording rules:** never „még X nap” (every window slides, so a count can go down); never a date; never a word
  about a missed day; where the result needs a real pattern, the sentence says what is being watched, not what he
  will get.
- **Unlock:** the tile turns into the card in place with the kit's ordinary transition; reduced motion: an instant
  swap. No sound, haptic, notification or celebration.
- **Accessibility:** one combined VoiceOver element (title, „még gyűjtöm”, the count in words, the sentence); the
  icon is hidden from it; at the largest text sizes the count moves under the title and the tile grows.
- No emoji, no SF Symbols except chevrons; the icon comes from the Porcelán icon set.

### B2 Where it goes

Existing waiting texts and drawings that move onto the tile (their ready state is untouched):

| # | Place | Real rule | Count known to the phone today |
|---|---|---|---|
| 1 | Ma, the health door's learning line; Test, each vital | 7 earlier days with a value, in 30 | yes |
| 2 | Test, body composition | 5 measurements in 90 days | yes (Porcelán shows none today) |
| 3 | Regeneráció detail, pulse baseline | 7 readings (after A1: of the kind in use) | in a text → as numbers |
| 4 | Napló check-in, „Atlas tanul rólad” | the hypothesis closest to its own minimum (`evidenceHits + evidenceMisses` of `testPlan.minN`, `BoopCore/Ritmus/CheckinInsights.swift:91-101`; the server's floor is 8 paired days) | yes. Stays hypothesis-based and count-only: no ready card and no `noFinding` (the finding arrives as Atlas's observation, which has no fixed slot). Today's „Még X nap, és megmondom.” goes (pattern-gated) |
| 5 | Testadatok / Heti tanulás, learned energy base | first 10 usable days of 28 | yes (10 dots today) |
| 6 | Szakértők, an experiment's data; the hit rate | 4 of the last 14 days; 10 resolved predictions | yes |
| 7 | Szokások, formation estimate | 5 repetitions | yes |
| 8 | Edzés, load dials | 3 earlier weeks with load of the last 4 | yes |
| 9 | Rutin weight pace | 4 weigh-in days in 21 (`SeasonOverviewService.java:57-58`) | **no** → new field |
| 9b | Súly weekly pace | a trend exists from 2 weigh-in days (`WeightTrendService.java:112-132`); the number that shows today from 2 days keeps showing | yes (`n / 2`) |
| 10 | Day capacity, „Még tanulom, mennyit bírsz” | 14 full days **and** 5 days with a day close or any check-in (`CapacityDayService.java:175-176`, `min-labels: 5`); the rule stays, the unit is worded as what it is, not as "ratings" | only the second count → both counts and both targets |
| 11 | Start page, the empty tile while there is no brief | „n / 14 éjszaka” is only the phone's own gate for this tile (`NapEmptyState.swift:9-16`); nothing happens at the 14th night, and the sentence promising the first correlation there has no rule behind it | the promise goes. The tile says what is being watched, pattern-gated wording, and shows a count only when row 4 has a hypothesis to count; the phone's 14-night gate for hiding the tile may stay |

Cards hidden today that get the tile in their own slot:

| # | Place | Real rule | Kind |
|---|---|---|---|
| 12 | Terhelés detail, weekly comparison (and the own scale) | 6 training days in 28 (`BoopTerheles.java:40`) | count only |
| 13 | Day capacity, „Ebből tanulok” | 3 matching cases, 2 consistent, contrast 0.25 (`CapacityPatterns.java:39-41`) | pattern-gated: `collecting` while row 10 is still learning, then the patterns or `noFinding` |
| 14 | Rutin, how he eats after a short night | 5 short and 10 other nights in 60 days, plus an effect (`SeasonInsights.java:43-44`) | pattern-gated: two counts, then the card or `noFinding` |

Left as they are: the food score's same-day lock (already a clear count), the experiment verdict text on the old Évad
screen (no Porcelán screen yet), places with no numeric rule (records, first-time weight, usual meals), and Atlas's
occasional observations on the Ma wall (no fixed slot).

### B3 Data

One shape for every place, additive to the existing contracts (existing fields such as `dataStatus` and
`reps / minReps` stay and are mapped on the phone):

```
progress: [{ have: int, need: int, unit: night|day|trainingDay|weighIn|measurement|rating|repetition|prediction|week }]
waitState: collecting | noFinding   (absent when ready)
```

New server fields: weight pace (row 9), capacity learning (row 10), Terhelés (row 12), capacity patterns' state
(row 13), short-night observation (row 14). Rows 1, 2, 8, 9b are computed on the phone and need none.

## 6. Prior art (researcher, 2026-12-23; full list in the research note §3.1)

| Pattern | Source | Taken? |
|---|---|---|
| "N within the last M", named states, a preliminary first value | Oura support pages (Sleep Debt, Cardiovascular Age) | yes: counts never reset; `noFinding` and the „új” mark are our named states |
| Count real observations, not calendar days | WHOOP, *What to Expect in Your First 30 Days* | yes: every unit is an observation |
| One sentence = action + count + payoff | Apple, <https://support.apple.com/en-us/120142> (2026-09-14) | yes, minus the payoff promise where a pattern is needed |
| A bare "No status" | Garmin HRV status manual | rejected: says neither what nor how far |
| Unlock ladders, streaks | WHOOP marketing; Silverman & Barasch, JCR 2023 (broken streaks lower engagement) | rejected |
| Determinate, honest progress | Apple HIG, progress indicators (2023) | yes, by inference; the HIG has no text on "insight not ready" |

Not found anywhere: what these apps do at the moment of unlock, and evidence that a countdown to an insight improves
retention. The quiet swap is our own judgement.

## 7. Codebase terrain (investigator, 2026-12-23; anchors in the research note §2 and §3.2)

- **Affected features:** `wearable`, `boop` (Regeneráció, Terhelés), `capacity`, `season`, `meal` (burned energy);
  iOS `BoopCore/Health`, `BoopCore/Vitals`, the Porcelán kit and about a dozen `P…` screens.
- **Patterns to follow:** contract first under `api/`; pure rule classes with unit tests (`BoopRegeneracio`,
  `ExperimentEvaluator`, `SleepNightBuilder.sourceRank`); the phone's `VitalReading.Calibrating(have, need)`; the
  check-in learning card (`Porcelan/Ritmus/PCheckinInfo.swift:66-80`) as the closest existing look.
- **Traps:** sleep source priority exists only on the phone and only for sleep; daily vitals average all sources;
  heart-rate buckets carry no source; the day key is the wake day in phone time while workouts are dated in the
  server's zone; cross-feature reads must go through ports (`ArchitectureTest`); `docs/CODEMAP.md` must be
  regenerated after every merge; `docs/features/boop-ios.md:1765` names a wrong endpoint (fix in passing).
- **Production today (presence only):** no ring rows yet; `sleeping_hr` never filled; no respiratory-rate rows.

## 8. Steps (each mergeable)

1. **Ring correctness** (A1–A3): server rule + consumers, phone fixes, the night pulse on the Alvás night sheet.
2. **Progress data** (B3): the five new server fields.
3. **The tile + the existing waits** (B1, rows 1–11).
4. **The three hidden slots** (rows 12–14).
5. Docs, independent review, ship; A4 when the ring's first night is in.

Before step 3 is built: a first cut in the simulator, shown to the owner together with the plan: the slot size
in a count-only place (row 12) and in a pattern-gated place with its `noFinding` line (row 14), the inline size in
one place (a vital on Test), the „új” mark on a card that just became ready, and the largest text size.

## 9. Kész, ha…

- [ ] With a night that has heart rate but no resting heart rate, Regeneráció shows a pulse signal named „éjszakai
      pulzus” after 7 such nights, and the capacity uses it after 5 (unit tests on the rule; one integration test each).
- [ ] A baseline never mixes the two pulse kinds (unit test).
- [ ] Two overlapping workouts from a watch app and a ring app count once in burned energy and in the day's movement,
      and the watch's row is the one kept (unit + integration tests); no row is deleted.
- [ ] Mindful minutes of overlapping sessions equal the union (unit test).
- [ ] Every place of §5 B2 shows the tile in its waiting state with the count from the real rule; rows 12–14 show it
      where nothing showed before; pattern-gated places show `noFinding` when the data is complete without a result.
- [ ] No visible sentence promises a result at a number the code does not use (row 11).
- [ ] The ready state of every touched screen is unchanged (parity: every control, input, route and data field).
- [ ] Largest Dynamic Type sizes, VoiceOver labels, reduced motion, smallest iPhone width, dark and light; no emoji,
      no "Mezo" in a visible string; smooth scroll on the heaviest touched page.
- [ ] Gates: backend focused tests + `ArchitectureTest` with Testcontainers; `xcodebuild test` for BoopKit and Boop;
      `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] Docs: `docs/features/boop-ios.md`, the touched backend feature docs, IZLES line for the waiting tile, decisions
      log, roadmap entry.
- [ ] Shipped: merged to main, deploy green, the version live; the phone install is done by the coordinating session
      on the owner's word.

## 10. Left to the builder

Where the shared pulse rule and the workout-overlap rule live so that `ArchitectureTest` passes; the exact field
names; the icon per place; the Hungarian sentence per place (one whole sentence each, checked against IZLES #292
rule 6); how the „új” mark is stored; whether the old Évad experiment text is worth touching.
