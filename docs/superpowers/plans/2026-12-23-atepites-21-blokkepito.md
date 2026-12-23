# Átépítés 21 — Blokképítő (plan)

> Row 21 of `.claude/skills/atepites/terkep.md`, issue `mezo-r36n9.421.63`. One OK covers look and plan (`SKILL.md` §5).

## Goal

With „Új kinézet" on, the training block builder (Izmok · Napok · Mezociklus), its sheets and the Egyedi edzés editor
open in Porcelán from every entry and save exactly what today's builder saves. Switch off: today's builder, unchanged.

## Architecture

- **Door:** `BlockBuilderPage.body` — `PorcelanLook.on ? PBlokkPage : classicFace`. Every caller already builds
  `BlockBuilderPage`, so no caller changes. The load and the locked day stay on the shared wrapper.
- **No forked logic:** `BlockBuilderModel`, `BlockDraft`, `EditorRules`, `PlanBudget`, `DayEditUI`, `RepRange` are shared.
- **New screens:** `ios/Boop/Porcelan/Blokkepito/` — `PBlokkPage` (phases, heads, feet, dialogs, sheets, wizard frame),
  `PBlokkIzmok` (page, muscle tile, missing movement, muscle sheet), `PBlokkNapok`, `PBlokkMezo`, `PBlokkExerciseSheet`
  (settings, technique picker), `PBlokkParts`, `PBlokkText` (pure, tested).
- Wizard steps 9–11 sit in `PCStepPage` + `PRVHead` + `PCStepFoot`; `PCStep.swift` and `PRVWizard.swift` are not edited.
- Hue: Edzés rose. Scenes: `tervez` (Izmok), the day's own muscle scene (Napok), `naptar` (Mezociklus). No new picture.

## Entries

| # | From | Lands on |
|---|---|---|
| 1 | `EdzesRoom` (the running block, a planned one) | `PBlokkPage` |
| 2 | `MezoHomePage` | same |
| 3 | `MezoDetailPage` (run and template) | same |
| 4 | `EdzesFulLayers` (Egyedi edzés, new and saved) | same, custom head |
| 5 | `BoopTabView` (from the chat) | same |
| 6 | `RutinSteps` (old wizard) | same, step frame |
| 7 | `PRVWizard.builderStep` (steps 9–11) | same, step frame |

## Kész, ha…

- [x] Parity: every control, input, route and state of the old builder reachable (list below); still or test each.
      Evidence: stills and taps in the simulator, `BlokkepitoPorcelanTests`, the independent review found no missing row.
- [x] Saves the same: the same draft saved from both faces sends the same bodies.
      Evidence: the same edit saved from both faces, one identical request (63 lines, empty diff).
- [x] Switch off: the old builder unchanged (app tests pass, one still).
      Evidence: app suite, still of the old face.
- [x] Entries 1–7 land on the new page.
      Evidence: walked: Mezociklusaim, template details, Egyedi edzés, Porcelán wizard; through the same door by code, not tapped: `EdzesRoom`, chat, old wizard.
- [x] Reorder, add, swap, delete + undo, settings, techniques, locked running day, budget and over budget, „miért?",
      weeks and light week, unsaved close, failed save, offline, empty day.
      Evidence: walked by hand or still; the Technikák-off text is by code only.
- [x] Looks: light and dark, largest accessibility text, smallest iPhone, Reduce Motion.
      Evidence: stills in both modes, all three parts at the largest text on the small device, weeks edited with Reduce Motion on.
- [x] VoiceOver: every control labelled, reorder by actions.
      Evidence: accessibility tree of the three parts and the drawer.
- [x] Canon and `elso-valtozat.md` §3 on every screen.
      Evidence: checked before each look round and after his five corrections.
- [x] Gates: `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs` 0 errors.
      Evidence: BoopKit 2251 tests, 2 known timing tests failed under load (`mezo-r36n9.366`, `.443`) and passed alone; app 1473 tests,
      2 reminder tests of the habit wizard failed (`mezo-r36n9.522`; also without this row's tests) and passed alone.
- [x] Books; review on the most capable model; merged `--no-ff`, pushed; issue closed; tracker backup.
      Phone install: the coordinator, on his word.

## Review (fresh context, 2026-12-23)

No blocker; eight findings, all fixed: the advice weighs techniques as the server does (nothing while Technikák is off), follows
the server's cut before the 5-set cap, leaves the running day alone and the stamped „bukásig" too; the two cards of the drawer speak
with one voice; one catalogue row is looked up instead of the whole list; the minutes hint shows only when they are missing;
VoiceOver says which numbers he set himself.

## Amire most adsz engedélyt

- Merge to main and push.
- Picture budget **0 USD**: only existing pictures.
- One small edit outside the folder: the door in `ios/Boop/EdzesTerv/BlockBuilderPage.swift`.

## Parity list (old `BlockBuilderPage` and its sheets against `PBlokkPage`)

E = in front, A = behind a door (sheet, menu, one tap, VoiceOver label), X = proposed for dropping.

| # | Element of today's builder | Where |
|---|---|---|
| 1 | Close, asks when unsaved | E |
| 2 | Block title; „Sablon" for a template | E |
| 3 | „Egy hét · izmonként / naponként", „A teljes blokk · N hét" | X |
| 4 | Status: N izom kilóg / minden a sávban / frissül… | E (Izmok: the lead card's sentence) |
| 5 | The three parts | E |
| 6 | Weekly budget: used / capacity, split bar, level counts, over / full text | E on Izmok as one bar in one colour with „N fér bele"; A the Hangsúly count and limit (muscle sheet); X the split by level and the counts of Építés and Tartás (owner 2026-12-23: „a színeket nem értem a csíkban"; each tile says its level), X on Napok and Mezociklus |
| 7 | Loading, no block + „Új mezociklus", failed + „Újra", evaluation loading / failed | E |
| 8 | „Mentés" / „Sablon mentése", saving, saved | E |
| 9 | Disabled „Nincs mit menteni" / „Elmentve" bar at rest | X |
| 10 | „Mégsem, eldobom" with question and error | E |
| 11 | Failed / partly saved with its list, „Rendben" | E |
| 12 | Pending weekly proposal question before saving | E |
| 13 | „Igazítsd a sávba" | E, with the list of what it changes |
| 14 | Every muscle: name, sets, verdict, band, level | E |
| 15 | Level switch, refusal reason | A muscle sheet |
| 16 | Band numbers, days of the week, sport note | A muscle sheet |
| 17 | One muscle's proposal, „Elfogadom", rule, locked-day and „új gyakorlat kell" texts | A muscle sheet |
| 18 | Missing movement: verdict, exercise, day, sets × reps, reason, why, „Hozzáadom", „Mást választok", undo | A muscle sheet; the tile says „Hiányzik egy mozgás" |
| 19 | „Miért?" sheet: dial, day pills, three boxes, source, consecutive heavy days | A muscle sheet (one place) |
| 20 | Muscle's sets week by week | A muscle sheet (was on Mezociklus) |
| 21 | Seven days with minutes, today, running, warning | E |
| 22 | Day name, rename, refusal | E |
| 23 | Minutes, exercises, sets, techniques, sport the same day, too heavy | E |
| 24 | „N túl sok beállítás" count | X (each warning stands on its exercise) |
| 25 | Sets per muscle of the day as bars | E as words with numbers; X the bars |
| 26 | Over 8 sets per muscle warning | E |
| 27 | Locked running day text; no add, swap, delete | E |
| 28 | Techniques-off text | E |
| 29 | Empty day texts (rest day, custom) | E |
| 30 | Drag to reorder; VoiceOver Feljebb / Lejjebb | E |
| 31 | Exercise name, sub-muscle, jump note | E |
| 32 | Sets − / + | A (the drawer opened by the numbers) |
| 33 | Reps, reserve; own-value dot | E |
| 34 | Exercise warnings, cap warning | E |
| 35 | Technique chip, picked-by mark | E |
| 36 | Menu: Csere, Beállítások, Törlés | A menu |
| 37 | Separate gear to the settings | X as a second route (name, values and menu open them) |
| 38 | Delete undo | E over the save button |
| 39 | Add exercise | E |
| 40 | Weeks − / +, limits, moved-light-week notes, overlap hint | E |
| 41 | Weeks as columns: total, phase, light, locked | E |
| 42 | Light week question | A tap a week |
| 43 | Technique mark per week, „techniques" pills | A VoiceOver label; X visible |
| 44 | Style, its line, no-style and own-value notes, leaving „Két sorozat bukásig" question | E |
| 45 | Session minutes, „Nincs" | E |
| 46 | Techniques switch, weekly review switch | E |
| 47 | Intro paragraph of Mezociklus | X (the weeks card says it) |
| 48 | Settings: sets, reserve, warnings, 8 ranges, recommended, research line, start weight, reset, video | A sheet, all kept |
| 49 | Technique picker: every technique, reasons, descriptions, recommendation, challenge, picked-by note | A sheet, all kept |
| 50 | Custom workout: back, name field, delete with question and error, line, save rule | E (delete in the menu) |
| 51 | Wizard steps: progress, title, why, fixed weeks, „Tovább" saves | E |
| 52 | New (owner 2026-12-23: „az izomcsoport kártyára is ki kéne tenni szerintem a gyakorlatokat a napokra ahol vannak"): the muscle sheet lists its exercises by day with the Napok card (sets, values, technique, swap, delete with undo) and adds to a picked day | A muscle sheet |
| 53 | New (owner 2026-12-23): the lead card counts the same first week as the muscle cards, the heaviest week and the limit stand under the bar | E |
| 54 | New (owner 2026-12-23: „mindhárom szám megjelenne, de egyiket sem lehet innen állítani, hanem ha koppintod, feljön lentről a drawer"): the exercise card shows sets, reps and reserve equally and read-only; a tap opens the drawer with all three steppers | E card, A drawer |
| 55 | New (same words): the drawer's live effects: weekly sets on the band, the day's minutes against his time, what the range and reserve build, the likely weight from his last set, the sport or heavy day next to it, the muscles that work along (`PlanAdvisor.effects`) | A drawer |
| 56 | New (same words, „az ajánlás lehet kódszintű"): Atlas's own three numbers with reasons and one button, by rules, no AI, no server change (`PlanAdvisor.advice`); sets follow the server's own proposal, so it never contradicts „Igazítsd a sávba" | A drawer |
| 57 | The eight range tiles with „ajánlott" and the research note | the ranges are stepped through one by one, „ajánlott" is row 56's advice, the meaning of the range is row 55's line; the research note is X |
| 58 | Owner 2026-12-23 („nem kell subtitle", „nagyon összefolynak"): each effect is one sentence with no line under it; sets, reps and reserve are pills in their own colour (rose, blue, violet) on the card, in the drawer and in the advice | E |
