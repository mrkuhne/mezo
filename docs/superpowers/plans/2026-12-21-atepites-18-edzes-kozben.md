# Átépítés — 18 Edzés közben (`mezo-r36n9.421.40`)

> Row 18 of the Atlas · Porcelán rebuild (`/atepites`). The running workout (the player and its own sheets) in the
> final look, behind the „Új kinézet" switch. Branch `claude/atepites-18-edzes-kozben-7372c3`. One OK covers the look
> and this plan (SKILL.md §5).
>
> **A re-skin, not a redesign** (owner, 2026-12-21: „itt nagyon jó már a megévő design és UX, csak az kell hogy
> stílúsában hozzuk a mostanival egy szintre"). Structure, order, gestures, steps and the content of every screen stay
> as they are; materials, colours, type, icons and drawn controls become Porcelán.

## How it is built (no fork)

- The one door: `EdzesRoom`'s full-screen cover (`EdzesRoom.swift:276`) is the only place `WorkoutPlayer` is made.
- The Porcelán face is an **extension of `WorkoutPlayer`** (`ios/Boop/Porcelan/EdzesKozben/`): the same `@State`
  (`kg`, `reps`, `rir`, `touched`, `sheet`, `feedback`, `partials`…), the same `session` binding, the same tick, the
  same `loadCurrent` / `onChange` hooks, the same writes (`logSet`, `logLeg`, `sendNew`, `onLogged`…). `body` picks
  `porcelainFace` or `classicFace` on `PorcelanLook.on`; the sheet closure picks `porcelainSheet(for:)` or `sheet(for:)`.
  `WorkoutPlayer.swift` only lost its `private` keywords and gained the two picks.
- `VKScale.snap / neighbours / neighbourCount` became `public` so the Porcelán scale steps exactly as today's.
- Untouched: `WorkoutSession` and all of `BoopCore/Train`, `EdzesStore`, the outbox, `WorkoutActivityController` (Live
  Activity, Watch), `RestEndSignal`, progression, timers, haptics, saving.

## The cut

| Part | Lines today | This run | Later |
|---|---|---|---|
| `WorkoutPlayer` — header, strip, lifting, rest, technique steps, half reps, three questions, „nothing left" | 1 257 | **yes** | |
| Its own sheets: note, set correction, „…" menu, „Mit csinálsz helyette?" | (in the above) | **yes** | |
| Player parts: `VKWorkoutParts` (strip, rest bar, set table, stepper), `PlayerTechnique` (headline, step card, half reps) | ~700 | **yes** (Porcelán twins in `PKozbenParts.swift`) | |
| Swap sheet (`SwapSheet`), gym page (`GymSheet`), records (`RecordsSheet`), technique video (`TechniqueSheet`) | ~1 300 | old one opens | **row 17** (already lists them) |
| Briefing over the player (`WorkoutBriefing`), ceremony and closing note | ~1 300 | old one opens | **row 19** |
| „Pihenő vége" setting (`RestEndSheet`, opened from the Edzés room, not the player) | 84 | — | **row 17** |
| `WorkoutAsPlannedSheet` (Napló catch-up, shell; not the player) | 203 | — | **row 17** |

## Entries (all through the one cover, so all land on the new face with the switch on)

| Entry | Path |
|---|---|
| Edzés page hero / menu „Indítás · Folytatom" | `startOrResume()` → `.playing` (directly, or after the briefing) |
| Ma card (old and Porcelán) | `EdzesFulActions` → the room → the cover |
| Rest-over notification, Lock Screen card, Live Activity link | `RestEndSignal.route` → `RitmusRouter.openWorkout` → both shells open Edzés → `resumeAsked()` |
| A workout resumed after the app was killed | `EdzesStore.readSession` (`workout.json`) → the room opens the cover |
| Atlas's chat „Indítom" (`edzes_indit:`) | `router.ownWorkoutStart` → Edzés tab → the cover |

## Screens

| Screen | Type | States |
|---|---|---|
| Lifting (a set to do) | `porcelainFace` · `.set` | loaded; no plan weight („Ehhez még nincs ajánlott súly…"); technique set next; top pause; challenge; skipped-today line; note / no note; photo with or without video |
| Rest | `.rest` | running, under 10 s (warm), ended (0:00, the buttons stay); verdict: record / above / on target / below |
| Technique step | `.techniqueRest`, `.leg` | short rest running; drop or mini set to log |
| Half reps | `.partials` | no best, best to beat, beaten (gold) |
| Three questions | `.debrief` | with the rest still running behind; last exercise („Mentés · edzés vége") |
| Nothing left | `.finish` | shown after 0,8 s |
| Note sheet | `pNoteSheet` | empty, with text, keyboard up |
| Set correction | `pEditSheet` | |
| „…" menu | `pMenuSheet` | „Egy szettel kevesebb" only when allowed; sets left or none |
| „Mit csinálsz helyette?" | `pPickSheet` | list; nothing to switch to |

Offline: the player never waits on the network except the swap (old sheet, its own „nincs net" line); every other
write goes to the outbox exactly as today.

## Parity list (85 / 85 elöl, ahol ma van · 0 ajtó mögött · 1 elhagyásra javasolva)

Header 1–5 · lifting 6–26 · rest 27–33 · technique 34–40 · half reps 41–45 · questions 46–55 · nothing left 56 ·
toasts 57 · note sheet 58–62 · correction 63–65 · menu 66–77 · pick 78–80 · doors to old sheets 81–85.

| # | Today | Porcelán |
|---|---|---|
| 1 | minimise chevron „Kis méretre — az edzés tovább fut" | `PCRoundButton` chevron, same label |
| 2 | „Edzés" | same, Outfit |
| 3 | „N perc · d / t szett" | same (**elhagynám: „· d / t szett"**, see below) |
| 4 | „…" „Mit csinálunk ezzel a gyakorlattal?", off with no exercise | `PCRoundButton`, same |
| 5 | set strip: done, current, skipped, record gold; label „d / t szett kész" | `PKozbenStrip` in a groove, same colours' meaning |
| 6 | exercise photo | rounded on a white seat |
| 7 | photo opens the technique video, play badge, „Technikavideó megnyitása" | same, teal play badge |
| 8 | exercise name | Outfit 24 |
| 9 | today's technique / challenge sentence | `PKozbenHeadline`: builder mark, challenge = clay flag |
| 10 | „left out today" line | `PKozbenSkippedLine` |
| 11 | note row → note sheet | raised row, clay journal |
| 12 | top pause sentence | well, clay clock |
| 13 | weight scale: drag, neighbours, type, plan dots and half-lit ticks | `PKozbenScale`, same maths |
| 14 | reps scale | same |
| 15 | „· terv" / „· előző" beside the label, number quieter | same |
| 16 | reserve stepper 0–5+ | `PCStepper` (VoiceOver adjustable) |
| 17 | „A terv erre a szettre" / „Különleges szett jön", „n. szett / N" | same, clay chart / spark |
| 18 | „csúcsod" best in gold | same, clay medal |
| 19 | no recommended weight line | same |
| 20 | plan chips súly · ismétlés · tartalék | wells |
| 21 | one bar per set | same, rose |
| 22 | table head # Kg Ism. Tart. | same |
| 23 | done rows: values, verdict mark + word; tap → correction | raised rows (tappable), same words and labels |
| 24 | the row he is on („most"), waiting rows („hátra"), special set dashed | pressed in with the rose rim; flat; dashed rose + clay spark |
| 25 | technique notes under rows, challenge flag | same |
| 26 | primary „Kész · a terv szerint" / „Kész az 1. szett" / technique labels | `PKozbenButton` 60 pt, same labels |
| 27 | rest scene `szunet` beside the clock | same (`PCBeside`) |
| 28 | „Pihenő", the clock, draining tick bar, warm under 10 s, label | `PKozbenRestBar`, ticks in a groove |
| 29 | verdict card: mark, „3. szett · 80 × 8", verdict / record title, sentence | lead card in the rose, clay medal for a record |
| 30 | the sets | same table |
| 31 | „Következik · n. szett / N", name · plan, photo | well |
| 32 | „+30 mp" | raised capsule |
| 33 | „Tovább ›" | teal capsule |
| 34 | exercise head on the technique step | white card |
| 35 | step card: lines, current lit, short rest countdown and bar | lead card in the rose |
| 36 | „Elég volt · befejezem" + „Kezdem ›" | same |
| 37 | step scales | `PKozbenScale` |
| 38 | drop % line / mini set limit line | same |
| 39 | „Megvan a drop" / „Megvan a mini szett" | same |
| 40 | „Elég volt · befejezem a sorozatot" | same |
| 41 | half reps overline, title, explanation | same, clay flag on a challenge |
| 42 | the wheel: drag, tap a faint number, VoiceOver adjust | `PKozbenWheel`, same maths |
| 43 | „új csúcs" / „a csúcsod N" / „még nincs csúcsod" | same, clay medal when beaten |
| 44 | „görgesd felfelé minden ismétlésnél" | same |
| 45 | „Most nem megy · kihagyom" / „Megvan: N félismétlés" | same |
| 46 | „X kész" + record pill | same, clay medal |
| 47 | „Hogy ment?" | Outfit 30 |
| 48 | half-rep line (record gold) | same |
| 49 | rest bar while the rest still runs behind | same |
| 50 | the sets | same |
| 51–53 | Pumpa · Ízületi fájdalom · Akarunk még? with their choices | lead card; raised choices, the chosen pressed in, in the rose |
| 54 | note row „Jegyzet a következő alkalomra" | raised row, clay journal |
| 55 | „Mentés · tovább" / „Mentés · edzés vége" | same |
| 56 | „Minden gyakorlat végére értél." + „Lezárom az edzést" | same |
| 57 | the player's toasts | the same toast |
| 58–62 | note: field, its line, Mentés, keyboard „Kész", close | `PCSheetPage` „Jegyzet" + scene `iras`, the name under the title, `PCSheetFoot` „Mentés" |
| 63–65 | correction: both scales, reserve, its line | `PCSheetPage` „Szett javítása" |
| 66–77 | menu: jegyzet, eligazítás, ma mást, mezociklusban is, rekordok, technika, +1 szett, −1 szett (when allowed), foglalt a gép, később, kihagyom, befejezem / lezárom | one tray of shelf rows with clay marks, „befejezem" on its own tray (was under a rule) |
| 78–80 | pick: muscle, name, progress · plan; nothing-to-switch line; order line | one tray of rows; well; sheet note |
| 81–85 | swap (and the gym from it), records, technique video, briefing | **today's sheets open** (rows 17, 19) |

**Elhagynám (1):** the „· d / t szett" half of the header line — the strip right under it draws the same count, and
VoiceOver still reads it from the strip. Kept in the first cut until he decides.

## Az én döntéseim

- Hue: the Edzés rose (`PCHue.load`). One rose lead card per screen: the exercise card (lifting), the verdict (rest),
  the step card (technique), the three questions (debrief). Everything else white.
- Gold stays the record's alone, drawn in the honey gold with the clay medal (today's rule); a technique set is the
  rose with the clay spark, no violet (no foreign hue).
- The one action colour (teal) for the big buttons, as everywhere in the new look.
- No character during the sets; the rest keeps its `szunet` scene, the note sheet `iras`, the pick sheet `terem` (all
  three show today with the switch on).
- Stand-in icons (no new picture): „Eligazítás" the clipboard, „Foglalt a gép" the dumbbell, „Lecserélem a
  mezociklusban is" the calendar. The drop / myo / half-rep marks stay the block builder's drawn marks.
- The light / dark choice is the app's own (as today).

## *Kész, ha…*

- [ ] Parity: rows 1–85 reachable with a still or a test; row 3 as he decides.
- [ ] Switch off: today's player unchanged (app tests pass; one still).
- [ ] Entries: Edzés page, Ma card, resume after kill, notification / Live Activity route, chat start land on the new face.
- [ ] Looks: light and dark; largest accessibility text on the entry row; smallest iPhone; Reduce Motion; rest
      running / ended; keyboard over the entry; offline (no network, sets still log).
- [ ] VoiceOver: every control labelled, the strip, the scales, the stepper, the set rows, the wheel.
- [ ] Canon: one rose card a screen, clay icons through `PCSymbol`, drawn controls; `elso-valtozat.md` §3 ticked.
- [ ] Gates: `xcodebuild test` BoopKit and Boop; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 18 kész (+ notes on rows 17 and 19), `kanon.md` §10 (none new expected), `docs/features/boop-ios.md`,
      roadmap + milestone, decision in `14-decisions.md`, `docs/IZLES.md` if he rejects something.
- [ ] Shipped: fresh-context review (most capable model), merged `--no-ff`, pushed; the coordinator installs on the phone.

## Amire most adsz engedélyt

- Merge to main and push (no server change, no data change, no deploy).
- Picture budget: **0 dollár** (no new picture; the ledger stays where it is).
- Files another issue owns: none (`WorkoutPlayer.swift` and `VKScale.swift` are not owned by a running issue).
- The phone install is the coordinator's, on his word.

## Eredmény (2026-12-21)

- Owner OK: **„mehet végig"** (typed in this session, after five correction rounds). Decision #296.
- Rounds (all applied): the plan card's set-of line and „csúcsod" off, then the whole plan card off; the verdict as an
  arrow and one sentence (the old two lines could contradict: weight above plan, reps on plan); weight · reps · reserve
  in one row with one neighbour each; records / note / technique as small doors under the name, the two swaps as one row,
  ±1 set as a stepper; „Foglalt a gép" and „Később" as one door. Parity after the rounds: every control, route and state
  reachable; dropped on his word: the plan card (set-of line, „csúcsod", chips, strip, „nincs ajánlott súly") and the
  verdict's eyebrow and second line (VoiceOver keeps them).
- Review (fresh, most capable model) fixes: note / records / technique in the menu where the head is not on screen (rest,
  questions, half reps); the weight sized to its room; no toast behind the sets stepper; the reserve clears the source tag.
- Checked: light and dark, the five states, the sheets, largest text (scales stack, table capped at xxxLarge), iPhone SE,
  a record in dark, switch off, the Edzés hero entry. Not checked live: resume after kill and offline (the preview user
  keeps no `workout.json`; both are the untouched store's), Reduce Motion by eye (the rest bar drops its animation).
- Gates: app tests 1 311 / 1 312 (the known `EsteFlowTests.heardOnThePhoneIsSentAsText` flake, `mezo-r36n9.501`);
  BoopKit 2 197 with five timing tests failing in the parallel run and passing alone (39 / 39); `PEdzesKozbenTests` 1.

