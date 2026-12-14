# Parity: Test page (Menta) vs audit 05

Files: `ios/Boop/Menta/Test/MentaTestPage.swift`, `MentaTestParts.swift`, `MentaWeightSheet.swift`.
Data pipeline unchanged: `bodyInputs` -> `testState` over `VitalsStore`, `SulyStore`, `TestadatokStore`, `MorningStore` brief.

| Function (audit) | Now |
|---|---|
| Hero tone/verdict (`testHero` headline + sentence), off-chips, loading skeleton | MTHero (lead "A tested ma:"/"aznap:", headline, sentence, red chips for off items, MTSkeletonSlab while loading). Tone is the ground's (no per-state panel). |
| Body figure | `MTArt.figure(sex: testadatok.profile.sex)`; nil -> neutral mannequin |
| Dial normal/checked | Egészségfigyelő slab: MTRing "N/M" + words (only with `hero.dial`) |
| "Kapcsold össze" + connect cover | hero primary pill when `hero.connect`; plus MTProblem in the monitor slab; `.connectCover` on page root |
| Alvás scene (last night, times, status, score, 14 nights + band) | tile (7:12 ó, status chip) -> `onSleep` with `.vkZoomSource(room alvas)`; fold "Alvás" holds status, score, times, 14-night columns, usual band text |
| Alvás "Rögzítés" | fold button -> `openPick(.quick(.sleep))`; also hero pill when the night is missing today |
| Súly scene (trend kg, pace+arrow, goal, latest + delta, toGoal, note, 30-day series) | tile -> `onWeight` (zoom source suly); fold "Súly": price tag + pace delta, latest line, toGoal, series spark (was dead data), offline note |
| Súly "Mérés" | fold button + hero pill when no weigh-in today -> new Menta weight sheet (same `captureWeight`) |
| Testadatok scene (base, goal pill, source line, 12-week spark, footnote, loading, intro) | tile -> `onTestadatok` (zoom source testadatok); fold with all of it |
| Testadatok primary (wizard vs open) | fold pill: `testBodyScene.wizard` ? wizard cover : `onTestadatok` |
| Wizard cover (Rutin split) | same `fullScreenCover`: `RutinWizardCover` if `RutinFeature.enabled` + hub, else `TDWizard` |
| Nudge card, answers, UserDefaults key | MentaTestNudge, same `TDNudge.shouldShow/key`; `-previewTestadatok nudge` kept |
| 3 metric groups, empty text, value/unit/status/series/band, a11y labels | rails of MentaTestTrendCard (spark, usual range, status chip, builder's accessibility label); group without measurement -> MTEmpty with the group's text |
| Week strip marks | weigh-in days (`suly.snapshot.logs`) as marks in MTPage |
| Past day (calendar/strip) | shared `MentaDay`; `pick(key)` keeps the old logic (past brief fetch, `bodyInputs(past:)`) |
| Calendar sheet | MTPage's |
| weightTick refresh, foreground reload, load triggers | kept as-is |
| Weight sheet: 30-250 kg, 0.1 step, typed comma value, Ma/Tegnap/Másik nap (7-day window), hint, "Rögzítem", failure texts, `quick.weightKg` memory, outbox offline-first | MentaWeightSheet; success shows the toast text on the pill for ~1 s, then closes (no shell toast available) |
| Pull-to-refresh | none (as before) |

Debug flags: `-mtab test`, `-previewTest default|off|empty|nohealth`, `-previewVitals`, `-testDay yyyy-MM-dd`, `-mtWeight YES` (opens the weight sheet), `-mtScrollY`, `-mtCalendar YES`.

## Checked in the Simulator (shots/test/)
light-top, light-scrolled, dark-top, dark-scrolled (`-previewTest default`); light/dark weight sheet (`-mtWeight YES`); off state (`-previewTest off`); no Health (`-previewTest nohealth`, file saved, not re-inspected); past day (`-testDay 2026-12-10`).

## Not checked
Real save of a weight (preview has no outbox: the failure line path only by reading), the `was`/delta row in the sheet (preview Súly snapshot is nil), keyboard entry, Másik nap date picker, empty/learning mode (`-previewTest empty` not shot), Dynamic Type at accessibility sizes, VoiceOver, wizard/connect covers, the nudge card, tile zoom transitions (need taps), real-store path (preview mode uses `TestState.preview` only for `-previewTest`; default shot used the invented PreviewVitalsReader).

## Gaps / notes
- Hero headline can run to 5-6 lines for the "off" state (the builder's own sentence).
- Usual-range bands are text only ("Szokásos: a-b"), not drawn on the spark; the night bars have no band strip.
- The metric-tile object overflows the tile's top right (kit behaviour).
- Kit gap worked around with page-local views: trend card with spark, nudge slab, chip row.

## Text cut (2026-12-14)

| Words removed | What says it now | VoiceOver |
|---|---|---|
| Hero sub-sentence („9 mért érték, mind a saját szokásos sávodban.") when the ring exists (kept for empty / no-data states) | the Egészségfigyelő ring 9/9 below | hero title + ring label |
| Hero chips naming the off values (off state, 5–6 lines → 4) when the headline already names them | the headline | headline |
| Alvás tile chip „Normál" / „Rövidebb a szokásosnál" | `MTGauge`: last night on the 14-night scale with the usual band, colour = under / in / over | gauge label = the status text |
| Súly tile chip „−0,3 kg / hét" | arrow chip (direction) + bare „0,3/hét" | „Trend: −0,3 kg / hét" |
| Testadatok tile „Kész" / „N hiány" | `MTStateMark(.done)` / warn chip with the bare number | „Kész" / „N adat hiányzik" |
| Alvás fold subtitle „Tegnap éjjel: 7 ó 12 p" (the tile shows it) | nothing (kept only for „Nincs éjszaka") | fold title + open content |
| Egészségfigyelő caption „9 mért érték · a saját szokásodhoz mérve" | the ring | ring label (now „a saját szokásos sávodban") |
| Trend cards „Szokásos: a–b" + status chip | `MTGauge` over the last value, usual band marked, colour = under / in / over (chip kept only without a band) | card label + „szokásos: a–b" |

Buttons that became icons: Alvás „Rögzítés" → plus, „Részletek" → chevron.right (both folds), Súly „Mérés" → plus, weight sheet „Rögzítem" → primary checkmark (busy spinner and saved pill unchanged; `startFromLast` untouched).

Kept on purpose: Súly fold „Cél: 78 kg · fogyás", „Még N kg a célig" (the model has no start/goal numbers, so no progress gauge), Testadatok footnote, the weight sheet's hint line (outside the allowed edit).
