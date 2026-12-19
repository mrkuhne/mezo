# Átépítés 8 — Ma aloldalai · `mezo-r36n9.421.12`

> `/atepites` map row 8: the score page (Regeneráció, Terhelés, Alvás), its explainer sheet and the review of yesterday
> („Atlas a tegnapodról"), in Atlas · Porcelán behind the „Új kinézet" switch. The score page is a *sync* of the
> prototype's `PScoreDetailPage`; the explainer and the review sheet are new. Switch off stays today's app exactly.
> Branch `feat/atepites-ma-aloldalai`; first cut `98793bfd3` and later.

## What changed in the area since 2026-12-13

Nothing in behaviour: `git log --since=2026-12-13` on `Ma/ScoreDetailPage.swift`, `Ma/ScoreDetailContent.swift`,
`Napertekeles/` shows only the picture rounds and the prototype commits. The Ma page's Atlas card (A2, #271) already
opens yesterday's review in a Porcelán sheet (`PMaAtlasSheet`), without the „Ma erre figyelj" split.

## Entries (each proved with the switch on)

| Entry | Door | With the switch on |
|---|---|---|
| Ma: the three score tiles (live day only, as today) | `PorcelanShell` `ShellPage.score(k)` | `PScoreDetailPage` (stills 1–4) |
| Score page: „i" | the page | `PScoreInfoSheet` (stills 5–6) |
| Alvás room (old look until row 24b): „i" | `ScoreInfoSheet` itself picks on `PorcelanLook.on` | `PScoreInfoSheet` |
| Ma: the Atlas card's right half („Tegnap") | `PMaPage` sheet | `PNapErtekelesSheet` (stills 7–8) |
| Bell, notifications (`RitmusRouter`), widgets, deep links (`shellPlace`) | — | none of them opens these screens (checked: `CsengoKind`, `RitmusRouter`, `shellPlace` never returns `.score`) |
| A past day's review on Napló | old `NaploPage` card (switch off) · old day sheet `NaploDayDetail` (dead since „Korábbi napok" left, 2026-12-07, `mezo-r36n9.288.9`) | **left off on purpose**: the Porcelán Napló's past day shows no Atlas text (A4, owner round 6), and row 11 builds no day detail. With the switch on, **yesterday's review is reachable on Ma** (the Atlas card's right half); an older day's review is not shown in the new look, as the owner decided for Napló |

## Parity list (28 rows: 28 megvan; the past-day card stays off on purpose)

**Score page** (`ScoreDetailPage` → `PScoreDetailPage`, shared `ScoreDetailContent`): back · „i" → explainer ·
the score's name · dial with value, Terhelés band, over-100 bead, no-data dash · verdict word (pill) · „Nincs mai adat" ·
baseline line (Regeneráció caption, bed and wake times, „Mai cél …") · the dial's spoken label (`ring.accessibility`,
fixed here: the prototype read the whole hero including the figure) · two value cards (glyph, title, value, unit,
delta in good/bad colour, note) · the third card (Terhelés „Az elmúlt 7 nap", Regeneráció HRV) · Regeneráció warning ·
„Miért nincs adat?" (both places) · the sum of signals (rows, points, „70-ről indul", total, spoken rows) · Atlas's
reading (title, text, time, „Beszéljük meg" → chat) · the score's timeline · trends (title, value, unit, status with
its glyph, 30-day line, usual band, spoken label) · Health re-read on open · swipe back and the zoom from the tile.

**Explainer** (`ScoreInfoSheet` → `PScoreInfoSheet`): the score's name · the same words for all three scores
(`ScoreInfoSheet.text`, one source) · close by swipe and by „Bezárom".

**Review of yesterday** (`NapErtekelesSheet` → `PNapErtekelesSheet`): the day („péntek · dec. 18.") · the title
(„Atlas a tegnapodról") · the marks · what went well (its old label „Ami jól ment" / „A napod" is spoken) · „Ma erre
figyelj" with the one thing · „Kérdezem Atlast róla" → chat · the review loads and refreshes as today.

**Past-day card** (`NapErtekelesCard`): marks · text · „Másnapra". Not rebuilt: the Porcelán Napló leaves Atlas's
text about a past day off on purpose (A4); the old card stays for the switch-off look.

## Built in this run

1. `PScoreInfoSheet` (new): glyph in the score's hue, name, the text in short paragraphs (no word changed), close;
   on `pcSheetStyle`. The old `ScoreInfoSheet` is the shared door, so the old Alvás room's „i" shows it too.
2. `PNapErtekelesSheet` (new) replaces the generic Atlas sheet for yesterday: the scene card (`este`, as A2 chose),
   the marks as pills, the text flat, „Ma erre figyelj" in a pressed-in well with the target glyph, the round chat
   door; on `pcSheetStyle`.
3. Score page sync: the page frame `PCPage` (the prototype's pinned header had no shelf, so content ran under the
   buttons), the dial's spoken label, the trend status glyph through `PCSymbol`, Atlas's reading without the old
   default title „Boop olvasata" (the note already says ATLAS).
4. `PMaAloldalakTextTests`: the explainer keeps every word, the review head and labels, the reading title, the hues.

No new pattern (all from `PCSceneCard`, `PCWell`, `PCStatusPill`, `PCAtlasNote`, `PCGlyphSeat`, `PCRoundButton`).
No new picture: scenes `regen`, `terheles`, `ebredes`, `este` and icons `leaf`, `flame`, `moon`, `target` exist.

## Az én döntéseim (he can correct them)

- **The score pages keep the score's own hue** (Regeneráció teal, Terhelés rose, Alvás violet), as the prototype and
  the Ma tiles, under `kanon.md` §2.4 „another area's data wears its own hue". The alternative, all in Ma's teal, is
  shown beside it (still 3). **Owner 2026-12-19: „Mehet, saját szín (A)"** — own hue kept, the comparison flag removed.
- The score page shows no date line („Ma · dec. 19."): it opens only on the live day, the header says „Ma" otherwise.
- „Ami jól ment" is no longer written over the first text (the marks and the words say it); VoiceOver still says it.

## Kész, ha…

- [ ] Parity: 28 / 28 megvan, stills or tests as evidence.
- [ ] Switch off: today's score page, explainer and review sheet unchanged (app tests; one still).
- [ ] Entries: the three tiles, the „i" (page and Alvás room), the Atlas card's right half land on the new screens.
- [ ] Looks: light and dark, AX5 text, iPhone SE width, no-data state, Reduce Motion.
- [ ] VoiceOver: every control labelled, removed words spoken, the figure hidden.
- [ ] Canon: one coloured card per screen, hue, one scene, `PCSymbol`; `kanon.md`, `kepek.md`, `IZLES.md` checked.
- [ ] Gates: `xcodebuild test` BoopKit and app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 8 `kész` and Állás, `boop-ios.md`, roadmap + milestone, decision in `14-decisions.md`.
- [ ] Shipped: merged to main. **Phone install not in this run** (owner 2026-12-19: „majd telepítjük később").

## Amire most adsz engedélyt

- Merge to main after the gates and a fresh-context review.
- Picture budget: **0 USD** (no new picture; the running total stays 9.37 of 10 USD).
- Files outside this area: the yesterday-sheet lines of `ios/Boop/Porcelan/Ma/PMaPage.swift` (A2's page, closed).
  Nothing of Keret (shell, kit, bell) or Napló aloldalai is touched.
- No phone install, no server or data change.

## Evidence (2026-12-19, after the owner's OK)

- **Looks:** stills light and dark (Terhelés, Alvás, Regeneráció scrolled, explainer, review), largest accessibility
  text (score page, explainer, review), iPhone SE 3rd gen (score, review, explainer), no data (`-previewNoBrief`: „Nincs
  mai adat” + „Miért nincs adat?”, Ma tiles „–”), offline (cached brief stays). The new views add no motion of their
  own; the dial follows Reduce Motion in the kit. Stills in the shared notes folder, not in the repo.
- **Switch off:** `-porcelan NO -previewScore regeneracio` shows the old score page with its date line.
- **VoiceOver** (simulator tree): Vissza, „Mit jelent ez a pontszám?”, the dial's spoken score, each value card, the
  reading as one button; review sheet: close „Bezárom”, the day + title as a heading, the marks as one line, „Ami jól
  ment. …”, „Ma erre figyelj, …”.
- **Gates:** app `xcodebuild test` 1035 passed; the one failure (`EsteFlowTests.closeSendsDayCloseThenJournalRelink`,
  known flaky mezo-r36n9.501) passed alone. Kit 2174 tests: the two timing failures (`LearningPauseTests`,
  `SportStoreTests`, known mezo-r36n9.217) passed alone; the kit is untouched by this run.
- **Review** (fresh context, most capable model): nothing serious; switch off unchanged, parity complete. Fixed: the
  `-pScoreInfo` still hook reopened the explainer on every reappearance. Filed: `mezo-r36n9.421.13` (a pushed `PCPage`
  leaves the tab bar folded after Vissza; kit and shell are Keret's). Kept: the old sheet's „Ma erre figyelj” / „Ami
  jól ment” were separate VoiceOver headings; now they are spoken as the start of their text.

## Eltérések a tervtől

- `ios/Boop/Connect/PreviewTransport.swift` gained the DEBUG-only `-previewNoBrief` sample switch, to show the
  no-data state (no other way existed).
- The `-pScoreHue ma` comparison flag was removed after the owner chose A.
