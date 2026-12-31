# A heted — megfigyelés részletes oldala: build plan (mezo-r36n9.599)

Short plan, approved together with the look (one screen = one OK). Look: branch `feat/atlas-megfigyeles-oldal`,
`PAHetedObservationPage`, preview states p1–p6. The page is kept code; only its data is sample data.

## What is true today (read-only check, 2026-12-31)

- 45 open patterns: 29 have a day-by-day test (0–6 of the 8 days needed), 15 were read from his entries by the model and
  have no test, 1 is statistical. So on day one most pages are p2 or p4; p1 is rare on an open question, because a
  strong result moves the pattern out of the questions on its own.
- `GET /api/companion/pattern/pair/{pairKey}` serves aligned days for tested patterns only (404 without a test plan).
- An „Igaz" turns any pattern into a knowledge fact (`PatternService`), read by the chat, the weekly suggestions and
  the reviews. The page says exactly that, one fixed sentence in the app; no per-pattern promise. Hits and misses are nightly re-tests, not days: never shown as days.

## Steps

1. **Server read** — `GET /api/companion/pattern/{id}/observation` (contract first, `api/feature/companion`), new
   `PatternObservationService`, no table, no write, no model call:
   - `days[]` date, cause kind, effect kind, supports: the two series of the test plan split at their own median inside
     the plan's window, shifted by its lag, in the plan's expected direction; days with one side missing go to `missing`.
   - `need` = the plan's `minN`; `strong` = the gate's live, strong result in the expected direction (`PatternGate`,
     the evaluator's own rule, not a second one).
   - `examples[]` up to three supporting and two counter days, newest first, with the plain value of each side.
   - no test plan → `notes[]`: the evidence references resolved to dated records of this user; an unresolvable one is
     left out, no evidence at all → the bare page.
   - `since` = first seen; `trend` = the share of supporting days in the later half against the earlier half, only from
     twice `need`.
   - `reasoning`, `alternative` from the stored critique; `method[]` fixed sentences filled from the plan.
2. **App** — `AHetedClient.observation(id:)`, lenient decode into `AHetedObservation`, `ServerCache` first and refresh
   behind it, retry on failure, offline shows the cached page with the answers off.
3. **Gates and shipping** — list below.

## Kész, ha…

- [ ] Server: focused ITs (tested, too few days, constant series, lag 1, missing sides, no test plan, another user's id
      → 404, rejected pattern) and `ArchitectureTest` green
- [ ] Numbers on the dial, in the grid, in the bars and in VoiceOver come from the same days (unit test)
- [ ] p1–p6 with real data shapes, cached first, offline and failed states; smallest iPhone at the largest text size
- [ ] Three of his real patterns checked by hand against the database: day by day the same
- [ ] Answer from the page: stamp, deck steps, page closes; undo; swipe-back
- [ ] BoopKit and Boop tests, `lint-ios-haptics`, `gen-codemap`, `lint-docs` 0 errors
- [ ] `docs/features/boop-ios.md`, the companion feature doc, feature index, roadmap + milestone, decision `#TBD`
- [ ] Merged, `deploy` green and the version live, installed on the phone, walked through

## Amire most adsz engedélyt

Merge to main · server deploy · phone install (the phone has to be unlocked). No production data change, no migration,
no new spending, no model call.
