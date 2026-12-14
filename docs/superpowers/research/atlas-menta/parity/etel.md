# Parity — Étel (Menta) vs. Kaja page (audit 02)

Files: `ios/Boop/Menta/Etel/` — `MentaEtelPage.swift` (page), `MentaEtelModel.swift` (store wiring, a port of `KajaRoot`'s),
`MentaEtelBits.swift` (meal card, job card, goal/factor rows), `MentaEtelRoutes.swift` (pushed pages + the new energy ledger).
Redesigned detail: **Napi energia** ledger page (`MTDetailPage` + `MTLedger`, zoom from the energy block). A Menta meal page was NOT built:
a meal card opens the existing `MealDetailPage` (edit, delete+undo, glucose, coach words, photo all intact).

| Function (audit) | Now |
|---|---|
| Day word / score / summary sentence (server) | Hero lead + title + body text (`KVModel.dayWord/summary`, locked/no-data captions kept) |
| Energy eaten vs goal | Hero `MTPriceTag` (value, struck goal, "még N" / "N fölött"); nil → "–" |
| Week strip, calendar, day select | `MTPage` header + shared `MentaDay` → `KajaStore.select` + `EtelStore.loadDay/loadWords`; week score dots as marks |
| Pull to refresh | `MTPage(onRefresh:)` → `reload()` |
| Stale banner | `MTProblem(.offline)` with „Újra" |
| Load error / offline with no cache / skeleton | `MTProblem` + `MTEmpty` / `MTSkeletonSlab`; `ReviewSwitch.holdLoading` honoured |
| Dial tap → score page | "Pontszám" metric tile → `KajaScorePage` (existing) |
| Minőség / Vércukorhatás cards | Metric tiles (not tappable, as before) |
| AI job cards (waiting/ready/failed/photoWaiting), discard dialog, ready drawer | `MentaEtelJobCard`, confirmation dialog, `KajaReadyDrawer`; actions via `MentaEtelModel.cardAction`; `watchJobs` 2 s / 15 s |
| `ritmus.mealDraftsTick`, `shellMealTick` | `.task(id:)` refreshJobs, `.onChange` reload |
| scenePhase background/active, new-day rollover | background → finishInBackground; active → flush + re-show day |
| Search door | Doors rows Keresés / Receptek / Kamra → `KajaSearchPage` (recipe page, pantry page, "+" log all wired) |
| Heti menü / Bevásárlólista | Doors → `ShellPage.room(.fuel, sub: menu/list)` (shell mounts `KajaRoot(start:)`); status lines from `EvadMenuStore`; hidden when `HiddenAreas.isHidden(.menu)` or no season |
| Goals card + goals page + editor | "Kaja-célok" fold (all groups, bars, "N / M teljesült", limits turn berry) + "Célok megnyitása" → `KajaGoalsPage` (editor, `setKajaGoal`) |
| Makrók g/% | Energy-and-macros slab with `MTSegment`; same 4/4/9 share formula |
| Nettó energia | Energy block → ledger page (eaten, burned, net; "nincs mozgásadat" when no burned) |
| Glucose day curve | "Vércukorhatás ma" fold, `MTSpark` of `glucoseDayCurve` (no per-meal dot colours, no legend) |
| 24 quality factors + factor page (63-day history) | "Minőségi tényezők" fold, all factors listed (missing dimmed "–"), tap → `KajaFactorPage` |
| Hour timeline with "+" per hour | Meal rail (cards with photo/object, score chip, kcal). The per-hour "+" is NOT kept: the composer's own time row sets the time; past day logs at 12:00 of that day |
| Meal page, delete+undo toast | existing `MealDetailPage`, `MealUndo`, `vkToast` on page and on pushed pages |
| Floating "+" / capture panel | Shell bar "+" (shell); in-page tiles Fotó, Szöveg, Vonalkód, Recept, Kamra, Szokásos, Ital via `\.openMeal`, Víz via `\.openPick(.quick(.water))` |
| Meal moment (reward sheet) | `.mealMoment` on the page for job-card saves; shell's own for composer saves |
| Recipe / pantry pages, "Eszem", "Pontosítom" | existing pages, 450 ms gap before composer / refine sheet |
| Orphans resurfaced | Érzékenységek (`SensitivitySheet`), Kímélő mód (`SkipSheet`), Étrend (`DietSettingsSheet`), Napi ritmus (`RhythmSheet`), Étrend-kiegészítők (`SupplementEditSheet`), pantry add by barcode/label/link/manual (`PantryAddSheet`), "Kérdezd Atlast" (chat) |
| Coach words per meal | `MTAtlasNote` of the latest meal that has a verdict |
| Future days | Not allowed (`allowsFuture` off); planning lives in Heti menü |

## Checked in the Simulator
Launch args: `-mtab etel [-boop.appearance light|dark] [-mtScrollY N] [-etelFolds YES] [-etelOpen ledger|score|goals|search|meal|factor|diet] [-etelDay empty]`.
- light-top, light-scrolled (folds open), dark-top, dark-scrolled, empty day (locked, "–" everywhere) — seen, fixed once (hero text crowding, clipped energy block, photo overflow).
- Ledger page light and dark: shots taken; the light one caught the push transition mid-way (header overlay mid-page), content itself reads correctly.

## Not checked
Any tap flow (composer from tiles, pushed Kaja sub-pages, meal page, search, goals editor, all sheets, g/% toggle, discard dialog), past-day navigation,
job cards (no preview fixture), stale/offline banner, weekly-menu doors (need a season), Dynamic Type at largest sizes, VoiceOver, Reduce Motion, smallest iPhone width,
dark ledger (shot taken, not reviewed), factor fold content.

## Known gaps
Per-hour timeline "+"; per-meal glucose dots and legend; net-energy dial (`KVNetScale`); `weekAvg` still not shown; orphans not resurfaced:
Hét week view, day-plan windows with Megeszem/Kihagyom, day curve vs plan, recipe import / workshop / „Ezt főztem", drinks list, water chips.
Pushed existing pages keep the old (Vilagos/Étel) look by design. Not built: a Menta meal page.

## Text cut (2026-12-14)

| Words removed | What says it now | Where the words live (VoiceOver) |
|---|---|---|
| Hero sentence „Legtöbbet ad: X. Legtöbbet von le: Y." | two chips: up arrow (leaf) + factor, down arrow (berry) + factor | chip labels „Legtöbbet ad / von le: …" |
| „még 580" under the kcal price tag | `MTGauge` eaten vs goal (leaf, berry when over); over-goal chip = arrow + bare number | gauge: „Még 580 kcal a napi célig" / „N kcal a cél fölött" |
| Hero sub-lines „Még nem rögzítettél ma." / „Erre a napra nincs rögzítés." / „Kevés rögzítés…" | dropped (lead + title say it) | – |
| Pill „…erre a napra" | same pill, `calendar` symbol on a past day | – |
| Tile captions „jó nap", „zárva", „nincs adat" | Pontszám: gauge 0–100; lock mark when locked; nothing when no data | gauge / lock label |
| „9 pozitív tényező" | Minőség: gauge of the server's quality fraction | gauge label |
| „1 várható kiugrás" / „nem volt nagy kiugrás" | Vércukor: peach arrow chip with the number / green check mark | chip / mark label |
| „Erre a napra kerül" (capture head) | calendar symbol next to „Rögzítés" on a past day | symbol label |
| „3 rögzítve" | „3 · 1 200 kcal" | – |
| Empty-meals hint „Fotóval, szöveggel…" | dropped (capture tiles are right above) | – |
| „nincs mozgásadat", „evett / égetett" | fork.knife and flame icons with the numbers | „N kcal evett / égetett" |
| Macro row legend „cél 140 g" | the bar itself | row value „… , cél N g" |
| Fold lines „teljesült", „tényező ma", „becsült · jó", „Étrend, ritmus…" | bare „N / M", bare count, none | – |
| Door and settings row sublines | removed (titles name them); menu/list status lines kept (only carrier) | – |
| Atlas link „Az étkezés oldala" | „Részletek" | – |
| „becsült görbe, nem mérés" | „becsült" | – |

Buttons turned into icons: job card Megnézem (`chevron.right`), Elvetem (`xmark`), Újra (`arrow.clockwise`), Fotó feltöltése (`arrow.up`); „Célok megnyitása" (`chevron.right`). Primary hero pill and capture-tile labels kept (they name the mode). Ledger detail has no save buttons.
