# Boop világos S5 — the Test tab (plan)

- **Issue:** `mezo-r36n9.288.7` (parent `mezo-r36n9.288`) · **Branch:** `feat/boop-vilagos-s5-test`
- **Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §5.2 item 6, §5.7, §6, §8, §11
- **Spike:** owner OK 2026-12-07 (commit `9568c90a9`, `-vtab test -previewTest default|off|empty`)
- **Owner calls with the spike OK (2026-12-07, „Mehet, ajánlással”):** weight is coloured by the season's direction
  (toward the goal = better, away = worse; no season / holding = grey); the usual range is the last **30 days**
  (same as the Ma score pages).
- **App only.** No server, contract, `BoopAPI` or project-file change (data: Apple Health on the phone + the existing
  Súly reads). Parallel sessions: S3 Napló owns the API hot spot, S4 Edzés its folder; this slice touches only
  the paths in the issue's *Owns:* list.

## What gets built

1. **Readings (BoopCore, pure, TDD)** — `ios/BoopKit/Sources/BoopCore/Vitals/`:
   - `VitalKind` gains `vo2max` (higher better, sparse). Wrist temperature is shown as a **signed deviation** from
     your median (scouting: Oura/Apple), still neutral polarity (off either way = worse).
   - `SparseReading` for irregular measurements (body fat % — higher worse, lean mass — higher better, VO₂max):
     latest value + its age in days, series of the window, usual range = 20th–80th percentile of the earlier
     measurements once there are ≥ 5 of them; **stale** after 7 days (body composition) / 21 days (VO₂max): the card
     says „N napja mérve” in grey and the value does not count in the summary.
   - `SleepReading`: the last 14 nights' asleep minutes from Health (`buildNights`), last night replaced by the
     brief's server night when present (so a manually logged night counts); usual range from the earlier nights
     (≥ 7). Shorter than usual = worse, longer = grey „Hosszabb a szokásosnál”, in range = normal.
   - `WeightReading`: trend kg, weekly pace, goal and course from the Súly snapshot; pace coloured by course
     (cut: losing = better; bulk: gaining = better; maintain/no season: grey), last weigh-in age.
   - `BodySummary` (replaces the Ma-only `HealthWatch` use): every fresh verdict — the five overnight values, sleep
     length, and the sparse values when fresh — counted as checked / normal / off, with the off ones named and their
     direction („magasabb”, „alacsonyabb”, „rövidebb”). One sentence of meaning only when ≥ 2 of resting HR up, HRV
     down, respiration up, wrist temperature off (Apple's two-signal rule): „Ez gyakran fáradtság, kevés alvás vagy
     készülő betegség jele.” Never a diagnosis, never a number in Notion.
   - `VitalsStore` reads 90 days of daily rows (daily vitals still judged on the last 30) and 15 nights of sleep
     samples, once per 10 minutes, never at launch; the last readings stay on screen after a failed read.
2. **Test tab (app)** — `ios/Boop/Test/`: `TestPage` as in the spike, fed by a pure builder
   `testState(vitals:sleep:suly:brief:)` (unit-tested). Cards open: Alvás → the existing sleep detail; Súly → the
   existing Súly room; „Kézi rögzítés” → the quick sleep entry; „Mérés rögzítése” → the quick weight entry (both
   already exist in the „+” sheet). States: loading (placeholder cards), no Health permission (hero says so + a
   „Kapcsold össze” button that opens the existing Health connect), learning („Még tanulom · n/7”), stale, missing
   („Nincs mérés”), Súly offline (the cached picture with its age), Súly unreachable (card says so; the rest works).
   Groups: Testösszetétel · Szív és légzés · Erőnlét és hőmérséklet; a group with nothing ever measured shows one
   quiet line instead of empty cards.
3. **Ma's Egészségfigyelő** — `MaHealthCard` (that struct only) reads `BodySummary`: „Minden a megszokott
   tartományban” or „HRV alacsonyabb, pulzus magasabb a szokásosnál”, the same n/m dial as the Test tab, opens Test.
4. **Shell** — the `.test` entry shows `TestPage` (one-line change; the placeholder struct is removed).
5. **DEBUG review** — `-previewTest default|off|empty|nohealth`, `-testScroll comp|heart|other` (preview data
   through `PreviewVitalsReader`'s new sleep / VO₂max rows, kept in the Test folder).

## Kész, ha…

- [ ] **What the owner sees:** the Test tab matches the approved spike (hero summary + off chips, Alvás card,
      Súly card, three groups of trend cards) with real data on the phone; states loading / no permission /
      learning / stale / missing / offline each shown in the simulator; smallest iPhone width (iPhone SE 3rd gen)
      and reduced motion checked; no emoji, no „Mezo” in any visible string.
- [ ] **Semantics:** every card's colour follows its polarity against *your* 30-day range; wrist temperature as
      ± °C; weight by the season's course; a missing value is never 0; stale values are grey and not counted.
- [ ] **Ma:** the Egészségfigyelő card names what is off (or says all normal) and opens the Test tab; its count
      equals the Test tab hero's.
- [ ] **Parity:** sleep detail, manual sleep entry, Súly room and weight entry all reachable from the Test tab;
      nothing else on Ma or in the shell changes.
- [ ] **UX/UI + performance:** Dynamic Type at the largest accessibility size (cards stack, nothing clipped),
      VoiceOver labels on every card and button; smooth scroll; no Health read at launch; cached / last readings
      show at once on return.
- [ ] **Gates:** `xcodebuild test` BoopKit (new Vitals tests green) and Boop; `node scripts/gen-codemap.mjs`;
      `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] **Docs:** `docs/features/boop-ios.md` (Test tab section), feature-index row, milestone entry; handbook page
      for the Test tab under `docs/boop-handbook/`; `_kiadasok.json` row; `_dontesek.json` row for the two owner calls.
- [ ] **Shipped:** merged to main (local `--no-ff`), pushed, the app installed on the phone (if no other session
      is installing at that moment) and the Test tab walked through with real data; Notion synced once.

## Steps (one session, committed one by one)

1. TDD the readings + summary in BoopCore (`Vitals*Tests`), extend `VitalsStore`.
2. Builder + Test page wiring + states + preview data; Ma card; shell entry.
3. Simulator round over every state + accessibility sizes + SE width; one fix round.
4. Gates, docs, handbook, final fresh-context review (most capable model), fixes.
5. Rebase on main → `--no-ff` merge → push → fast-forward the primary checkout → phone install → live walk →
   Notion sync → close → Hungarian report with screenshots.

## Amire most adsz engedélyt

- Merging this slice into main and pushing it (the server is not touched, so there is no deploy).
- Installing the new build on your phone — only when no other session is installing. If the phone is locked,
  everything else gets finished and the install is the one item left in the report (you unlock it).
- No production data change, no spending, nothing sent in your name.
- Files other sessions own are not touched. If S3 Napló or S4 Edzés lands first, I rebase on top of it and resolve
  the shared shell line and the shared Notion source files (keeping both sides).
