# Atlas — Menta: information architecture, before → after

Baseline: `origin/main` `ebdd02570` (the shipped app: four tabs Ma · Napló · Edzés · Test, „+", „Kérdezd Boopot").
After: the Menta frame on `spike/atlas-menta`. Per-page function maps (every control and datum of each page, with
where it lives now and how it was checked) are in [`parity/`](parity/). This file is the map of the whole.

## 1. The frame

| Before | After | Why |
|---|---|---|
| 4 tabs: Ma · Napló · Edzés · Test (system tab bar) | **5 equal tabs: Ma · Étel · Napló · Edzés · Test** (`MTNavBar`) | addendum §19: food is a main page, not a room under Ma |
| Kaja = a room pushed from Ma's carousel (`KajaRoot`) | **Étel = its own tab**; Ma keeps only the food card in „A mai napod", which switches to the tab | the question „hogyan eszem?" deserves a home; one entry point per function |
| „Kérdezd Boopot" accessory above the tab bar | **Atlas coin in the bar**; folds into the „Kérdezd Atlastól" field with the mic on scroll | addendum §21; the AI is one tap away on every page and grows when there is room |
| „+" floating button | **„+" in the bar**, always visible, same capture panel | addendum §21 |
| Each page its own date control: Ma calendar sheet (`pastDay`), Napló own day (`selected`), Edzés own (`fulDay`), Test own (`pastDay`), Kaja store | **One shared day** (`MentaDay`) driving all five pages; one week strip and one calendar in the shared header | addendum §20: the selected day is synchronised across pages |
| Page heads: each page its own hero/head with title, date, account | **One header row** (wordmark, calendar, settings) + week strip; no page title or date line (owner rule 2026-12-13) | addendum §20 + the owner's correction |
| Tab bar minimises on scroll (system) | Bar folds on scroll (own spring morph, interruptible, Reduce Motion = fade) | addendum §21–22 |
| Pushed pages per tab (`ShellPage`) | **Unchanged** — the same `ShellPage` routes, plus `MentaRoute.score` for the redesigned score page | parity: no deep page lost |
| Shell presentations (capture, account, check-in / evening covers, meal composer, quick sheets) | **Unchanged**, hung by `ShellView` as before | parity |
| Router destinations (notifications, deep links, `openDestination`) | Same `shellPlace(for:)`; `fuel` without a sub-page → the Étel tab; `chat` → pushed chat | parity |

Switch: the Menta frame is on by default on this branch; `-look eredeti` launches the original shell for comparison.

## 2. Page roles and layers (Glance / Explore / Deep)

| Page | Question | Glance (3 s) | Explore (same page) | Deep (pushed / sheet) |
|---|---|---|---|---|
| Ma | Mit kell ma tudnom? | hero sentence + next step; three score tiles | problem · Atlas message · weekly card · „A mai napod" rail · habits · Rutin · experts · timeline | score pages (Menta), Étel/Edzés/Test tabs, A heted, Heti tanulás, Szokások, Rutin, Szakértők, chat |
| Étel | Hogyan eszem? | food verdict, energy as price tag, „Étkezés rögzítése" | macros, meals rail, capture tiles, factors, doors | meal page, recipes, pantry, menu, shopping list, search, settings |
| Napló | Hogyan vagyok? | the day's state + check-in / evening close | numbers vs own average, journal, marks, water, catch-ups, A heted, week | journal sheet (Menta), check-in / evening covers |
| Edzés | Mit edzek? | today's card + start / continue / result | week plan, block progress, muscle load, sport, doors | player (unchanged), workout preview, other day, custom workout |
| Test | Mit mond a testem? | body figure + verdict + due log | Alvás · Súly · Testadatok tiles, health watch, three trend groups | weight sheet (Menta), Alvás, Súly, Testadatok pages |

## 3. Moves (functions that changed place)

| Function | Before | After |
|---|---|---|
| The food page | Ma → carousel → Kaja room | Étel tab (Ma's food card switches to it) |
| Day selection | four separate controls | shared header (strip + calendar + „vissza mára") |
| Account / settings | Ma hero's account button | settings button in every page's header row |
| Check-in / evening close | Ma: only inside the Szakértők card; evening close had no entry on Ma | Ma hero pill when due (morning before 12, evening after 18) + Napló hero; covers unchanged |
| Score rings | three dials in Ma's hero | three tiles under the hero; tap → Menta score page (zoom) |
| Boop's message | full-width scene under the hero | `MTAtlasNote` (Atlas's message, „Beszéljük meg" → chat) |
| Steps | inside the Sport slide | own card in „A mai napod" (same data) |
| Rutin card / Rutin scene | two different cards | one Menta card that grows the weeks' road, weight trend and three numbers when active |

### Page-level moves (summary; every row in detail in `parity/<page>.md`)

| Page | Function | Before | After |
|---|---|---|---|
| Étel | The whole food room | a room pushed from Ma (inner tabs, own header) | the second main tab; capture tiles, meal rail, folds and doors on one page |
| Étel | Day energy and macros | in-page block + net-energy dial | energy as a price tag in the hero; tap the macro slab → new **Napi energia** ledger page |
| Étel | Capture modes | composer sheet + per-hour „+" timeline | eight capture tiles (Fotó, Szöveg, Vonalkód, Recept, Kamra, Szokásos, Ital, Víz) into the same composer; the per-hour „+" is gone (the composer's time row covers it) |
| Étel | Settings (Étrend, Ritmus, Érzékenységek, Kímélő mód, Kiegészítők, pantry add) | room settings sheet | „Beállítások" fold at the bottom of the page, same sheets |
| Napló | The day's four check-ins | timeline rows | one slab „A nap négy bejelentkezése"; missed ones get „Pótlom" (same catch-up cover) |
| Napló | Journal line | old `JournalSheet` | new **Egy sor a napról** Menta sheet (same save call, same fields); the „+" sheet still opens the old one |
| Napló | Day marks (water, coffee, alcohol) | separate rows | „Jelölők és víz" slab with steppers (same 7-day write rule) |
| Edzés | Week strip and calendar | the room's own strip + calendar sheet | the shared header (one day for all pages); the room's calendar with movement-day marks is no longer reachable (gap) |
| Edzés | Load dials | two dials | two tiles + „Terhelés a héten" fold with the bands |
| Edzés | Muscle load | body figure map | bars per muscle with the gym / sport share (no figure: an AI illustration must not act as a muscle-load map) |
| Test | Alvás / Súly / Testadatok scenes | three separate scenes | three tiles (zoom to the same rooms) + three folds with everything the scenes showed |
| Test | Weight entry | old sheet | new **Súly rögzítése** Menta sheet (same offline-first save) |
| Test | Body figure | none | a figure in the hero chosen from the profile's sex (never from name or photo); neutral when unknown |

