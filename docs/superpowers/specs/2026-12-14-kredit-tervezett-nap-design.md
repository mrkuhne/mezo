# Credit for the planned day — design + plan (mezo-r36n9.480)

> Owner request 2026-12-14: „kézzel beírt alvásért nem kéne … inkább olyanokért kéne kapni, ha megcsinálod az előre
> eltervezett dolgokat az appban. rutin lánc, napi négy checking, megfelelő makró vagy kcal target, tervezett edzés
> logolás, mindegyik megcsinálása 1 nap, 80%-ban perfekt week.” Then: „fehérje is legyen benne”, and bedtime is not
> part of the evening chain (true since 2026-12-11, `mezo-r36n9.380`). Small change: spec + spike + plan in one OK.

## Intent

Credit is earned for **doing what the day planned**, never for the act of logging. Manual entry must never beat
automatic data (a hand-typed sleep earning more than a watch-measured one was the trigger).

## Rules

| Item (key) | Tenths | Done when |
|---|---|---|
| Morning chain (`chain-morning`) | 1 | every active habit of the morning chain is done that day |
| Evening chain (`chain-evening`) | 1 | the same for the evening chain (ends at „Wind-down”; bedtime is not in it) |
| Four check-ins (`checkins`) | 2 | the 06:30, 10:00, 14:00 and 20:00 slots all `done` for the day |
| Food in target (`food`) | 2 | judged day, kcal within ±10 % of target **and** protein ≥ target |
| Planned training (`training`) | 2 | every non-excused planned session (gym, sport, run) of the day done; no session planned → not part of the day |
| Perfect day (`perfect-day`) | 2 | every item that was part of the day is done |
| Perfect week (`perfect-week`) | 10 | Mon–Sun: perfect days ≥ ⌈0.8 × non-neutral days⌉ and at least 3 non-neutral days |

- **Part of the day:** a chain only if the user has one with an active habit; check-ins and food always; training only
  when planned. A reasoned skip removes that session. A **kímélő day is neutral**: nothing is paid, it is not a miss,
  and it leaves the week's denominator. A day with nothing logged for food is a normal day whose food item is not done.
- **When:** a night job at **04:20 Europe/Budapest** judges yesterday and the day before (late check-ins up to 7 days
  back are allowed, so the second pass catches a late fill-in); on Mondays it also judges last week. Every item has an
  idempotent ledger key `earn:<key>:<date>` (week: `earn:perfect-week:<monday>`), so a re-run pays nothing twice.
  **Nothing is ever taken back.**
- Per day at most 1.0 credit; the week bonus is on top (≈ 34 / month at the most).
- The per-log rules end: `CreditEarnListener`'s meal / workout / sport / sleep / check-in / journal earnings and the
  `mezo.credit.earn.*` table are removed; the old `earn:*` rows stay as history. `.471` (chain streak reward) is
  superseded and closed.

## What the owner sees (approved spike `spike/kredit-tervezett-nap`, screenshots in `assets/2026-12-14-kredit-tervezett-nap/`)

Keretem gets two sections under the balance:
- **„Ma ennyit gyűjthetsz”** — glass card: today's earned so far / 1,0, yesterday's earnings, one row per item of the
  day (drawn mark: filled = done, ring = open, dash = not part of today), its detail line („2 / 4 megvan”, „Felsőtest A
  · kész”, „éjjel dől el” for food), its amount; the perfect-day row last.
- **„A heted”** — seven day marks Mon–Sun (perfect / not perfect / neutral / today / ahead), „N tökéletes nap · még M
  kell a heti +1,0 kredithez”, and a line when a kímélő day was left out.
- Free's hero line becomes „A megtervezett napod hozza a kreditet.”
- Today's state is a **live preview** (computed on read); the credit itself arrives with the night job.

## Approaches

1. **Night judge + live preview on read (chosen).** One evaluator reads habit, check-in and season adherence for a
   day; the job pays, the overview shows the same evaluator's answer for today. One source of truth, reliable at day
   end, no new events in other features.
2. Instant per-item events (habit / check-in / training publish, credit listens). Rejected: habit has no events and is
   owned by `.380`; food and the perfect day can only be judged after the day anyway, so the feel would be split.
3. Client-side computation. Rejected: the server pays, so the server must judge.

## Prior art (researcher)

MacroFactor (adherence-neutral: reward being in a band, never shame an over day) — adopted for the food item.
Duolingo streak freeze — adopted as the neutral kímélő day; its loss-framed streak UI rejected. Apple HIG has only
Game Center achievement states (locked / in progress / completed) — used as the visual model for the day and week
marks. Bonuses paid at close, never clawed back. Sources: macrofactor.com/macrofactors-algorithms-and-core-philosophy,
blog.duolingo.com/how-duolingo-streak-builds-habit, developer.apple.com/design/human-interface-guidelines/game-center.

## Codebase terrain (investigator)

- Chains: `feature/habit/service/HabitStreakService` (`outcomes()` private; `streaks(userId, today)` public with a
  Monday-first `week` of done|missed|forgiven|skipped|ahead); `HabitJob` 00:10 materializes yesterday. No habit events.
- Check-ins: `check_in` rows per (user, date, slot_time) with `state`; slots 06:30/10:00/14:00/20:00; evening written by
  the day close.
- Food + training: `feature/season/service/AdherenceService.range(owner, from, to)` → `AdherenceDay` (`judged`,
  `excused`, `kcal`, `targetKcal`, `proteinG`, `targetProteinG`, `foodInBand` = kcal ±10 % only, `sessions`
  [kind, excused, done]). Protein is added in the credit evaluator, not in season.
- Credit already imports other features' repositories/events; the enforced rule is cycle-free slices (habit and season
  must not depend on credit). `UserFanOut` for per-user job isolation; `CreditLedgerService.lockedAccount` + idempotent
  keys.
- Trap: `feature/habit/**` is owned by the in-progress `.380`; this work only **reads** it. If the day's chain outcome
  is not reachable through `streaks()`, a read method is added there only after agreeing with `.380`'s session.

---

# Plan

**Kész, ha…**
- [ ] `DayRewardEvaluator` judges a day per the rules table; tests: each item done / not done, no chain, no planned
      session, reasoned skip, kímélő neutral, food: kcal in band + protein short = not done, nothing logged = not done.
- [ ] `DayRewardJob` 04:20 pays yesterday + the day before once; Monday pays the week once; re-run pays nothing;
      nothing is taken back. Old per-log earning removed; `CreditEarnIT` replaced.
- [ ] Overview carries today's preview + yesterday's earning + the week (contract in `api/feature/credit/credit.yml`,
      iOS contract synced, `check-ios-contract` green).
- [ ] Keretem shows the two sections as in the spike, on live data; empty / loading / offline states; largest Dynamic
      Type and VoiceOver labels on the rows and the week marks; smallest iPhone width.
- [ ] Gates: credit ITs + `ArchitectureTest` (testcontainers); BoopKit + Boop `xcodebuild test`; codemap; lint-docs.
- [ ] Docs: `credit.md` §3, `boop-ios.md`, handbook „Miért kapsz kreditet”, `_kiadasok.json`, Notion once.
- [ ] Shipped: merged, deploy green, the first night's `earn:*` rows visible in prod for yesterday, app on the phone.

**Steps** (each a commit; one merge at the end)
1. Backend evaluator + tests (RED → GREEN): `feature/credit/service/reward/DayRewardEvaluator` (+ `DayItem`,
   `DayVerdict`, `WeekVerdict`), reading `HabitStreakService`, `CheckInRepository`, `AdherenceService`.
2. Job + ledger keys + removal of the per-log listener and its properties (new `mezo.credit.reward.*` tenths).
3. Overview contract + mapper (`CreditOverviewService`), `sync-openapi.sh`, contract check.
4. iOS: `CreditOverview` model fields, `KeretemNap` on live data (from the spike), Free hero line, tests for the label
   builders.
5. Final review (most capable model), fixes, docs, merge, deploy, phone install, prod check next morning.

**Amire most adsz engedélyt**
- Merge to main, deploy the server, install the app on the phone.
- Shared files: `api/feature/credit/credit.yml` (+ the merged `api/openapi.yml`), iOS contract copy.
- Reading the Szokások data owned by the in-progress Szokások work (no edit; if an edit is needed, agreed with that
  session first).
- No production data change by hand: the new credit rows are written by the night job itself.
