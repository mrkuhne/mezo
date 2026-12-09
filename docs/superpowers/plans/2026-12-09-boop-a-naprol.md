# Boop a napról — plan (`mezo-r36n9.327`)

- **Spec:** `docs/superpowers/specs/2026-12-09-boop-ai-megjelenes-design.md` §5.3 (revised by decision #217).
- **Spike:** `spike/boop-a-naprol` (`-preview shell -spikeTegnap a`), screenshots
  `docs/superpowers/research/boop-standalone/b8-tegnap-spike/`. **Owner pick: variant A** (the row inside the Boop
  card), decision #218. The sheet and the Napló card as in the spike.
- **Branch:** `feat/boop-a-naprol` (cut from main, already carries #217 and the spec revision).

## What the owner gets

Every morning, at the bottom of Boop's card on Ma: „Boop a tegnapodról” with the first words of the text. A tap
opens a sheet: the day's highlights as coloured chips, „Ami jól ment”, „Ma erre figyelj”, and „Kérdezem Boopot
róla” at the bottom (opens the chat). In Napló, every past day starts with a „Boop a napról” card carrying the same
text („Másnapra” for the second part). No score anywhere. The evening close keeps its one sentence.

## Facts this plan rests on (checked 2026-12-09)

- `GET /api/me/day/{date}/evaluation` (`getDayEvaluation`, `api/feature/me-week/me-week.yml:75`) returns
  `narrative[]` (2 paragraphs: what went well, the one thing for today), `highlights[{kind: key|pattern|win, label}]`
  (3 on average), `state`, plus the score fields we do not show. Prose exists only for a past, scored day.
- `DayReviewWarmupJob` pre-generates it nightly at 02:30 (`catch-up-days: 3`); 26 of the last 30 days have one.
- **19 of 26 stored texts mention points** („pont”), and the score is cut from the app (#213). The prompt must change.
- The app does not call the endpoint yet; it is not in the generator filter. The live Napló past day is
  `NaploPage` (the week strip switches the tab); `NaploDayDetail` is the older sheet.

## Steps (each a commit; one merge at the end)

### 1. Server: a prose that fits the app (`backend/.../companion/service/DayReviewService.java`)
- Prompt: the narrative never mentions points, scores or the correction („pont”, „pontszám”, „alappont”, „levontam”);
  numbers about the day itself (grams, hours, minutes) stay. First paragraph = what went well, second = the one thing
  for today, each 1–3 short sentences. Bump `PROMPT_VERSION` to `v3-boop`, so cached texts regenerate once on read
  (the nightly warm-up refreshes the last three days).
- Highlights: 2–4 short everyday labels, never a number of points.
- Test first: the existing `DayReviewService` unit/IT tests updated (prompt version, the no-points rule asserted on
  the prompt text); focused ITs + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`.

### 2. App data: `BoopCore/Napertekeles/` (new folder, avoids other work's files)
- `DayReviewWire` (lenient: `date`, `state`, `narrative`, `highlights`; unknown fields ignored) and `DayReviewClient`
  over `RawJSONClient` (`getDayEvaluation`), the Pénz client pattern. No generator-filter edit.
- `DayReviewStore` (`@Observable`): `review(for date:)` — cached first (`ServerCache` key `naperteke/<date>`),
  fresh behind; only `state == scored` with a non-empty narrative counts; anything else → nil (nothing drawn).
- Pure builders, unit-tested: the two parts (1 paragraph → one part titled „A napod”), the row preview (first
  sentence of the first paragraph, one line), the chip colour per kind (win → better, key → terhelés, pattern →
  neutral), a defensive filter that drops a highlight containing „pont”.
- A `PreviewTransport` answer with invented text for `-preview shell`.

### 3. App screens
- `VKBoopMessageCard` (`BoopDesign/Vilagos/VKBoop.swift`) gains an optional bottom row (title, preview, action),
  drawn as in spike A: a thin rule, the small orb, two lines, a chevron; the card's main tap still opens the chat.
  Without the row the card is unchanged.
- `MaPage`: the row only on today's view (not on a past day picked from the calendar), for yesterday's date, and
  only when the store has a text. Tap → the sheet (`NapErtekelesSheet`, spike's `TegnapSheet` made real; eyebrow
  „Tegnap · <date>”; „Kérdezem Boopot róla” closes it and opens the chat).
- `NaploPage` (past day) and `NaploDayDetail`: the „Boop a napról” card on top when a text exists.
- Remove the spike file and its switches; nothing of the spike ships.

### 4. Docs and tracker
- `docs/features/boop-ios.md` (Ma and Napló sections, a dated note), the companion feature doc line on the prompt
  change, the feature-index row, `docs/CODEMAP.md` regenerated; handbook: `02-ma` (Boop card) and `03-naplo`
  (past day) pages updated and a new `10-ai/boop-a-naprol.md`; `_kiadasok.json` row with the merge sha;
  `_funkciok.json` (day evaluation → in the app); decision #218 in both logs.

### 5. Ship
- Gates → `git pull --rebase` → local `--no-ff` merge → push main → `deploy` green and the pod on the new version →
  production check: yesterday's text regenerated without the word „pont” (count only) → install on the phone →
  walk it: Ma row, sheet, chat button, Napló past day, airplane mode (cached text still shows).
- Notion sync once, beads backup, close the issue, delete the simulator.

## Kész, ha…

- [ ] **UX bar:** largest Dynamic Type — the row, the sheet and the Napló card wrap, nothing cut; VoiceOver: the row
      reads „Boop a tegnapodról” with a hint, the sheet's parts read in order, chips read as a list; reduced motion:
      no animation added; smallest iPhone width (SE) checked in the simulator.
- [ ] **States:** no text yet / thin day / failed fetch → no row, no card, no placeholder; offline → the cached text
      shows; loading → nothing jumps (the row appears without moving the card's main text).
- [ ] **What the owner sees** matches spike A, sheet and Napló card; never emoji, never „Mezo”, no score, no
      „pont” in any shown text (prompt + defensive filter).
- [ ] **Parity:** the Boop card still opens the chat from its main area; Ma's other cards, the past-day picker and
      Napló's other blocks unchanged; the evening close unchanged.
- [ ] **Gates:** backend focused ITs + `ArchitectureTest` (Testcontainers); `xcodebuild test` BoopKit + Boop green
      (new builder tests included); `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors and no new
      stale finding from this change.
- [ ] **Docs:** boop-ios.md, companion doc, feature index, handbook pages, release row, functions row.
- [ ] **Shipped:** merged to main, `deploy` green for that commit, pod on the release version; production shows
      the regenerated prose for yesterday without „pont” (count query); app installed on the phone and walked.

## Amire most adsz engedélyt

- Merge to main and push.
- **Server deploy** (the evaluation text's wording changes; nothing else on the server).
- **Production data:** none written by hand. The new wording makes the server rewrite its own stored evaluation
  texts (`day_review`) once, automatically, on the next read and in the nightly run — they are generated text, not
  your entries; the old wording is not kept. Rollback = redeploy the previous version (the texts regenerate in the
  old wording on the next read).
- **Install on your phone** (unlock it when I say; if it is locked, everything else is finished first and the
  install is the one thing left).
- Notion sync and the tracker backup.
- Cost: one extra cheap AI write per day at most (the regenerated text), within the current budget.
