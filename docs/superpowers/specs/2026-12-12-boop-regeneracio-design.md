# Regeneráció v2 — the daily recovery score from the data that really arrives (design)

bd: `mezo-r36n9.288.21` · sibling: Terhelés `mezo-r36n9.288.20` · status: approved by the owner 2026-12-12 („Igen, jó így")

## 1. Intent

The owner opens Ma in the morning and wants an honest answer to "how recovered am I, and why". Today the score is
often missing, partly made of a placeholder, and never explains itself. He asked (2026-12-08) to map the calculation
and improve it with the signals he really has. On 2026-12-12 he picked **option B**:
„B - és be van kapcsolva, csak nem hordtam órát, ez az én hibám".

What B promised him, and what this design must deliver:

1. A week of sleep, not only the last night.
2. The morning check-in moves the score, at most ±10 points.
3. Yesterday's training counts by how hard it was, not only by minutes.
4. Illness and kímélő mód count.
5. A missed night still gives a score.
6. He sees what pulled it down and how many data it was made from.
7. Resting pulse counts when the watch was worn, and several signals off at once give a warning.

## 2. Today (recon)

`BoopScores.compute`: `0.45·alvás + 0.35·pulzus + 0.20·load`, where `alvás` is the Alvás score itself, `pulzus` is
`70 + 6·(14-day mean − today)` or a fixed 70 when missing, and `load = 100 − min(60, yesterday minutes / 2)`. It
needs a night logged for today and 14 nights in 60 days.

Weak points:

- **Availability.** Over the last 60 days the owner would have had a score on 20 days (9 of the last 30).
- A missing pulse is replaced by a fixed 70, with no sign of it on the screen.
- One earlier reading is enough for a pulse "baseline".
- Check-ins and kímélő mód are ignored; load is blind to effort.
- **Display bug:** `state` is `learning` whenever the score is null, so a day without a night reads
  „Még tanulja a szokásod, 14/14" although nothing is being learnt.
- The brief's input hash contains neither the resting pulse nor check-in values, so a pulse that syncs later does
  not refresh the stored score.

### Data coverage (production, counts only, 2026-12-12)

| Signal | Source | Coverage |
|---|---|---|
| Sleep duration | Sleep Cycle via Health, or by hand | 20 of 60 nights, 9 of 30. The gaps were never measured; the ingest is fine (`mezo-r36n9.389`) |
| Resting pulse | Huawei via Health | 22 of 60 days; gap 11-17…12-07 because the watch was not worn; arriving again 12-08 |
| HRV | none ongoing | 6 samples, all from one week (11-10…11-16) on an Apple Watch |
| Respiratory rate, wrist temperature | none | 0 |
| SpO2 | Huawei | occasional |
| Morning check-in | app | new four-check-in flow live since 12-11; rested, soreness, pain, energy, stress are always asked |
| Steps | iPhone | every day |
| Workouts, gym and sport logs | Huawei / app | arrive; logs carry effort |

## 3. Prior art

- Oura Readiness and Garmin Training Readiness combine several contributors and show them; a multi-day sleep balance
  sits next to last night; a contributor is shown on its own, so the user sees what moved the score.
- Apple Vitals gives no score: it needs 7 nights for a typical range and only notifies when **two or more** signals
  are outliers together. We take the "two signals" rule and the 7-reading minimum.
- Bevel refuses a score without both HRV and resting pulse. That would leave this owner without a score most days.
- Subjective wellness follows training load more sensitively than most objective markers (Saw 2016); a resting-pulse
  rise is a moderate marker of illness and overreaching; sleep duration is strong evidence; calendar load and body
  composition have no validated link to recovery, so they get no weight.
- The weights here are our own product choice. No vendor publishes theirs.

## 4. Codebase terrain

- `feature/boop/service`: `BoopScores` (call site), `BoopTerheles` (load units, band from forma), `BoopDayAssembler`
  → `BoopDay` (inputs), `BoopBriefService` (input hash, stored brief, Terhelés overlay on read), `BoopBriefMapper`,
  `RuleVerdicts` / `BoopPrompts` / `BoopVerdictWriter` (words).
- `feature/train` `RecoveryPeriodService.fuelDays` / `protectedDays`; `feature/biometrics/checkin` `CheckInService`.
- Contract `api/feature/boop/boop.yml`; the wire key stays `forma`.
- iOS: `BoopCore/Scores/DailyScores.swift`, `BoopCore/Morning/Brief.swift`, `Boop/Ma/ScoreDetailContent.swift`,
  `ScoreDetailPage.swift`, `Boop/Ritmus/Checkin/CheckinSummaryModel.swift`.
- Traps: ArchUnit layers; codemap regeneration; `regeneracioNightsNeeded = 14` mirrored in iOS (removed here); ports for
  cross-feature reads.

## 5. Approaches

| | What | Trade-off |
|---|---|---|
| A | Fix the formula, leave the pulse out | Same work, but the pulse could not come back by itself |
| **B (picked by the owner)** | A, plus the pulse whenever the watch was worn, plus the several-signals warning | None beyond A; without the watch it behaves like A |
| C | Direct connection to Huawei's server | Days of work, weeks of uncertain approval |

How a missing signal is handled (builder's choice, recommended): **drop it and let the others carry its weight**,
and say so on the screen. Rejected: a neutral stand-in value (today's hidden 70), and refusing a score (Bevel).

## 6. The calculation

New pure class `BoopRegeneracio` in `feature/boop/service`, called from `BoopScores`. It returns the score, its state,
the contributors and the warning. Result 0–100 or null. Thresholds stay: ≥70 good, 50–69 okay, <50 tired.

**70 is the reference point: "an ordinary good day".** Each base signal gives a sub-score where 70 is ordinary.

### 6.1 Base signals

| Key | Weight | Sub-score (clamped 0–100) | Present when |
|---|---|---|---|
| `alvas` | 45 | one night: `100 − 150·(1 − min(1, minutes / target))`, so 80 % of the target = 70. Value = 70 % *last night* + 30 % *the mean of the other known nights of the previous 6 days*; if only one side exists, that side | last night is known, or at least 2 of the previous 6 nights are |
| `pulzus` | 35 | `70 + 18·z`, `z = (baseline − today) / max(2, SD)`; baseline and SD over the previous 60 days | today's resting pulse exists and there are at least 7 earlier readings |
| `terheles` | 20 | `100 − 0.6·p`, `p` = yesterday's Terhelés % on the owner's own scale (§10), capped at 100 | yesterday has steps, active energy or a session |

- Only duration feeds `alvas`. Quality and deep sleep stay in the Alvás score, so the two rings stop being the same number.
- The 60-day pulse window lets the October–November readings serve as the baseline at once.
- `base = Σ(weight · sub) / Σ(weight)` over the present signals.
- **Short-night ceiling.** One very bad night must not read as "good" because the week was fine. With `r` = last night /
  target, `base` is at most 49 when `r ≤ 0.5`, rising in a straight line to 100 at `r = 0.75`. With an 8 h target: 4 h or
  less → at most 49 (tired), 4.5 h → 62, 5 h → 74, 6 h or more → no ceiling. What it takes away belongs to `alvas`.
- The existing `pulzus` metric moves to the same baseline and sub-score, so Boop's pulse sentence and the contributor
  row cannot disagree (today: 14 days, one reading is enough). Under 7 readings it has no score.

**Availability:** a score exists when `alvas` or `pulzus` is present. Yesterday's load or a check-in alone is not
enough to speak about recovery. On the owner's last 60 days this gives a score on **50 days instead of 20**.

### 6.2 Morning check-in: at most ±10 points (key `checkin`)

Only the morning slot (06:30) counts, and only when it is done; later slots never move the score. Each answered item is
mapped to −1…+1 around 5.5: rested (double weight) and energy upwards; soreness and stress reversed. Pain counts only
when it is „igen", as `−intensity / 10`. The weighted mean of the answered items × 10, rounded, is added to the base.
Unanswered items are left out. No check-in → no change, and the row says so.

### 6.3 Kímélő mód (key `kimelo`)

- Illness or stomach bug: the score is capped at 45.
- Any other kímélő reason (injury, travel, rest): capped at 65.
- The contributor's points are what the cap took away; when it took nothing the row still shows „nem változtatott".
- Uses the period including released days (`fuelDays`): deciding to train today does not end an illness. The Terhelés
  band keeps its own existing rule.

### 6.4 Contributor points

`points = round(normalised weight · (sub − 70))` for base signals; check-in and kímélő as above. **70 + all points =
the shown score**; the order is base, ceiling, check-in, kímélő cap, 0–100 clamp. A rounding or clamping remainder goes to the contributor with the largest absolute points. So the page can be read
as a sum.

### 6.5 States

| State | When | Ring |
|---|---|---|
| `ok` | a score, with last night or today's pulse in it | the score |
| `estimate` | a score, but neither last night nor today's pulse | the score, caption „Becslés, N adatból" |
| `nodata` | no score | „Nincs mai adat", and the page says what is missing (this fixes the „14/14" bug) |

The 14-night gate and the n/14 dots go away: one night is enough for a score, so a counter would promise something untrue.
Only the pulse still learns (7 readings), and its own row says so. `BoopBrief.state` keeps its four values for older
readers (null score → `learning`); the app reads the new block's state. The rule sentence and the pinned headline
„Még tanulom a ritmusod" become „Ma még nincs elég adatom", naming what is missing.

### 6.6 Several signals at once

A warning appears when the pulse is clearly high (`z ≤ −1.5`) **and** at least one of these is true: the check-in moved
the score by −5 or more, or last night was under 70 % of the target. Text: „Több jel egyszerre tér el a
szokásostól. Ma inkább vegyél vissza, és figyeld, hogyan érzed magad." It makes no medical claim, takes no
extra points (the signals already did) and sends no notification.

## 7. Contract and freshness

- `BoopBrief.regeneracio`, nullable, additive: `state`, `usedSignals`, `possibleSignals` (4), `warning` (nullable) and
  `contributors[] {key, label, points (nullable), detail, status: used | missing | learning}`. All four signals are
  always listed, `kimelo` only while active. `key=checkin` is agreed with the check-in summary card. The block's `state` is ok | estimate | nodata.
- `detail` is a short Hungarian fact, for example „Tegnap 6 ó 40 p, a heti átlagod 7 ó 5 p", „Ma még nem jött pulzus az
  órádról" or „Még tanulom a szokásosat (3/7 nap)".
- **Today:** the score, `state`, the block and the Terhelés band are recomputed on every read and laid over the stored
  brief, as Terhelés is now. So a late pulse shows at the next open without a model call. The input hash gets only
  the state word (good / okay / tired / none), ok or estimate, and the warning, so Boop's words refresh when the meaning
  changes. Completing a check-in already refreshes the words today, and that stays. The words must not quote the score
  number, because it can move under them.
- **Past days** are not recalculated on deploy. A past day that is read as stored keeps its old score, and its Terhelés
  band is derived from that stored score. If it is regenerated for a reason that exists today (an edited night, a manual
  regeneration), it is made with the new formula.
- No database change, no production data write, no new cost per use beyond the few extra word refreshes a day.

## 8. What he sees

Ma ring: same look. Caption is „Becslés, N adatból" on an estimate, otherwise as today.

Regeneráció page: header and ring unchanged, then (example numbers):

```
[ Alvás · 7 nap      ] [ Nyugalmi pulzus    ]
[ 6 ó 50 p           ] [ –                  ]
[ cél 8 ó            ] [ nincs mai adat     ]

(only when it applies)  Több jel egyszerre tér el …

Miből jött össze                    4 adatból 3
  Alvás               +4    Tegnap 6 ó 40 p, a heti átlagod 6 ó 50 p
  Nyugalmi pulzus      –    Ma még nem jött pulzus az órádról
  Tegnapi terhelés    +2    Közepes nap volt
  Reggeli kérdések    −4    Fáradtan ébredtél
  Kiindulás 70, ebből lett 72

Boop olvasata · idővonal · trendek (as today)
```

- The „Nyugalmi HRV" card and trend leave this page while there is no HRV data, because nothing supplies it. They return by
  themselves when readings exist. The Alvás · 7 nap card takes the card's place.
- No contributor is shown by colour alone; plus, minus and the sentence carry it. VoiceOver reads each row as one
  sentence. The rows stack at the largest text sizes.
- Empty: the „Miért nincs adat?" card plus the rows with their reasons. Loading, offline and error: as the page works now.
- An older server without the block: the page looks as it does today.
- The ⓘ text is rewritten to match.
- The check-in summary's „Amit most kiszámoltunk" row is renamed from „Forma" to „Regeneráció" and says
  „a reggeli bejelentkezésed +N pontot mozdított rajta" when the block is present.

## 9. Goals, non-goals, anti-goals

- **Goals:** the seven promises in §1; a score on most days; every point explained.
- **Non-goals:** HRV, respiratory rate and temperature in the formula (no source; the contributor list leaves room for
  them), Huawei server connection, calendar and body weight in the score, score history, notifications, changes to
  the Alvás score, capacity, or the Terhelés formula and band table, and the retired Rpg app.
- **Anti-goals:** a made-up value posing as a measurement; a number that changes without a visible reason; medical claims;
  recalculating past days; health values in code, docs, the tracker or Notion.

## 10. Coordination

- **Terhelés session** merges first (`feat/boop-terheles-szemelyes`, built, in its final checks on 2026-12-12). It owns
  `BoopTerheles`, its score, band and wire block, and gives yesterday's load through `BoopTerheles.yesterdayUnits` on
  the owner's own scale. This work starts from main after that merge and adds only a read of the same value as a
  percentage.
- Shared files (`BoopScores`, `BoopDay`, `BoopBriefService`, `BoopBriefMapper`, `boop.yml`) are edited by one session at a time.
- **Check-in session:** done and on main. Only the summary card's line above changes there.

## 11. Testing

- `BoopRegeneracioTest`: every row of §6, each signal missing in turn, the short-night ceiling, the sum rule of §6.4 over generated inputs, clamps, states.
- Assembler, brief service and hash ITs: late pulse and late check-in show without a new model call; past day untouched;
  a released kímélő day still caps. `ArchitectureTest`.
- iOS: ring states (no „14/14" any more), contributor rows, missing block, check-in summary line.
- After deploy: today's live brief has the block and its points add up to the score; checked without recording values.

## 12. Left to the builder

Exact short sentences in `detail`, the row visuals within the Kaja-minta kit (shown in a Simulator spike before the plan OK),
config property names for the weights, and the internal shape of the new `BoopDay` fields.
