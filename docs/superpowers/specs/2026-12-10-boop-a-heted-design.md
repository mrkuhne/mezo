# Boop — „A heted”, the weekly page (design)

- **Date:** 2026-12-10 · **Issue:** `mezo-r36n9.320` (epic `mezo-r36n9`, slice B8, build order #3)
- **Status:** draft — brainstorm answers from the owner 2026-12-09/10; spike and owner OK pending
- **Parent spec:** [`2026-12-09-boop-ai-megjelenes-design.md`](2026-12-09-boop-ai-megjelenes-design.md) §5.1, §5.4
  (owner-approved, decisions #210–#218). This document only settles what §9 left to the builder plus the owner's
  two answers below; it does not re-open the parent.

## 1. Intent and why

Everything that asks for the owner's judgement — new patterns, facts Boop learned — arrives in **one weekly moment**
instead of a daily card, an inbox or a badge (parent §2). The server already writes the week's story, its lessons,
patterns and fact candidates; none of it reaches the phone today. „A heted” is the one place where it does, on
Mondays, without nagging.

## 2. Goals, non-goals, anti-goals

**Goals**
- A Monday card on Ma (replacing the „Heti tanulás” card) opening the page **A heted** with the seven sections of
  parent §5.4, each drawn only when it has something.
- He can judge a pattern (Igaz · Figyeljük tovább · Nem rólam szól, evidence one tap down) and a fact candidate
  (Igen · Nem · Pontosítom) in place.
- Earlier weeks pageable from the page head; the page reachable all week from Napló.

**Non-goals** — the fact list and its fixes (that is „Mit tud rólam Boop”, `.319`), a pattern detail page, the old
„Boop észrevette” swipe card, the Energia „Minták” tab, predictions, the memoir prompt wording (`.324`).

**Anti-goals** — a counter or badge of open items; a card that stays until every question is answered; a bare list
page; a carousel inside a card; a notification of its own; any 0–100 score.

## 3. Owner answers (brainstorm, verbatim gist)

1. **When the Monday card goes:** a **„Kész a hetem”** button at the bottom of the page (owner 2026-12-09: „kész a
   hetem gomb szerintem is”). Opening and closing the page does not dismiss it; unanswered patterns and facts do not
   block it — they wait for next week. Without the tap the card stays until Sunday night.
2. **Where the page lives after the card is gone:** a **permanent row at the top of Napló** — „A heted · dec. 1–7.”,
   opening the latest week (owner 2026-12-10: „mehet oda”).

## 4. Constraints

- Live shell Ma · Napló · Edzés · Test, the Világos kit (`VK*`, both looks — dark and light), the owner's page rules:
  hero, cards, a small graphic of the week's shape; never a bare list; a carousel never inside a card; never emoji,
  never „Mezo”; UX bar of playbook §9 (largest Dynamic Type, VoiceOver, reduced motion, smallest width, cached
  content instantly, nothing heavy at launch).
- No personal health values in docs, fixtures or Notion; previews use real-looking invented text.
- Hot spots shared with sibling sessions: `MaPage.swift` (only this slice), `RootView.swift`, `PreviewTransport.swift`
  (one additive line each; the second to merge rebases). The fact/candidate client is `.319`'s `TudasClient`
  (`ios/BoopKit/Sources/BoopCore/Tudas/`) — this slice builds its own store on it and writes no second client.

## 5. What the data is (measured on production, read-only, 2026-12-09)

| Section | Server source | When it appears | Length today |
|---|---|---|---|
| A hónapod | `period_summary` (granularity `month`), **no endpoint yet** | 1st of the month 03:50 | ~780 chars |
| A hét története | memoir `GET /api/proactive/memoir/archive` (title + body, paragraphs by `\n\n`) | Sunday 19:00 for the week ending then | title ~20, body 640–990 |
| Mi ment jól, mi a tanulság | weekly review `GET /api/proactive/weekly-review/{monday}` → `wentWell`, `watchOut` | Monday 06:50 (server zone) for the just-finished week; 404 = none | 60–100 / 95–115 |
| Új minták | `GET /api/companion/pattern` status `proposed` (+ `monitoring` with no user reply) | nightly 02:40 / 03:40 | title ~40, mechanism ~125–200 |
| Ezt tanultam rólad | `TudasClient.candidates()` (pending; sources chat, weekly_review, merge) | weekly review Monday + chat | 65–150 |
| Megtartott minták | `GET /api/companion/pattern` status `confirmed` + `monitoring` | — | 30–40 confirmed |
| Heti tanulás | existing `TestadatokStore` (card, history, explanation) | Monday | — |

Backlog today: ~18 proposed patterns and ~16 undecided candidates since October — the caps matter from the first
Monday. The weekly review's own `summary` and the weekly `period_summary` overlap the memoir and are **not shown**.

## 6. Approaches

| Approach | What | Trade-off |
|---|---|---|
| **A. The phone assembles the week (chosen)** | The app reads the existing endpoints, ranks and caps patterns and candidates with pure Swift functions, remembers „Kész a hetem” per week on the phone. One small new server read for the monthly summary. | Smallest server change, quick deploy. A reinstall may show the current week's card once more. |
| B. One server week bundle | A new server endpoint returns the whole week ranked, with a server-side done flag. | More server work and a slower round; only pays off across several devices. |
| C. App only, no monthly section | No backend at all. | Drops a section the parent spec approved. Rejected. |

Owner handed the how; the builder picked A and said so (2026-12-10).

## 7. Design

### 7.1 The Monday card (Ma)
- Shown on today's Ma (not on a past day) from **Monday 00:00 to Sunday 23:59 of the week after the reviewed week**,
  until „Kész a hetem” is tapped for that week. Reviewed week = the last completed Monday–Sunday.
- It takes the Heti tanulás card's place; the old `MaTanulasCard` is no longer shown on Ma. Its server dismissal is
  not called any more (the Heti tanulás section stays inside the page and its own page behind it).
- Content: the week's range, the memoir title (or a quiet fallback line), a mini week-shape strip, and how many things
  wait for a decision in words („2 új minta, 3 dolog rólad”) — not a badge. One action: open.
- Shown only when the week has at least one drawable section; if nothing at all exists for that week, no card.

### 7.2 The page „A heted”
Head: the week range with ‹ › to page earlier/later weeks (no later than the reviewed week), a hero with the week's
shape graphic. Then, top to bottom, each section only when it has content:
1. **A hónapod** — only on the week whose card appears on the first Monday of a month (that is: the reviewed week
   ends on the Sunday before the month's first Monday); the previous month's summary, first paragraph + „Tovább”.
2. **A hét története** — memoir title as heading, the first paragraph, „Tovább” expands the rest in place.
3. **Mi ment jól, mi a tanulság** — two short cards (wentWell, watchOut).
4. **Új minták** — at most 3 cards: title, one line of mechanism, three buttons Igaz · Figyeljük tovább · Nem rólam
   szól; a „Mire alapozom” tap opens the evidence (the pattern's evidence chips + hits/misses) in a sheet.
5. **Ezt tanultam rólad** — at most 5 cards: the candidate text, Igen · Nem · Pontosítom (Pontosítom opens a short
   text sheet, prefilled).
6. **Megtartott minták** — a shelf (carousel under a bare head, never inside a card) of confirmed and watched patterns.
7. **Heti tanulás** — one card summarising the existing feature, opening its existing page.
Bottom: **„Kész a hetem”** (only on the reviewed week while not yet done; on earlier weeks nothing).

An answered card collapses to a one-line verdict („Igaznak jelölted”) with an undo for a few seconds; the next waiting
item does not slide in during the same visit (the caps are per week, not refilled live).

### 7.3 Mapping the buttons
- Pattern: Igaz → `decision: confirm`; Figyeljük tovább → `decision: monitor`; Nem rólam szól → `decision: reject`.
  (`decision`, not `reply`: a reply-reject only refutes on the second time; the owner's „nem rólam szól” is final.)
- Candidate: Igen → accept; Nem → reject (permanent veto); Pontosítom → refine with text.

### 7.4 Ranking and caps (builder call)
- Patterns (proposed/monitoring, not yet user-decided): rank by `belief` (fallback `confidence`), then
  `lastDetectedAt` newest; patterns last detected more than 30 days ago are skipped. Top 3.
- Candidates: weekly_review of the reviewed week first, then merge, then chat; within a source newest first. Top 5.
- The rest waits; the server's own rules age them out (dormant after 30 days for patterns). Earlier weeks show only
  their own story/lessons/review — the decision sections appear only on the reviewed week.

### 7.5 Earlier weeks
‹ in the head steps back one week: story (memoir archive by `weekStart`), lessons (weekly review of that Monday), the
shape graphic, the monthly summary when that week was a month's first. Weeks with nothing are skipped. Past weeks are
immutable → cached without a re-ask.

### 7.6 Napló entry
A permanent row at the top of Napló: „A heted · <range>”, a small shape strip, opens the reviewed week. Present every
day, also after „Kész a hetem”.

### 7.7 Week shape graphic
Seven day columns (H–V) from data the app already holds for past days: sleep length as a bar, a mark for a workout or
sport session, the check-in mood as a dot. Exact drawing is settled in the simulator spike.

### 7.8 States
Loading (cached week instantly, fresh behind); empty week (no card; the Napló row says „Még nincs összefoglaló erről a
hétről”); failed (cached + a quiet line); offline (cached, decision buttons disabled with a line „Döntéshez net kell”).

### 7.9 Server change (small)
`GET /api/proactive/period-summary?granularity=month&start=<yyyy-MM-01>` → `{periodStart, granularity, text}` or 404;
contract in `api/feature/proactive/proactive.yml`, read-only over `period_summary`. Deploy needed.

### 7.10 Notification
None (parent: „no notification of its own”). The builder decided not to register even one candidate with the
two-a-day policy: the card is visible on Ma all week, and the new Ma does not run the old wall notifier.

## 8. Prior art (researcher, 2026-12-09)
Coverage thin (WHOOP page 403, TipKit page empty).
- **Adopted — graphic first, prose after, a fixed Monday slot:** WHOOP Weekly Performance Assessment
  (<https://whoop.com/thelocker/new-feature-weekly-performance-assessment>). Our card is stricter (gone after „Kész”).
- **Adopted — capped confirm / edit / remove of learned facts, stay quiet when empty:** WHOOP My Memory (search
  snippets, <https://www.whoop.com/us/en/thelocker/my-memory-whoop/>).
- **Adopted — evidence one tap down, a minimum-data gate:** Oura weekly report / insights
  (<https://support.ouraring.com/hc/en-us/articles/39512345699219/>).
- **Adopted — per-week done key held by us, not TipKit:** TipKit (<https://developer.apple.com/documentation/tipkit>) is
  for tips, not week-keyed content.
- **Noted — the three-way pattern judgement has no close precedent;** „Nem rólam szól” must stick (server `reject`).
- Paging: native `scrollTargetBehavior(.paging)` exists (WWDC23); we use ‹ › in the head instead — simpler, and the
  page is a vertical scroll.

## 9. Codebase terrain (investigator, 2026-12-09)
- Monday card today: `GET /api/goals/expenditure/weekly-card` + per-week dismiss; `TestadatokStore.card/loadCard/
  dismissCard`; `MaTanulasCard` (`Testadatok/HetiTanulasParts.swift:236`); on Ma `MaPage.swift:47-51`; layer
  `TestadatokRoot` + `VilagosShell.openTestadatok(.het)`.
- Read-model pattern to copy: `BoopCore/Napertekeles/DayReview.swift` (lenient wire, client over `RawJSONClient`,
  `@Observable` store, cache-first `ServerCache`, re-ask pause), injected in `RootView.swift` (live + preview + sign-out),
  preview answers in `PreviewTransport.swift`.
- No Swift code calls companion patterns, candidates, weekly review or memoir today. `ObservationStack` is legacy
  brief code, unrelated.
- Traps: `RawJSONClient` maps 404 to `.notFound` — weekly review and memoir use 404 for "none", the store maps it to
  empty; `{start}` must be an ISO Monday; memoir has only latest + archive; a decided candidate returns 400;
  `ios/Rpg*` are mirror trees — do not edit by mistake; CODEMAP regenerate after the merge.

## 10. Left to the builder
Every label's wording; the card's exact look; the shape graphic's drawing; cache formats; the undo window; whether the
Heti tanulás section shows a mini gauge or a sentence.

## 11. Builder calls after the builder check (2026-12-10)

- **Week key and card window:** weeks are Monday–Sunday in the **phone's** calendar. The card appears from Monday as
  soon as the reviewed week has at least one drawable section (the memoir exists from Sunday 19:00; the weekly
  review and its candidates arrive Monday ~06:50 server time) and re-asks on every return to the app, so sections fill
  in during the morning. Cache and done keys are the reviewed week's Monday (`yyyy-MM-dd`).
- **„Kész a hetem” flag:** stored on the phone per account (the per-user storage folder, wiped on sign-out), keyed by
  week. A reinstall shows the current week's card once more — accepted when the approach was chosen.
- **A hónapod:** drawn on the page of the week whose card falls on a month's first Monday, wherever the page is opened
  from (card, Napló row, paging). The month asked for is the month **before** that Monday's month (first Monday
  2026-12-07 → November). 404 = no section.
- **Pending definitions:** a pattern is waiting when its status is `proposed` or `monitoring` (user verdicts are
  `confirmed` / `rejected`, so these two are never user-decided). Candidates come from `TudasClient.candidates()`
  (`source`, `weekStart?`, `createdAt`). The page store is built on `.319`'s `TudasClient`; the build of the decision
  section waits for its standalone merge (the spike uses invented data).
- **Undo:** a decision is held for 4 seconds with „Visszavonom” on the collapsed card, then sent. If the app dies in
  those seconds nothing is sent and the item stays waiting. No counter-calls (a decided candidate cannot be undone on
  the server).
- **Week shape data:** only what the phone already holds without new requests: Health's nights (last 31 days, by wake
  day) as bars, and the day ledger (check-in, close, journal) as marks; a finished workout mark where the ledger or the
  cached day brief has it. Older weeks draw what exists. The card on Ma uses the same cheap data — nothing heavy at
  launch.
- **The old weekly-card dismissal** stays on the server unused by Ma; the Heti tanulás page keeps reading its data.
- **Offline:** decisions are not queued; buttons are disabled with „Döntéshez net kell”.

## 12. After the simulator spike (rounds 1–6, owner OK 2026-12-10 „Jóváhagyom”, decisions #224–#226)

Screens: `docs/superpowers/plans/assets/2026-12-10-a-heted-spike/` on `spike/boop-a-heted`. This section overrides §7
where they differ.

- **Look:** the page rhythm (#219–#221) — full-width scenes melting into the page, carousels with dots under bare
  heads, 3D icons (`kaja-ikon-*`), cards only for the decks. Both looks.
- **Ma:** on Monday the „A heted” scene takes the Heti tanulás slot (Boop → A heted → Rutin → A mai napod): eyebrow +
  range, the memoir title, a small Ma dial (`VKDialRing`) „0/N”, „N gyors kérdés vár · kb. 2 perc”, the streak chip,
  „Kezdjük”. Outside the open window the existing Heti tanulás scene stays as today.
- **Napló:** a row at the top with the 3D icon, „A heted · <range>”, the memoir title, a small dial of progress.
- **Page:** head (back, ‹ range ›), eyebrow, memoir title, „N gyors kérdés vár”, streak chip → **A heted röviden**
  (number tiles carousel replacing the shape graph: workouts with the days marked, average sleep, best day, hardest
  day, check-in days) → A hónapod scene → A hét története scene → Tanulságok carousel (Ami jól ment · Erre figyelj) →
  **Új minták deck** (≤ 3) → **Ezt tanultam rólad deck** (≤ 5, fact candidates **and life-event graph candidates**)
  → Megtartott minták carousel → **Heti tanulás scene** (big: kcal step, before → after, one sentence how it learns,
  the week's 7 days as teljes / hiányos / jelöletlen, „N napot még jelölj meg →” opening the existing page) →
  footnote.
- **Decks:** a card per item with eyebrow (source), title, detail, 3D icon (pattern: how often it held as a small
  ring); answering stamps the card („Igaz — beépítem”, „Figyeljük tovább”, „Nem rólad szól”, „Megjegyeztem”,
  „Elfelejtettem”, „Pontosítva megjegyeztem”) with Visszavonom, sparks + haptic, and the deck steps to the next
  open card.
- **Dock:** floating at the bottom all the way down — „A heted” + „done / N” over Ma's step tick bar (`VKTickBar`
  look) filling per answer, „+1” floating up, glow growing towards the end and breathing when full; the right button
  is „Kész” → „Kész a hetem” when full, or a locked „Heti tanulás” that scrolls to that scene until it was reviewed.
  N = patterns + candidates shown + 1 when the week has a Heti tanulás.
- **Heti tanulás required:** the week cannot be closed until the Heti tanulás of that week was reviewed — opened and
  returned from its page (which calls the existing per-week server dismissal). Weeks without one have no such step.
- **Reward screen** after „Kész a hetem”: confetti, „Megvan a heted!”, the streak +1, three Ma dials (Minták n/3 ·
  Rólad n/5 · Heti tanulás 1/1) with one-line captions, „Mostantól erre építek” (what he accepted), „N kérdés jövő
  héten visszajön”, „Bezárom”.
- **Streak:** consecutive weeks closed with „Kész a hetem”, counted on the phone from the per-week done flags (per
  account). No points, XP or badges.
- **„A heted röviden” data (builder call):** `GET /api/me/week/{monday}` (exists; per-day dimensions incl. training
  and logging) for workouts / check-in days / best and hardest day (by the day's internal score, never shown), sleep
  average from Health's nights on the phone; a tile without data is not drawn.
- **Life-event candidates:** `GET /api/companion/graph/node/candidate` (kind `LIFE_EVENT` only) +
  `POST /api/companion/graph/node/{id}/decision` (accept · reject · accept with `refinedTitle` for Pontosítom).
  Ranking with the fact candidates: newest first after the reviewed week's weekly-review candidates.
