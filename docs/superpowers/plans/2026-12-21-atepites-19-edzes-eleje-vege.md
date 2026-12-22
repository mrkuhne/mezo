# Átépítés — 19 Edzés eleje és vége (`mezo-r36n9.421.42`)

> Row 19 of the Atlas · Porcelán rebuild (`/atepites`): the briefing before a workout, the closing (on one
> page), the day's result looked at again, and the closing note, in the final look behind the „Új kinézet"
> switch. Branch `claude/atepites-19-edzes-eleje-vege-1ffd28`. One OK covers the look and this plan (SKILL.md §5).
>
> **A re-skin, not a redesign** (owner on the player, 2026-12-21: „itt nagyon jó már a megévő design és UX, csak az
> kell hogy stílúsában hozzuk a mostanival egy szintre"). Structure, order and steps stay; materials, colours, type,
> icons and controls become Porcelán, the same vocabulary as the rebuilt player (row 18, #296), so start → workout →
> end reads as one thing. The technique video belongs to row 17.

## How it is built (no fork)

- **The doors.** The Edzés room's three full-screen covers (`EdzesRoom.swift`: briefing, ceremony, the day's result)
  are the only places these views are made. Each view's `body` now picks `porcelainFace` on `PorcelanLook.on`, so
  every entry lands on the new face without touching the room or the player: `WorkoutBriefing`, `WorkoutCeremony`
  (in the new look it always shows `WorkoutCeremonyDetails`, the one page, and hands it the pass), `ClosingNoteSheet`.
- The new faces are **extensions** in `ios/Boop/Porcelan/EdzesEleje/` (`PElejeBriefing`, `PZarasCeremony`,
  `PZarasDetails`, `PZarasNote`): the same state, the same frozen `WorkoutCeremonyFacts`, the same `CeremonyPass`
  (clock, single haptic, tap-to-finish, Reduce Motion paints the end at once), the same `pick` / `showsSummary` /
  day read, the same `ClosingNotes` (outbox, 1000-unit limit, last save wins). The old files only lost `private`
  keywords and gained the picks (and the details' two `.task`s moved up one level, unchanged, so both faces get them).
- The step-two gym block, day summary and heart section are drawn again in Porcelán from the same `MovementBlock` /
  `DayMovement` (`PZarasGymBlock`, `PZarasSummary`, `PZarasHeart`): row 17 owns the Aznapi mozgás page and its files;
  the two looks never mix on one screen.
- Pure builders, tested: `PZarasFacts` (what the closing's cards say; `PZarasFactsTests`), `PElejeWhy` (`PElejeWhyTests`).
- Untouched: `EdzesRoom`, the player, `WorkoutSession` and all of `BoopCore/Train`, `EdzesStore`, the outbox, the
  finish send, Live Activity, haptics, saving. Offline and failed saves queue exactly as today (same `ClosingNotes`,
  same `sendFinish`).

## Entries (all through the room's covers)

| Entry | Path |
|---|---|
| Edzés page „Indítás", the Ma card, Atlas's chat „Indítom" | `startOrResume()` → `phase = .briefing` → briefing cover |
| The player's „…" menu „Eligazítás" (running) | `onBriefing` → briefing cover, `running: true` |
| „Lezárom az edzést" / the last exercise's „Mentés · edzés vége" / ending early from the menu | `onFinish` → `openCeremony()` → ceremony cover |
| The Edzés card „Megnézem a mai eredményt" | `phase = .result` → the same ceremony, `review: true` |

## Screens

| Screen | Type | States |
|---|---|---|
| Briefing | `WorkoutBriefing.porcelainFace` | with / without missions; mission taken / let go; running (decisions locked); kímélő comeback; an exercise warning; no time estimate; no Atlas sentence |
| „Miért ez?" | `pWhySheet` | |
| Closing (one page) | `WorkoutCeremonyDetails.porcelainFace` (`PZarasPage`), shown by `WorkoutCeremony` with its pass | stars / none („Rögzítve."); records / none; all sets / part / none planned; bodyweight (no kg); local block → server block; kcal estimate / watch / none / late; heart / no heart / no data line; review (no note) |
| Hogy ment? | `ClosingNoteSheet.porcelainFace` | empty, with text, keyboard up, at the limit |

## Parity list (82 rows; the closing's rows 35–76 as merged on 2026-12-22)

Briefing 1–34 · closing 35–76 (one page) · note 77–82. „Same" = same words, same behaviour, Porcelán skin.

| # | Today | Porcelán | Place |
|---|---|---|---|
| 1 | „Vissza" chevron | `PCRoundButton` | elöl |
| 2–3 | „Eligazítás" + the day line (time · day · week) | same, Outfit; wraps at large text | elöl |
| 4–6 | the day's title, the counted lede, the scene (`TrainScene`) | the one rose `PCSceneCard` | elöl |
| 7–9 | „61–75 perc", the 0–90 axis, „a saját tempód alapján" | a well with the clay clock | elöl |
| 10 | three numbers: gyakorlat · éles sorozat · küldetés | — | **elhagynám**: the lede says the first two, the start button and the cards the third |
| 11–12 | the warning: kímélő „n / N" + sentence, or an exercise's warning | a well, clay heart (kímélő) or bolt | elöl |
| 13 | „Mit vállalsz ma?" | group head | elöl |
| 14 | „passzolni ér" | — | **elhagynám**: the line under the cards says it |
| 15–20 | mission card: photo, kind + mark, state, name, target, „legutóbb" | owner 2026-12-22: photo with a round check in its corner when taken; under it the name and, beside it, the kind with its mark; let go = faded, no check. **Target and „legutóbb" moved into „Miért ez?"**, „Elengedve" dropped (the check, the fade and „Vállalom" say it; VoiceOver still does) | elöl; numbers ajtó mögött |
| 21 | „Miért ez?" | raised capsule → sheet | elöl |
| 22–23 | „Elengedem / Vállalom", locked while running | capsule, the „Vállalom" one filled | elöl |
| 24 | the line under the cards (two variants) | same | elöl |
| 25 | „A mai sor" | group head | elöl |
| 26 | „16 sorozat" | — | **elhagynám**: the lede says it |
| 27–31 | row: number, photo, muscle, name, mission mark | one well of rows; the mark is the mission's clay icon (gold medal only for a record; today a gold star for every mission) | elöl |
| 32 | Boop's card („Boop" + the engine's sentence) | `PCAtlasNote` (the pearl), no name | elöl |
| 33 | the start: „Indulás", „Indulás · N küldetéssel", „Indulás küldetés nélkül", „Vissza az edzéshez" | pinned at the bottom (was at the page's end) | elöl |
| 34 | „Miért ez?" sheet: kind, exercise, the why, „…nem Boop fogalmazta újra" | `PCSheetPage` + `rekord` scene; „Legutóbb" / „Ma" in one framed well, then the reason in whole Hungarian sentences (`PElejeWhy`), note: „A számok a korábbi edzéseidből jönnek." | ajtó mögött (as today) |
| 35 | „Edzés lezárva · N perc" / „A mai edzésed · N perc" | lead card | elöl |
| 36 | five stars (halves), lighting in turn, one haptic | lead card, rose (gold is a record's) | elöl |
| 37 | the fill ring under the stars | — | **elhagynám**: the same value as the stars |
| 38–39 | the verdict, the sentence | lead card | elöl |
| 40, 42, 60 | „Ez a tiéd mostantól", record rows; „ÚJ CSÚCSOK" (the same records again on step two) | one card, a clay medal a row, values in gold; the server's records when the phone has none | elöl, once |
| 41 | „2 új rekord" | — | **elhagynám**: the sentence says it |
| 43 | „14 szett" | — | **elhagynám**, only when the sentence counts the sets |
| 44–45, 59 | ismétlés, megmozgatott súly (counting up) | „Az edzés számokban", first two cells | elöl |
| 46, 75 | „Részletek", „Vissza az értékeléshez" | — | gone with the second page (his request) |
| 47–50 | tap finishes the pass, haptic, VoiceOver focus, Reduce Motion | same; the tap's double cannot press the way out (600 ms) | elöl |
| 51 | the painted sky and the sparks | — (canon §8) | motion only |
| 52–53 | recap: stars, verdict, eyebrow, `kesz` scene | merged into the lead card with the scene | elöl, once |
| 54 | gym block title, open / close | the title on „Gyakorlatok"; nothing to fold on one page | open / close gone with the block |
| 55 | „16:14–17:18" | the line under „Gyakorlatok" | elöl |
| 56–58 | aktív idő, teljes idő / időtartam, kcal with its source | cells; the whole time only fills an odd card (the lead card has the minutes) | elöl |
| 61–62 | comparison since last time, effort | „A legutóbbihoz képest" in words („több súly"), „Terhelés" | elöl |
| 63 | every exercise with its sets | „Gyakorlatok": muscle and set count, sets in three equal columns | elöl |
| 64–67 | heart: curve, zones, recovery, „no heart data" line | „Pulzus" | elöl |
| 68–71 | muscular load, heart load; body map + muscles | „Terhelés"; „Amit ma megdolgoztattál" (the day's once the server has it) | elöl |
| 72–74 | „Hogy ment?", the stars' footnote, „Vissza a mai napra" / „Vissza" | same, the way out pinned | elöl |
| 76 | kcal and the server block arriving later | same | elöl |
| 77–82 | note: „Hogy ment?", field + hint, 1000 limit, „Mentem", swipe drops the edit, keyboard at open | Porcelán sheet, `iras` scene (steps out while typing), round save | elöl |

## Az én döntéseim

- Hue: the Edzés rose (`PCHue.load`), one rose card per screen: the head card (briefing),
  the closing's lead card. Everything else white. The teal action for the big buttons, as in the player.
- **Gold only for a record** (`docs/IZLES.md`): the stars are rose (today gold); a mission mark is its own clay icon
  (today a gold star for any mission); records keep gold with the clay medal.
- Scenes: the day's `TrainScene` on the briefing, `kesz` on the closing, `rekord` on the why sheet, `iras` on the note.
  No new picture.
- Motion: the pass, its timing, the haptic and tap-to-finish stay; the stars fill like dials; the painted sky and the
  sparks go (canon §8).
- The start and the ways out are pinned at the bottom (today the start is at the end of the scroll).

## The closing on one page (the owner, 2026-12-22)

> „szerintem vonjuk össze a két oldalt , nem kell két különm page. csillagok, medálok., ismétlés és súly mozgatva,
> alatta a gyakorlat lista, alatta muslce map. viszont most a design nagyon kis béna, kérlek szépen csináld meg
> tagoltan, egységesen, szerkezet legyen strukturált, minden legyen helye."

This replaces the two-step closing and the A / B choice in the new look; the old look keeps its two steps. Order: lead
card · records · numbers · exercises · muscles · then, when the server has it, last time · load · heart · then the note.
Every part is a `PZarasSection`: a title and one white card with the same edge, padding and hairlines.

## *Kész, ha…*

- [x] Parity: rows 1–82 reachable with a still or a test; the *elhagynám* rows as he decides.
- [x] Switch off: today's briefing, ceremony, details and note unchanged (app tests pass; one still).
- [x] Entries: every row of the Entries table lands on the new face with the switch on.
- [x] Looks: light and dark; the largest text size; the smallest iPhone; a kímélő day; with and without missions /
      records / stars / planned sets; review; kcal none / late; offline (the note queues); Reduce Motion (the end at once).
- [x] VoiceOver: every control labelled; moved texts carried by labels (the clock span, „Edzőterem", the state of a
      mission); the figures hidden.
- [x] Canon: one rose card a screen, every symbol through `PCSymbol`, gold only for records; checked against
      `kanon.md`, `kepek.md`, `docs/IZLES.md`.
- [x] First cut: the §3 checks ticked on every screen, also after his corrections.
- [x] Gates: `xcodebuild test` for BoopKit and the app (`PZarasFactsTests`, `PElejeWhyTests` new); `gen-codemap`; `lint-docs` 0 errors.
- [x] Books: `terkep.md` row 19 `kész`, `kanon.md` §10 if a pattern is approved, `docs/features/boop-ios.md`, the
      roadmap, a decision in `14-decisions.md`, `docs/IZLES.md` if he rejects something.
- [ ] Shipped: one fresh-context review on the most capable model; merged `--no-ff` from a detached `origin/main`,
      pushed, the primary checkout fast-forwarded, the issue closed, the tracker backup committed. The phone install
      is the coordinator's, on his word.

**Result (2026-12-22, his OK: „Jóváhagyom").** App suite 1387 tests green, kit 2207 (three known timing tests green
alone, `mezo-r36n9.217`; the kit has no diff). Walked on the smallest iPhone with Reduce Motion on: Edzés page →
briefing → mission let go → player → „Eligazítás" and back → one set → ended early → closing → result reopened; note
saved and shown on its row. Fresh-context review: 10 findings, all fixed. By code only: the chat and notification
entries (every caller goes through the room's three covers, `EdzesRoom.swift`), the offline note (the queue is the old
look's, unchanged), the 600 ms guard against a double tap.

## Amire most adsz engedélyt

- Merge to main and push (no server change, nothing deployed).
- Picture budget: **0 dollár** (every scene and icon exists).
- Files of another issue: none (the room and the player are not touched).
- The phone install: the coordinating session, on his word.

## The owner's round of 2026-12-22

> „a mit vállalsz ma kártyán jobb felső sarokban legyen egy ikon ami jlezi, hogy vállalt státuszban van. a túélterhelés
> vagy töb ismétlés kerüljön le a kép alá és a legutúbb szöve nem kell és a súly sem. legyen a gyakorlat neve és mellett
> pedig csak a típus hogy túlterehlés stb. a miért ez magyarázat nagyon magyartalan meg ez a -> + 2,5kg béna. ezt
> fogalmazzuk meg szépen mindig kérlek, rajuk keretbe vagy valami."

- **Card and sheet:** rows 15–20 and 34 above.
- **The words** (`PElejeWhy.swift`, `PElejeWhyTests`): the app names the engine's rule from its text and says it in
  sentences, with the numbers of the plan's own fields; every wording the server has today is covered, an unknown one
  falls back to what changes. Atlas's line at the bottom of the briefing uses the same words and names the exercise.
  No server change; the old look keeps the engine's text.
- For the last commit: a line in `docs/IZLES.md` (no engine shorthand, no arrows or plus signs in an explanation).
