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

## Screens (final cut, owner rounds 2026-12-19 → 12-20)

The owner rejected the first cut's inner tabs, then the wide graphic cards, and shaped the page in rounds: a reference
picture (small stacked cards left, the figure large right, one wide card below), bell and settings back in the head, no
pace dial, no „Súly rögzítése" button (the „+" logs it), no Atlas mark, one hue in every chart, verdict and Atlas's
sentence in **one** card, the drawers' charts **C, B, B**, then every list on both pages as **swipeable cards** — except
Alvás „Mit tehetsz", which stays a list.

- `PTestWeightPage` — head: back · „i" (pace explainer) · bell · gear. `PSulyTop`: three stat cards (today's weight ·
  weekly pace · fat %) beside the `merleg` figure (hidden at accessibility sizes); each card opens its page or drawer.
  `PSulyStatus`: the one card with the verdict, Atlas's full sentence and `PSulyGoalTimeline` (the weeks to the goal as
  one bar, the goal's date); tapping it opens the chat. States: loaded, bones, error / no net with retry, cached line,
  no Rutin (the weigh-in count), empty.
- `PSulyHetPage` (pushed) — `PWeekPager` with arrows, 12 weeks back; the week's average, step, eaten / burned
  averages, workouts; the days as a **carousel of day cards** (weight or „nem mértél", eaten and burned bars, the
  workout or „Nem edzettél", the note). Energy read as before, no server change.
- `PSulyCurveSheet` (drawer) — „Hétről hétre": the trend's change week by week as bars with the plan's line (B); the
  Rutin's road (`PCPlanCurve`) with the Rutin door; „Heti átlagok" as a **carousel**.
- `PSulyBodySheet` (drawer) — fat % · lean · BMI as then-and-now (B), the 90-day count, the explainer, ask Atlas.
- `PAlvasPage` — the same shape: head with „i" · bell · gear; three stat cards (Az éjszaka → night sheet · Mély alvás →
  deep drawer · Heti átlag → history) beside the `ebredes` figure; the status card (score dial, headline, Atlas's
  sentence, opens the chat); resting pulse row (hidden area as today); „Mit tehetsz" list with the bedtime reminder.
- `PAlvasDeepSheet` (drawer) — the 7 bars with their minutes on top, today · average · best, „Ami hatott rá" as a
  **carousel**.
- `PAlvasHistoryPage` (pushed) — the average, the nights as a **carousel of night cards**, newest first (length, bar,
  deep minutes or „nincs szakaszadat").
- `PAlvasNightSheet` — unchanged from the first cut.

## Parity list (83 rows: 83 megvan)

Every row of the first cut's list stands (Súly 43, Alvás 30, night sheet 10). Moved, not lost: the log action → the
„+" logger; the pace dial's value → the „Heti tempó" card (spoken label kept); „Kérdezd Atlast" → the status card; the
Rutin door → the 12 weeks' drawer; the three Alvás tabs → the two stat cards and their pages; this week's weigh-ins →
the week page's day cards. Left out on purpose, as before: the prototype's 30 / 90 day switch and gap-to-trend number.

## Az én döntéseim (he can correct them)

- **Súly türkiz, Alvás lila**, each in one hue across its charts.
- **Weeks change by the arrows only** on the week page and the history page: a sideways swipe now pages the cards, and
  the two gestures would fight. (Before, a swipe also changed the week.)
- **Carousels become a plain stack at the largest text sizes** (the kit part does this); the figure hides there.
- **Equal card heights**: a day without a workout says „Nem edzettél", so the cards do not jump while swiping.
- Kit: `PCSubpage.swift` keeps `PCPlanCurve`, `PCHypnogram`, `PCStageLegend`, `PCWeekBars` (now with numbers on the
  bars); the first cut's inner tabs and the unused charts are removed.

## Kész, ha…

- [ ] Parity: 83 / 83 rows *megvan*, with stills or tests.
- [ ] Switch off: the old Súly room, Alvás room and sleep sheet unchanged (app tests pass, one still each).
- [ ] Entries: the Test page's two cards, a chat link, a habit, `-previewRoom suly|alvas` land on the new pages; every
      stat card and the status card open their target.
- [ ] Looks: light and dark, largest accessibility size, the smallest iPhone, loading / error / no net / no Rutin /
      empty states, Reduce Motion; the carousels swipe and stack at the largest size.
- [ ] VoiceOver: every control labelled, removed texts spoken, the figures hidden.
- [ ] Canon: one coloured card, the hue, one scene per screen, `PCSymbol` everywhere, checked against `kanon.md`,
      `kepek.md`, `docs/IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit and Boop; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` rows 24 and 24b, `kanon.md` §10 (stat cards beside the figure, one status card, lists as
      swipeable cards except action lists), `boop-ios.md`, roadmap + milestone, decision in `14-decisions.md`,
      `docs/IZLES.md` lines for what he rejected.
- [ ] Shipped: merged to main. **Phone install: later**, the owner's word (2026-12-19, „majd telepítjük később").

## Amire most adsz engedélyt

Merge to main after the gates and a fresh review. **No picture spending** (0 USD; the ledger stands at 9,67 USD of the
10; the figures are existing scenes). **No phone install** in this run. The shared kit gets one **new** file
(`PCSubpage.swift`); no existing kit or shell file changes.
