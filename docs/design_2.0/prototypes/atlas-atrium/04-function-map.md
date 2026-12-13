# ATLAS · Atrium — before → after function map and parity audit

> Baseline: `origin/main ebdd02570` (the four-tab Világos shell). After: branch `spike/atlas-atrium`.
> The rule of the build: the Atrium pages are **faces** over the existing glue. Every store, load, sheet, cover, pushed
> page and action is the baseline's; the Atrium changes where things stand and how they look. Source audits:
> `audit/01-shell-ma-capture.md`, `audit/02-etel.md`, `audit/03-naplo-edzes-test.md`.

## 1. Shell

| Before (Világos) | After (Atrium) | How |
|---|---|---|
| 4 tabs Ma · Napló · Edzés · Test (system tab bar) | 5 equal tabs **Ma · Étel · Napló · Edzés · Test** in the Atrium dock | `AtriumShell`, system `TabView` kept (bar hidden) so every tab keeps its `onAppear` refresh and stays mounted |
| Kaja was a pushed room (from Ma's card, the chat, notifications) | **Étel is a tab**; every fuel-room request (`shellPlace` → `.room(.fuel)`, chat names `etel`/`menu`/`lista`) selects it, the menu / list start is handed over | `AtriumShell.open`, `goEtel` |
| „Kérdezd Boopot" accessory bar + separate „+" tab | Atlas entry (orb) + separate „+" circle beside the dock; on scroll the dock folds into the active tab's icon, Atlas becomes the long **„Kérdezd Atlastól"** field with a mic, „+" stays; tap the icon or scroll up to restore | `AtriumBar`, `AtriumChrome.scrolled` |
| Each page drew its own head: calendar button, title, date, its own week strip | **One header** on all five pages: ATLAS · calendar · settings, and **one shared week strip** with page-specific marks; no title or date line | `AtriumHeader`, `AtriumWeekStrip` |
| Each page had its own selected day (Ma `pastDay`, Napló `selected`, Test `pastDay`, Edzés `fulDay`, Kaja `store.date`) | **One shared day** in the shell; every page follows it with its own existing pick function, so its rules stay (Edzés may look ahead; the others snap a future day back to today) | `AtriumChrome.day`, each face's `follow()` |
| Account button on Ma (person icon) | Settings (gear) in the header on every page → the same account sheet | `openAccount` |
| Rooms, score pages, chat, Testadatok, A heted pushed on the tab's stack | unchanged, same zoom transitions; the header and bar step aside while a page is pushed | `shellPage`, `chromeShown` |
| `MorningTriggers` on the shell | unchanged (on `AtriumShell`) | |
| Shell-level sheets, covers, capture panel, toasts, meal moment | unchanged (`ShellView`) | only the shell inside it is switched |
| `-vtab ma|naplo|edzes|test` | `-vtab ma|etel|naplo|edzes|test`; `-atrium NO` = the baseline shell and colours | DEBUG |

## 2. Pages

| Page | Glance (hero, glass) | Explore (floor) | Deep dive (unchanged pages) |
|---|---|---|---|
| **Ma** | the window with the day's sun; one slab: Terhelés · Regeneráció · Alvás as arch dials with their captions → score pages | Atlas's sentence (serif) + brief + „Beszéljük meg" + „Atlas a tegnapodról"; then `maSections` exactly as before: Rutin card, problem, Szakértők, Szokások, Heti tanulás / A heted, Rutin scene, „A mai napod" carousel, Idővonal; empty state | score pages, chat, Rutin page/wizard, Szokások room/wizard, A heted, Heti tanulás, day review sheet |
| **Étel** | slab: energy arch (eaten / frame / burned) + protein · carbohydrate · fat levels; small slab on the arch's shoulder: the day's score (locked state kept) → score page | summary sentence, offline chip, analysis cards, Minőség · Vércukorhatás, search door, weekly menu + list, Kaja-célok, Makrók (g/% toggle), Nettó energia, glucose curve, 23 quality factors, the hour grid with „+" per hour | search (Mind/Receptek/Szokásos/Kamra), goals, score, factor pages, meal/recipe/pantry pages, menu, list, composer |
| **Napló** | slab: the four moments as four arches (filled when answered with the energy given, gold „Most", „Pótlom" for a catch-up) + „n / 4 pillanat kész"; taps = the scene's buttons | „Atlas a napról" (past days), the four-scene with every answer, day averages carousel, A heted row, Kézi rögzítés (víz +2 dl, koffein, alkohol steppers, kiegészítők, sport), journal with keyboard save, Automatikus rows | check-in, evening close, catch-up covers, quick sheets |
| **Edzés** | slab: today's session (label, name, focus, facts, progress, Indítás / Folytatom / Megnézem a mai eredményt, Másik nap · Aznapi mozgás · Mégis a mai napot csinálom); shoulder button „Mi van a termemben" | block card or build card, free workouts, the week carousel (Kardió · Izom · Sport), muscle load | player, block builder, year plan, sport room, records, settings |
| **Test** | slab: Alvás (score dial, last night, times) → Alvás room · Súly (trend kg, month spark, pace) → Súly room · Egészség (normal / checked, how many differ) | sleep / weight / Testadatok scenes, Egészségfigyelő card (with „Kapcsold össze"), the nudge, the three group carousels | Alvás, Súly, Testadatok és célok, wizard |

**Duplication check.** Ma keeps only the Kaja card of „A mai napod" (score + link), which now selects the Étel tab;
no nutrition detail is repeated on Ma. Napló's hero repeats the four moments' *states* at a glance; their answers
and the full scene stay on the floor (progressive disclosure, not a second source).

## 3. Data and rules

- No new data source, request, model or rule. Every number on a hero comes from the existing builders
  (`dailyScores`, `KVModel`, `DayFour.build`, `EdzesFulModel`, `TestState`); nothing is recomputed.
- Day marks are read from what each page already has (Étel's week scores, Napló's ledger entries, Edzés's week marks,
  Test's weigh-ins); Ma has none (it never had a per-day mark).
- Atlas Intelligence (adaptive dashboard, living interface, generative blocks, twin, discoveries, agent actions, vision,
  experiments, review): nothing of it is built or mocked. The room leaves the places for it: the window's view and the
  sun can carry `dayPhase` / `visualMood`; the hero zone of each page is where an adaptive module or a generative block
  would stand (at most three instruments); Atlas's voice block on Ma is the natural home of a rationale and
  `fallbackText`. Wiring it needs its contracts on main first (branch `feat/atlas-intelligence`), behind a flag.

## 4. Checked and not checked

Evidence and screenshots: `06-handover.md` §Verification.

- **Checked on screen:** every shell function in §1 (five tabs, Atlas entry, „+", account/settings, calendar, day
  pick, bar fold and restore, header fold), the five page faces with their hero data, a pushed detail page, loading
  skeleton, past-day state, light and dark, the baseline switch, a 375-pt-wide iPhone.
- **Checked by tests:** the app's 1094 automated tests and the kit's tests pass unchanged (no test was removed or
  edited).
- **Checked by reading the code:** every page's floor still renders the baseline's sections in the baseline's order
  (the face only replaces the hero and moves the today card into it on Edzés); every route in `ShellView` still
  resolves (`openScreen` names, router destinations, score/chat/rooms).
- **Not checked:** VoiceOver by ear, accessibility text sizes, Reduce Motion run, a real device, live server data.
