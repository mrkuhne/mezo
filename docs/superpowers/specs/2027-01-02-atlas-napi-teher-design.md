# Atlas — the fourth ring on Ma: the day's load against what he can carry

> Issue `mezo-r36n9.643` (epic `mezo-r36n9`). Owner request and OK 1 on 2027-01-02. Decision number: `#TBD` (taken at
> the merge). The working name of the ring in this document is **the day-load ring**; its visible one-word name is
> chosen by the owner on the spike stills („Hajtás” · „Zsúfoltság” · „Nyomás”).

## 1. Intent and the why

The owner wants to see in the morning, at a glance, whether today fits: how much the day (calendar + training) asks
of him, mentally, socially and physically, against what his body can carry today (sleep, pulse, recovery). When it does
not fit, Atlas says what to move, shorten or protect, early enough to act. His words: „mennyire terhelt mentálisan és
fizikailag a mai nap a naptár alapján”, „ez kb egy prediction lesz az adott napra, hogy mennyire fogjuk tudni lehozni
és ezáltal tudunk appban javaslatokat tenni”, „pimpeljük fel - szerintem ez nagyon fancy kis okos AI feature lenne”,
„fontos, hogy egyedi grafikákat találjunk ki”.

The engine exists: B7 „Napi kapacitás” (`mezo-r36n9.17`, K1–K4, live since 2026-11-27, `docs/features/capacity.md`).
Its phone UI was hidden with the old look (`HiddenAreas.swift` `.kapacitas`). Production on 2027-01-02: 719 calendar
events, 652 model scores, 31 proposals with **0 accepted** and **0 event labels**. The owner: „nem láttam őket, azért
nem reagáltam a javaslatokra, lehet hogy jók”. So the proposal content stays; the fault was that nothing was visible.

## 2. Goals, non-goals, anti-goals

**Goals**
1. A fourth ring on Ma, a sibling of Terhelés · Regeneráció · Alvás, showing day demand ÷ today's capacity.
2. Its own page in Atlas · Porcelán, led by one custom graphic of the day that reads without a legend.
3. Head · company · body shown separately (the three axes the model already scores per event).
4. **Protected time**: sleep with wind-down and wake buffers, meals, training, breaks. Derived from the Rutin, never
   touched by a proposal, and a calendar event that runs into it is flagged.
5. Atlas's proposals in front (at most two), one tap to accept, undo after.
6. A learning loop he can feed in two places (the page, the evening close): per-event labels with a **per-occurrence
   history**, so recurring events and kinds of events get a personal effect, shown on a „Mi tölt, mi merít” page.
7. A week page: each day's load against capacity, past moves and how they turned out.

**Non-goals**: writing to the calendar (#68 stands: a meeting move is a to-do) · a task list or an auto-scheduler (the
Motion-like planner, approach C) · a new notification policy (the two-a-day cap stands) · any change to the Terhelés
(training load) or Regeneráció maths (#225) · the on-device Apple model (no Hungarian) · the Watch.

**Anti-goals** (a failure even if it works): a silent change of his day · false precision („67 % mentálisan”) · alarm
red and failure wording · nagging, streaks, badges or a countdown for the reflection · a second card surface on Ma ·
the same curve twice (Ma's „A nap menete” already draws the day's course).

## 3. Constraints

- `docs/IZLES.md` and `.claude/skills/atepites/kanon.md` bind every visible part. In particular: the rings stand bare in
  the landscape with no sentence under them (#354); a ring's name is one word (2027-01-02); one hue per graphic,
  shades light to dark inside it (#337, „több szín egy grafikonon” is rejected); no wide chart card on top of a
  subpage; waiting places show `have / need` and never a countdown (#318); card head pattern #341/#354; every tap has
  a haptic (#343); no emoji, no „Mezo”.
- The new page is a sibling of the three score pages: it follows the `PScoreDetailPage` skeleton (hero in the
  landscape, wells, Atlas's reading, info sheet, „Beszéljük meg”).
- Numbers are pure and deterministic; the model only labels events and words sentences (`DigitGuard`). No model call
  on a request thread. Capacity reads other features only through `capacity/port/*`.
- Contract first (`api/feature/boop/boop.yml`, `api/feature/capacity/capacity.yml`), then `ios/scripts/sync-openapi.sh`.
- Accepted changes go to the `day_adjustment` ledger, never into the plan (#67); a moved session only onto an empty
  day of the same week (#71); all calendar fields may go to the model (#69).
- iPhone 17 Pro Max only, default and largest text size; always dark.
- Three other running sessions edit `ios/Boop/Porcelan/Ma/PMaPage.swift`: keep the Ma diff to the ring row, fetch and
  rebase right before each merge.
- A hidden area is rebuilt, never un-hidden: the old `ios/Boop/Kapacitas/*` and `Nap/DayCapacity.swift` are the
  inventory, and are deleted once every function below is reachable in the new screens.

## 4. Approaches

| | What | Cost | Verdict |
|---|---|---|---|
| A „Csak visszahozzuk” | ring + page from what the engine sends today | 2–3 days | less than he asked for: no protected time, no learning, no week |
| **B „Teher és védett idő”** | this document | about six working days, three mergeable steps | **picked** (owner, 2027-01-02: „A B teljes listával”, plus the richer evening reflection) |
| C „Atlas megtervezi a napod” | Atlas lays out the day's tasks on the good hours | 2–3 weeks, needs a task list that does not exist, overlaps the Rutin | later, on top of B, if he misses it |

## 5. Prior art (researcher, 2027-01-02)

Adopted:
- **One personal unit for demand and capacity, capacity set each morning, user-correctable** — Visible's pace points
  (https://help.makevisible.com/en/articles/11626793-how-to-manage-your-pacepoints-budget). The engine already works
  this way (units, personal base).
- **Protected off-duty time and light pre/post-sleep periods** — what NASA actually did after Skylab 4
  (https://www.nasa.gov/history/the-real-story-of-the-skylab-4-strike-in-space/). „Red Bars” was not found as a NASA
  term (in the ISS timeline viewer the red bar is the „now” marker,
  https://techbriefs.com/component/content/article/ntb/tech-briefs/software/10913), so the app says „védett idő”.
- **Separate mental / physical / time-pressure axes** — NASA-TLX (https://en.wikipedia.org/wiki/NASA-TLX); the model's
  guesses are not TLX ratings, the evening reflection is the closer relative.
- **A surcharge for back-to-back chains, credit for short breaks** — Microsoft's small EEG study
  (https://www.microsoft.com/en-us/worklab/work-trend-index/brain-research); the size of the surcharge is our own
  heuristic and stays configurable.
- **Warn, then one-tap move** — Sunsama's planning guardrail (https://help.sunsama.com/docs/user-settings).
- **Social cost arrives 2–3 hours late, for introverts and extraverts alike** — Leikas 2017
  (https://www.psypost.org/study-sociable-makes-tired-even-youre-extraverted/): the reflection asks in the evening,
  not right after the event.

Rejected:
- **Silent auto-rescheduling** (Motion's main complaint, https://morgen.so/blog-posts/motion-vs-reclaim).
- **The 90-minute law**: solid in sleep, mixed awake (https://en.wikipedia.org/wiki/Basic_rest%E2%80%93activity_cycle).
  Breaks are suggested after a long gapless chain (the existing 90-minute block setting), as an adjustable default.
- **Presenting HRV as mental load**, and a composite readiness formula sold as validated
  (https://www.degruyterbrill.com/document/doi/10.1515/teb-2025-0001/html?lang=en).
- **The on-device Apple model**: Hungarian is not among its languages; scoring stays on the server.
- **The plain battery bar and three more stacked rings** as the page's graphic: already clichés.

The „energy audit” (chargers vs. leakers) has no measured basis; it is kept as self-observation, which is what the
label history is.

## 6. Codebase terrain (investigator, 2027-01-02)

- **Engine (keep):** `backend/.../feature/capacity/` — `EventScoringService` + `EventScoringRunner` (async, cheap
  model, single-flight, cache by input hash), `RuleEventScore`, `DemandCalculator`, `CapacityCalculator`, `Verdicts`,
  `ProposalGenerator` / `ProposalService`, `DayAdjustmentService` (ledger), `LiveReplanListener`,
  `CapacityLearningService`, `EventFeedbackService`. Tables `calendar_event`, `calendar_event_score`,
  `capacity_event_feedback` (latest label per event key), `capacity_proposal`, `capacity_pattern`, `day_adjustment`.
- **Wire today:** the brief's nullable `capacity` (`api/feature/boop/boop.yml`): `verdict`, `reason`, `ratio`,
  `tanulo`, `labelledDays`, `calendarKnown`, `demand[]` (label, start, kind, level, eventKey, effect), `factors[]`.
  `api/feature/capacity/capacity.yml`: event feedback, week, proposals accept / decline / regenerate, season.
  Missing on the wire: day totals per axis, the per-event axis scores and end time, protected blocks, clashes.
- **Ma rings:** `ios/Boop/Porcelan/Ma/PMaPage.swift` (`readings`, `scoreTile`, `scoreButton`),
  `BoopCore/Scores/DailyScores.swift` (`ScoreKind`, `ScoreRing`, `dailyScores(brief)`), `BoopDesign/Porcelan/PCData.swift`
  (`PCDial`), `PCWoven.swift`; detail `ShellPage.score(kind)` → `Porcelan/Ma/PScoreDetailPage.swift`,
  `PScoreInfoSheet.swift`. A new `ScoreKind` case touches every exhaustive switch over it.
- **Phone side of capacity (reuse the non-visual part):** `BoopCore/Kapacitas/` (`KapacitasClient`, `KapacitasStore`,
  `KapacitasLogic`, `KapacitasOutbox`, `KapacitasReloadGate`, `KapacitasWire`).
- **Old screens (inventory, then delete):** `ios/Boop/Kapacitas/{AtrendezesPage,KapProposalList,ProposalCard,
  MindenHatasaPage,WeekStrip}.swift`, `ios/Boop/Nap/DayCapacity.swift`.
- **Evening close:** the step-by-step full-screen flow (IZLES, 2026-12-21): `ios/Boop/Ritmus/EsteFlow.swift`,
  `Porcelan/Ritmus/PEsteFace.swift` (`PEsteRatePage`). It already stores a whole-day rating, „A nap mérlege” 1–10
  (`PUT /api/day-close/{date}`; `day_close.day_rating` keeps it as 1–5), and `CapacityDayService` builds the personal
  base from the days rated 4 or 5. It says how *good* the day was, not how heavy. The reflection adds no second
  day-level rating.
- **Traps:** the first ring „Terhelés” is training load only (`BoopTerheles`), a different thing with a similar name ·
  scoring is async, the first read of a day shows rule scores (tests need Awaitility) · days are in the owner's zone,
  midnight-crossing events are clipped · un-hiding `.kapacitas` would also re-open old-look doors: check every
  `isHidden` caller · `capacity.md` §2 describes the old Ma card as live, which it is not.

## 7. What he sees (the agreed content list, owner 2027-01-02)

**Ma:** the fourth ring in the row, same size as its siblings, no sentence under it, no new card. Atlas's existing
message mentions a tight or too-full day.

**The ring's page:**

| Part | Place | What it gives |
|---|---|---|
| The day's graphic + one sentence with the verdict | **hero** | the hours, the events by weight, protected time, where it is too much |
| Fej · Társaság · Test | in front | three equal small gauges, one kind of measure |
| Atlas's proposals | in front | at most two; „Rendben” / „Most nem”; undo after accepting |
| The two heaviest events and the one that feeds most | in front | a tap opens the drawer: merít · semleges · feltölt |
| „Beszéljük meg” | in front, at the bottom | as on the sibling pages |
| What he has today (capacity factors) | behind the info button | sleep, pulse, yesterday's load, fuel, morning check-in |
| Every event of the day | behind a door | the full list, same drawer |
| Every effect of one proposal | behind a door | what changes, what it touches, why |
| A heted | own page | each day's load against capacity, past moves and how they turned out, „Kérek más javaslatot” |
| Mi tölt, mi merít | own page | what Atlas learned from his labels; a waiting tile with the real count until there is enough |
| Védett idők | behind a door | where they come from (the Rutin) and what Atlas protects |

**Evening close**, one new step, every level optional and skippable without a word about it:
1. the whole day stays the existing „A nap mérlege” (required to close the day, as today); no second day-level
   rating is added (builder's call after the check: a separate „how heavy” tap would be a near-duplicate, the axis
   rows carry that);
2. one row per axis — könnyebb · ahogy vártam · nehezebb;
3. the day's events as cards with three buttons — merített · semleges · feltöltött. In front only the three to five
   heaviest and the ones Atlas is unsure about (low confidence, or a recurring event with no stable answer yet); the
   rest behind „mind”.

**Dropped** (owner agreed): „Ha mindet jóváhagyod” · the separate „Ebből tanulok” block (it becomes the Mi tölt, mi
merít page) · an exact percentage per axis · a trends carousel (A heted shows the same).

**One fact, one place:** the number lives in the ring, the verdict word in the sentence; the page's graphic shows
weight and protected time, not the energy curve Ma already has.

**States:** learning (the ring and the page mark the value as an estimate and show `have / need` labelled days) ·
no calendar access (the body's signals only, said in one sentence, with the way to allow it) · no data yet (the ring
waits in its place) · failed load · offline (the cached day shows at once) · a past day (read-only).

## 8. The rules

**The ring.** `percent = round(100 × demand ÷ capacity)`; above 100 the ring is full, wears the existing „over” mark
and shows the real number (as Terhelés does). It is a limit, so it moves toward red as it fills. The verdict word comes from the existing
thresholds (`laza` < 0.6 ≤ `rendben` < 0.9 ≤ `szoros` ≤ 1.0 < `tulSok`).

**Axes.** Day total per axis = the duration-weighted sum of that axis over the day's events (training counts on the
body axis), with the same clipping to the day's hours the demand sum uses. Each axis is sent as units and as a band
(`kicsi · kozepes · nagy`) against his own median day on that axis; until 14 full-signal days exist, against the
default.

**Protected time** (all sizes are configurable defaults, our heuristic):
- sleep: tonight's bedtime target to the wake time, plus 60 minutes of wind-down before and 30 minutes after waking;
- meals: the day plan's meal windows, at least 30 minutes each;
- training: the effective planned session (ledger applied);
- a break: after a gapless chain of at least `sequence-block-min` (90) minutes, 15 minutes.
A **clash** is a busy calendar event that covers at least 10 minutes of a sleep, meal or training block (the training
event itself is not a clash). A clash adds a reason line and a calendar to-do proposal („tedd át” / „rövidítsd”) on any
day, whatever the verdict, inside the existing five-a-week cap; on the page clash proposals come first. No proposal
may move, shorten or skip into a protected block.

**The hard thing on the good hour.** When the day's heaviest head-axis event falls on the lowest third of the day's
energy curve and a free hour exists in the top third, the reason line says so; on a `szoros` or `tulSok` day a
calendar to-do also proposes the swap.

**Reflection and learning** (deterministic):
- Every label is stored per occurrence (event key + date + source `page | evening`). Training has no event key and
  gets no card.
- **Per event key:** the series' effective label is the recency-weighted majority of its occurrence votes (half-life
  8 occurrences, a tie goes to the latest). One vote is already a majority, so a first label acts at once and fully,
  as today (`applyFeedback` keeps its meaning: it reads the effective label instead of the last one).
- **Per kind:** events are grouped by the model's `kind` and a size bucket (alone · 2–4 · 5+ people); with at least 5
  votes over at least 3 different events, the group's majority is the prior for a never-labelled event. It is applied
  at strength `n ÷ (n + 3)` between the model's score and what the label would give.
- **Axis reflection** (lighter / as expected / heavier): after at least 7 answered days, that axis' personal factor
  moves by at most 5 % a week toward what he reports, inside 0.7–1.3. The factor scales the axis' share of demand
  everywhere (ring, verdict, proposals) and the personal base is recomputed with the same factors.
- **Ask-again rule:** a recurring event with a stable answer (the last 3 agree) is shown in the evening step only on
  every fifth occurrence, or on a day where he answered „nehezebb” on any axis.
- **Mi tölt, mi merít** lists a thing only from 3 reflections up, as „x alkalomból y” in whole words; below that the
  waiting tile shows the count.

## 9. Steps (each merges, deploys and installs on its own)

1. **The ring and its page.** Wire: the brief's `capacity` gains `percent`, `axes`, and per demand item `end`,
   `mental`, `social`, `physical`, `restores`, `confidence`. Phone: the fourth ring; the page with the hero graphic,
   axes, the heaviest / feeding events with the label drawer, the info sheet, every-event door, all states. Old
   `DayCapacity` functions reachable.
2. **Protected time and proposals.** Wire: `protected[]`, `clashes[]`, the peak-hour hint; proposals from clashes.
   Phone: protected blocks on the graphic, the proposal cards in front, „minden hatása”, A heted, Védett idők. The old
   `ios/Boop/Kapacitas/*` screens are deleted after parity; `.kapacitas` stops being a hidden area.
3. **Reflection and learning.** Server: `capacity_event_reflection` and the axis reflection on the day close, the
   learner, the ask-again rule, `GET /api/capacity/effects`. Phone: the evening step, Mi tölt, mi merít.

## 10. Left to the builder

- The hero graphic (three candidates are spiked: „Pálya” — the day as a 24-hour orbit around the ring, events as arcs
  whose thickness is their weight, protected time as porcelain segments; „Apály” — the capacity waterline with the
  events as stones on the bed; „Fonat” — three strands through the hours) and the ring's hue: decided at the look OK.
- Whether a past day's ring reads the stored brief or a recomputation; table and endpoint shapes; where the old
  screens' code is reused; the exact wording of every sentence (whole Hungarian sentences, no signs in them).
- Tests first for every rule in §8 (pure calculators + focused ITs), `BoopCoreTests` for the ring model and states.
