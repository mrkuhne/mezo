# Átépítés 1 — Keret · `mezo-r36n9.421.10`

> `/atepites` map row 1. The „+" panel and its quick loggers, the bell's sheet and the account / settings sheet in
> Atlas · Porcelán, behind the „Új kinézet" switch. Switch off stays today's app exactly. No server change, no data
> change, no new picture (0 USD).

## Size and cut: one rebuild unit

The map guessed ~2 200 lines; today's view code of the row is **~1 060 lines in 8 screens** (`CaptureSheet` 228,
`QuickSheets` 384, `WhenRow` 69, `CsengoSheet` 127, the account sheet with its three cards ~250). The bell's model and
notifier (~300) are shared logic and stay as they are. No split. Doors that open **another row's** screen stay that
row's old screen until its run: the sport log (`SportLogSheet`, row 23), the check-in cover (row 9), the meal composer
(row 13), „Edzés indítása" (the Edzés page, already Porcelán), Keretem (row 7), „Mit tud rólam Atlas" (row 6).

## Entries (switch on → the new sheet)

| Entry | The shared door | Seen |
|---|---|---|
| „+" in the bar on Ma, Étel, Napló, Edzés, Test | `PCNavBar.onPlus` → `openCapture` → `ShellView.capturing` → `PCapturePanel` | stills per tab |
| „+" on a pushed room page | `PorcelanShell.shellPage(.room)` round „+" → `openCapture` | code |
| A page's direct door (Test „Súly rögzítése", Testadatok „+", Napló supplements / sport) | `openPick` → `ShellView.handle` → `quick` → `pQuickSheet` | code + still |
| Each quick door of the panel | `handle(pick)` → `pQuickSheet(kind)` | stills |
| The bell in every main page's header; an old-look bell inside the Porcelán shell | `pcBell` / `openBell` → `PorcelanShell.bellOpen` → `PCsengoSheet` | stills |
| The settings button in every main page's header (and Edzés' own gear) | `openAccount` → `ShellView.account` → `PAccountSheet` | stills |

## Screens

`PCapturePanel` (layer) · `PWaterSheet` · `PWeightSheet` · `PSleepSheet` · `PSupplementsSheet` (loading · empty ·
list) · the journal line = `PNaploJournalSheet` (A4's Porcelán face of `JournalSheet`, reused unchanged) ·
`PCsengoSheet` (empty · to-dos · „Korábban") · `PAccountSheet`. Problem lines (offline, failed save) are the old ones.

## Parity list (46 rows)

**„+" panel** — 1 dim ground closes on a tap, VoiceOver „Bezárom" · 2 escape gesture closes, modal · 3 the meal
entrances from `CaptureSheet.foodChips` (Fotó, Szöveg, Vonalkód, Ital; Recept and Kamra only when their area is not
hidden) · 4 the quick doors from `CaptureSheet.doors` (Víz, Kiegészítők, Edzés indítása, Sport, Súly, Check-in, Napló,
Alvás; Kiadás and Emlékeztető hidden) · 5 each door's name and its spoken „név · alcím" · 6 a pick opens its target
through the same `handle` · 7 the two group names, now spoken group labels.

**Víz** — 8 five amounts (1, 2, 3, 5, 7,5 dl) with ml, a drop growing with the amount · 9 one tap writes at once,
toast „Víz +N ml" · 10 offline / failed / no client lines · 11 spoken „N dl, N milliliter".

**Súly** — 12 the ruler (0,1 kg, 30–250), drag, neighbours, haptic tick, VoiceOver adjust · 13 tap the number to type
· 14 opens on the last weight typed here · 15 „Melyik nap" Ma · Tegnap · Más nap + date picker inside the last week ·
16 the hint line · 17 „Rögzítem" through the outbox, the toast with the day, the failed line.

**Alvás** — 18 Lefekvés and Ébredés clocks · 19 the length computed, „–" when equal · 20 „Milyen volt (1–10)" stepper
· 21 „Melyik reggel ébredtél" + the yesterday note · 22 the manual-way hint · 23 save disabled without a length, the
toast, the failed line.

**Kiegészítők** — 24 loading skeleton („Töltöm a listádat") · 25 empty: „Még nincs kiegészítő listád" + where to set
it · 26 a row per group: name, „N tétel", „Bevettem" / „Bevéve" toggles the whole group, busy disabled · 27 the
store's note line · 28 the hint line.

**Napló sor** — 29 the text field with its placeholder, focus on open, keyboard „Kész" · 30 the day chips + picker ·
31 save disabled when empty, the toast, the failed line.

**Csengő** — 32 the title counts what waits („Most semmi nem vár rád" / „Egy dolog" / „N dolog") · 33 „Mind olvasott"
only with a new one · 34 empty line · 35 each to-do: area, time, the new dot, title, body · 36 the action opens its
place (handle + `openScreen` after the sheet closes), the first one primary · 37 „Később" with its hint · 38
„Korábban" rows open their place, hint „Megnyitja: …" · 39 the to-do's spoken label („Új. terület: cím") · 40 the
largest text sizes stack the buttons.

**Fiók** — 41 name and e-mail, the initial · 42 „Mit tud rólam Atlas" opens the Tudás screen (only when its store is
there) · 43 Kinézet: Sötét · Világos · Rendszer szerint with its drawn pages, hints and footnote, stored at once · 44
„Új kinézet" switch with its line and hint (the shell rebuilds) · 45 „Kijelentkezés" → „Kijelentkezel?" →
„Kijelentkezem" / „Mégse" · 46 closes with the round close (old: the frame's close).

## Kit (new general patterns, `kanon.md` §10)

- **Sheet** `PCSheetPage` / `PCSheetHead` / `PCSheetFoot` / `PCSheetNote` (`BoopDesign/Porcelan/PCSheet.swift`): the
  shared ground, title left with the sheet's one scene behind it on the right, round close; a saving sheet ends in one
  filled round button bottom right, its word is the spoken label; problem line above it.
- **Form parts**: `PCWhenPicker` (Ma/Most · Tegnap · Más nap), `PCScale` (the ruler, `VKScale`'s maths), `PCStepper`,
  `PCSwitchRow`, `PCChoiceTiles` (the chosen tile pressed in with a tick), `PCSecondaryButton(destructive:)` with the
  new `PC.worseText` (4.5 : 1 on white).

## Az én döntéseim (the owner may correct them)

1. Hues: water and supplements Étel honey, weight and sleep Test violet, the journal line Napló blue (the page their
   data lives on). The panel, the bell and the account sheet have no main page → **no area hue** (my pick, shown next
   to „the page it was opened from lends its hue", `-pcKeretHue lend`).
2. Scenes, all existing: `viz`, `merleg`, `ebredes`, `kiegeszito`, `profil`, and `piheno` for an empty bell (new
   placement; the old bell had no picture).
3. Text diet: no eyebrows („Gyors rögzítés", „Értesítések", „Fiók"), „Mennyit ittál?" and the panel's group names
   become spoken labels; „Nincs teendőd" moves into the spoken label of the empty line.
4. Water's note now points to where the water shows in the new look: „A Napló oldalon a nap sorai között látod."
5. Panel icons: clay for every door the set knows; Szöveg (pencil) and Vonalkód stay drawn; Recept takes the open
   book so it differs from Napló.

## Kész, ha…

- [ ] Parity: 46 / 46 *megvan* (stills + tests).
- [ ] Switch off: old panel, sheets, bell and account unchanged (app tests; one still).
- [ ] Entries: each row of the table lands on the new sheet (stills from all five tabs).
- [ ] Looks: light, dark, AX5, iPhone SE, loading / empty / error states, Reduce Motion (the panel fades).
- [ ] VoiceOver: every control labelled, removed texts carried by labels, figures hidden.
- [ ] Canon: one coloured card at most per sheet, symbols through `PCSymbol`, controls drawn.
- [ ] Gates: `xcodebuild test` BoopKit + Boop, `gen-codemap`, `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 1 `kész` + Állás, `kanon.md` §10 (Sheet, Form parts), `kepek.md`/`07` line for `piheno`
      on the bell, `docs/features/boop-ios.md`, roadmap + milestone, decision in `14-decisions.md`.
- [ ] Shipped: merged to main. **Phone install: not in this run** (owner 2026-12-19, „majd telepítjük később").

## Amire most adsz engedélyt

- Merge to main (`--no-ff`) after the gates and a fresh-context review.
- Picture budget: **0 USD** (no new picture; total stays 9.37 USD of 10).
- Files another issue owns: none. `PNaploJournalSheet` (Napló) is only used, not edited.
- No phone install, no server, no data change.
