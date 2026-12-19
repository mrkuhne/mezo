# Átépítés 24 + 24b — Súly és Alvás · `mezo-r36n9.421.16`

> `/atepites` map rows 24 (the Súly page: Ma · Test · Napló, two explainers) and 24b (the Alvás page and its night
> sheet), one run: two small areas under the Test page. Súly is a *sync* of the prototype's `PTestWeightPage`; Alvás had
> no Porcelán page. Behind the „Új kinézet" switch; switch off stays today's app exactly. Branch
> `feat/atepites-24-suly-alvas`; first cut `08c655232` and later (stills: the session notes folder, `24-suly-alvas/`).

## What changed in the area since 2026-12-13

Nothing in behaviour: `git log --since=2026-12-13` on `ios/Boop/Suly/`, `Nap/AlvasRoom.swift`, `Nap/SleepSheet.swift`
shows only the picture rounds (the scenes `merleg`, `ebredes`, `alvas`), the A1 merge and „Évad" → „Rutin".

## Entries (each lands on the new screen with the switch on)

| Entry | Door | With the switch on |
|---|---|---|
| Test page: the weight card, its „→" | `PorcelanShell.roomPage(.suly)` | `PTestWeightPage` (the shell already routed here; name and signature kept, the shell is not touched) |
| Test page: the sleep card, its „→" | shell → `NapView` → `AlvasRoom` | `AlvasRoom.body` picks `PAlvasPage` on `PCLook.on` |
| Chat links `suly` / `alvas`, the bell's Súly to-do and its notification (`CsengoRoute.suly` → `RitmusRouter`), habits (weight, sleep), the hidden Évad's „Súly szoba" | `.room(RoomEntry(.suly / .alvas))` → the same shell doors | the new pages |
| Any old-look page that still drills into the rooms (switch on, page not rebuilt yet) | `SulyRoom.body`, `AlvasRoom.body` | the new pages |
| „Az éjszaka részletei" (the night card) and every old caller of the sleep sheet | `SleepSheet.body` picks on `PCLook.on` | `PAlvasNightSheet` |
| „i" on the Alvás page | the page | `PScoreInfoSheet(.alvas)` (row 8's sheet, reused) |
| Ma: the Alvás score tile | row 8 | the sleep **score** page, not this one (unchanged) |
| The bedtime reminder's notification | — | opens no page (checked: its taps route to the daily-loop covers only) |

## Screens (second cut, owner 2026-12-19)

The owner rejected the first cut's three inner tabs („nagyon sok a bloat info … rendezetlenek a szövegek … a napló meg
egy végtelen görgetés") and chose, in three answers: **one page with doors**; the week page's day shows **weight,
eaten, burned, the workout's part apart**; **Alvás the same way**.

- `PTestWeightPage` — hero (pace dial + scale, headline, „Súly rögzítése"), `PSulyTrendCard` (trend + weekly pace vs
  plan, the one coloured card), `PSulyGoal` (the goal's road `PCGoalRoad`: start · now · goal or the band; done · left
  · weeks; Rutin door; no Rutin: the count), `PSulyDoors` (A hét with its 7 day dots · 12 hét with a spark · Test with
  the fat %), ask Atlas. States: loaded, bones, error / no net with retry, cached „Nincs net" line, no Rutin, empty.
- `PSulyHetPage` (pushed) — `PWeekPager`: the week's name between two arrows, swiped sideways back 12 weeks; the
  week's average and step, eaten / burned per day averages, workouts; `PCEnergyWeek` (weight beads over eaten vs
  burned bars, workout part solid) + `PCEnergyKey`; the days newest first (weight, note, eaten · burned · workout with
  its name). Energy read per shown week: intake days (`TestadatokStore.days`), today's eaten (`kajaDay`), Health
  active energy (`VitalsStore.days`, 90 days), workouts (`movementDays` + `dayMovement`). No server change.
- `PSulyCurveSheet` (drawer) — 12 weeks' numbers, `PCWeighChart` (every weigh-in, the trend, the goal), the Rutin's
  road (`PCPlanCurve`), the weeks' averages with their steps (the old Napló's weekly averages).
- `PSulyBodySheet` (drawer) — fat % · lean · BMI, the two 90-day lines, the body explainer inline, ask Atlas.
- `PSulyInfoSheet` — the pace explainer.
- `PAlvasPage` — hero (sleep score + `ebredes`), the night card (opens `PAlvasNightSheet`), Atlas's sentence, two doors
  (Mélyalvás with mini bars · Előzmények with the 7 nights' average), Pulzus (hidden area), „Mit tehetsz" with the
  bedtime reminder, ask Atlas.
- `PAlvasDeepSheet` (drawer) — today · week average · best, the 7 bars, „Ami hatott rá" (the old Hét tab).
- `PAlvasHistoryPage` (pushed) — `PWeekPager` over the nights the phone keeps (`VitalsStore.nights`, 31): average,
  best night, bars, nights with deep minutes where the brief has them (the old Előzmények tab, now week by week).
- `PAlvasNightSheet` — unchanged from the first cut.

## Parity list (83 rows: 83 megvan)

**Súly page (43):** back · log action (primary button) · pace dial with its spoken label · head line and sentence ·
the head's no-net / server-error words · three tabs (and `-sulyTab`) · pull to refresh · reload on open · both
explainers (header „i" and the Test tab's row) · Ma: today's weigh-in line, this week's count, the direction (arrow +
spoken), the cached-data line, the trend, the goal or the band, the weekly rate with the plan's („terv 0,4"), the
no-Rutin count („N mérés eddig"), the curve against the plan with its week labels and trailing („12 hét"), done ·
left · weeks on this pace, the curve's empty line, this week's weigh-ins (count, rows with weekday · date, source or
note, kg, the pencil for a note), the empty week line, the goal's door to the Rutin (only while the Rutin page is
shown, as today), ask Atlas · Test: fat %, lean kg and BMI with direction, „BMI · nincs magasság", the cached line,
the two 90-day lines with first date, „ma" and the source line, the Feelfit empty note, ask Atlas · Napló: twelve weeks
by week with their average, the empty note, the older-weigh-ins line · the loading and failed states of every tab.

**Alvás page (30):** back · „i" → the score's explainer · score dial and its spoken label · headline · Atlas's
sentence (now in Atlas's own note, once) · three tabs (and `-previewRoomTab`) · the night card → the night's details ·
total sleep · deep sleep with its week direction · resting pulse · bed and wake times · the hypnogram with its times
(its footnote is spoken) · the pulse door (hidden area, as today) · the bedtime reminder's switch with its time (the
old icon grid's „Lefekvés" and the step's „Emlékeztess" are one switch now) · the grid's „Előzmények" and „Mi hat rá"
are the tabs themselves · Hét: seven days of deep sleep with labels and average, the no-week line, average · best ·
today (with direction), what affected it · Előzmények: the days, newest first, with bars, the empty note · „Mit
tehetsz": the steps (time, title, line, done or planned), the no-stages line, tonight's tip · ask Atlas (three).

**Night sheet (10):** the night's length as title · the sleeping scene · Mély with its delta to the week · Elalvás with
the wake time · the stages with four clock times · the legend (stage, time, share) · the no-stages line · seven days of
deep sleep · Atlas's reading · the no-data note.

**From the prototype, left out on purpose:** its 30 / 90 day switch and the gap-to-trend number (today's page has
neither; nothing is invented).

## Az én döntéseim (he can correct them)

- **No inner tabs**; the first cut's `PCInnerTabs` is removed from the kit. Doors are raised tiles; drawers open large.
- **New kit parts** (all in `PCSubpage.swift`, native vector): `PCGoalRoad`, `PCWeighChart`, `PCEnergyWeek` +
  `PCEnergyKey`; `PCWeekBars` gained `lit:`. Kept from the first cut: `PCPlanCurve`, `PCHypnogram`, `PCStageLegend`.
- **Eaten wears the food hue, burned the training hue** on the week page, so the source reads at a glance.
- **Burned = Health's active energy**, the workout's part inside it (never added on top); a day without active energy
  falls back to the movement day's own burn.
- **Text diet**: with data the Súly head's sentence is spoken, not shown (it repeats the trend card and the goal's
  road); the Alvás night card drops the clock times (they stand in „Mit tehetsz"); the hypnogram lives in the night
  sheet only.
- **The 12 weeks' first number is labelled with its date** (the trend may start later than 12 weeks back).

## The owner's question (one)

The weight page's colour: **türkiz** (as its card on the Test page and the prototype; my pick) or **lila** (the Test
page's). The sleep page is violet either way (Alvás's own colour is the Test page's). For the Ma score pages he chose
„saját szín" (#275).

## Kész, ha…

- [ ] Parity: 83 / 83 rows *megvan*, with stills or tests.
- [ ] Switch off: the old Súly room, Alvás room and sleep sheet unchanged (app tests pass, one still each).
- [ ] Entries: the Test page's two cards, a chat link, a habit, `-previewRoom suly|alvas` land on the new pages.
- [ ] Looks: light and dark, largest accessibility size, the smallest iPhone, loading / error / no net / no Rutin /
      empty states, Reduce Motion.
- [ ] VoiceOver: every control labelled, removed texts spoken, the figures hidden.
- [ ] Canon: one coloured card, the hue, one scene per screen, `PCSymbol` everywhere, checked against `kanon.md`,
      `kepek.md`, `docs/IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit and Boop; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` rows 24 and 24b, `kanon.md` §10 (inner tabs, plan curve and night charts), `boop-ios.md`,
      roadmap + milestone, decision in `14-decisions.md`.
- [ ] Shipped: merged to main. **Phone install: later**, the owner's word (2026-12-19, „majd telepítjük később").

## Amire most adsz engedélyt

Merge to main after the gates and a fresh review. **No picture spending** (0 USD; the ledger stands at 9,67 USD of the
10). No phone install. The shared kit gets one **new** file (`PCSubpage.swift`); no existing kit or shell file changes.
