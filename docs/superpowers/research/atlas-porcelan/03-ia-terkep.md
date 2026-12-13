# ATLAS · Porcelán — information architecture: before → after

Base: `origin/main ebdd02570` (the shipping „Világos" shell: native tab bar Ma · Étel-szoba · Napló · Edzés · Test,
the „Kérdezd Boopot" accessory, „+" floating). Experiment branch `spike/atlas-porcelan`. Switch: `PorcelanLook.on`
(default on in this branch; launch argument `-porcelan NO` gives back the shipping face for comparison).

## 1. The frame

| Before | After | Why |
|---|---|---|
| Native `TabView`, five icons + text, iOS minimise-on-scroll | `PCNavBar`: one porcelain tray with **Ma · Étel · Napló · Edzés · Test**, the Atlas pearl, the teal „+" | Five equal main pages (addendum §19); one material with the content |
| „Kérdezd Boopot" bottom accessory | The Atlas pearl in the bar; folded it stretches into **„Kérdezd Atlastól"** + mic | One AI entry, always one tap away, separate from „+" |
| Scroll: tab bar shrinks (system) | Scroll down: the tray folds into the active page's icon, the pearl becomes the long field; scroll up or tap the icon: opens again (one interruptible spring; Reduce Motion: cross-fade) | Keeps the shipping behaviour, in the new material |
| Each page its own head: big title + date line (`VKPageHead`) + its own calendar button | **One header, one row, on every page**: ATLAS wordmark · (past day: „Ma" chip) · calendar · settings. No page title, no date line, not even on scroll (owner, 2026-12-13). Pinned; a porcelain shelf fades in behind it when content runs under | The owner wants the content or the day picker right under a very short header |
| Week strips: three different components (`VKWeekStrip`, `NaploWeekStrip`, none on Ma) | One `PCWeekStrip` right under the header on Ma, Étel, Napló, Edzés, Test; each page keeps its own marks (score rings, entry ticks, weigh-in marks, gym/sport) | Consistent date selection (§20) |
| Each page kept its own selected day; switching tab lost it | **One selected day app-wide** (`PCChromeState.day`, nil = today). Picking a past day on any page moves every page there; „Ma" chip returns all to today. Future days stay Edzés-only (the plan shows the week ahead) | „Ugyanaz a nap minden oldalon, ahol a szabályok engedik" |
| Account (person icon) | Settings (gear) opens the same account/settings sheet | The owner's words: „naptár ikon és beállítások" |
| Sub-pages: `vkPageBar` back + title | Compact one-row sub-page header: back · small wordmark · page action (e.g. info) | Sub-pages inherit a compact header (§20) |

## 2. Page by page

### Ma — „what to know today"
| Before | After |
|---|---|
| Three equal score rings | Hero on the plinth: **Regeneráció** as the big dial plate + Terhelés and Alvás tiles (raised = opens its detail; pressed-in on a past day = read-only) |
| Boop's message card | `PCAtlasNote` „Atlas üzenete" with time stamp and „Beszéljük meg" → Atlas chat; „Atlas a tegnapodról" row → day review sheet |
| Day carousel (Kaja · Sport · Egészség slides in a carousel) | „A mai napod" doors: **Étel** (full width: kcal so far / goal, macro bars) → opens the Étel main page; Mozgás and Egészség side by side |
| Timeline card | Porcelain rail with beads (planned = dashed), meal kcal/protein, sleep score |
| Problem banner, empty state, skeleton, Rutin, Szakértők, Szokások, A heted / tanulás scenes | Kept in the same order and visibility rule (`maSections`); the legacy cards keep their own face inside the Porcelán page (not redesigned in phase 1) |
| Score detail (`ScoreDetailPage`) | **Representative detail 1** — `PScoreDetailPage`: dial on the plinth, values as read-only wells, sum of signals as a tray, Atlas's reading, the score's timeline, trends as a free carousel |

### Étel — „how I eat" (was a room behind Ma; now a main page)
| Before | After |
|---|---|
| Reached from Ma's carousel / the Étel room route | **Fifth main page**; Ma keeps an Étel summary door that opens it; the pushed room route still works (back button in the header control slot) |
| Title + date line | Removed (one-row header); week strip with day-score rings |
| Dial + sentence | Hero tile: day score dial (nil/locked → „–" + unlock sentence) + the bowl object; tap → score page |
| — | New, today only: „Még hátra mára" (kcal and protein left, computed from the goals; no invented numbers) |
| Macros (fat, carbs, protein) | Three macro dials, order protein · carbs · fat; g / % chips |
| Net energy card | „Energia": evett, cél, égetett, nettó (nettó only with burn data) |
| Glucose curve, factors, goals, day grid with hour „+", search, weekly menu, shopping list, job cards | All kept (porcelain faces; the hour grid becomes a list + „Étkezés rögzítése órára" menu at accessibility text sizes) |
| Score page (`KajaScorePage`) | **Representative detail 2** — `PEtelScorePage` (same sections) |
| Search, goals, factor pages, ready drawer | Unchanged shipping faces (phase 1 boundary) |

### Napló — „how I am / what happened"
| Before | After |
|---|---|
| Hero + calendar | One-row header; week strip with entry ticks |
| „Boop a napról" | `PCAtlasNote` „Atlas erről a napról" (+ „Másnapra", chips) |
| Four-moment scene | Hero: journal object on the plinth + the four moment discs (done / missed with „Pótlom" / now / upcoming), check-in detail, „Most kitöltöm" |
| Averages carousel | Bare group head + `PCCarousel` of pressed-in pages (never inside a card) |
| Manual rows | Raised tray rows (Víz „+2 dl", Koffein/Alkohol steppers, Kiegészítők, Sport) |
| Automatic rows | Edzés = the one raised row (opens Edzés); Lépés, Kardió, Stressz, Kaja-pontszám read-only in a pressed-in well |
| Journal card | Pressed-in writing well, same focus/save; „Másik napra / Hozzáírás" opens **representative detail 3 (data entry)** — `PNaploJournalSheet` (same `captureJournal` save, Most / Tegnap / Másik nap chips) |

### Edzés — „what I train and how I progress"
| Before | After |
|---|---|
| Title + date + gym settings button | One-row header; gym settings („Mi van a termemben") as the header's page control |
| Today card | Hero: today's session with the kettlebell (rest day: moon; done/past: recovery hue), facts in a well, progress bar, **one teal primary** (Indítás / Folytatom / Megnézem) |
| Mezociklus, Szabadon, A heted (load dials + sport), Izmok terhelése | Kept: block bars tile; free carousel; A heted carousel; muscles with the body figure chosen from the profile sex (the accurate male muscle crops stay only for „M") |
| (week plan page was cut in .368) | **Representative detail 4** — expandable „A heti terv" tray: 7 days, each opens that day like the strip |
| Nap wait screens (loading, offline, not connected, syncing…) | Porcelán wait screen (same states and actions) |

### Test — „what my body data says"
| Before | After |
|---|---|
| Hero panel + scene carousel | Hero: the body figure on the plinth (female / male / neutral from the profile sex only) + a pressed-in grid of key readings |
| Egészségfigyelő | Read-only well with dial, off-chips, „Kapcsold össze" only when needed |
| Alvás, Súly, Testadatok scenes | Groups with tile doors and their log buttons kept separate (no nested buttons); the 30-day weight series is now drawn (`PCSpark`) |
| Trend card groups | Bare group heads + free carousels of read-only metric tiles |
| Súly room (from Test) | **Representative detail 5** — `PTestWeightPage`: scale object, 30/90-day trend, latest weigh-in, delta, body composition, last weigh-ins, „Súly rögzítése" (same sheet as the room's „+") |

## 3. Preserved routes and rules

- Every `ShellPage` push (room, A heted, Testadatok, score, chat) and every cover/sheet owned by `ShellView`
  (capture „+", meal composer, quick logs, account, check-in / este, reminders, weekly review) is unchanged.
- `RitmusRouter` destinations, „back to the workout" (`workoutAsked`), deep links via `shellPlace` still route:
  plain food room → the Étel tab; other rooms push on the current tab; the Súly room → the Porcelán weight page.
- Past-day rules kept: no actions on past score tiles, Napló marks writable only for today − 7…today, Edzés future
  days only in Edzés, Étel's strip tap on a future day now means today (the shared day is never in the future).
- Offline / cached-first behaviour, pull-to-refresh, toasts with undo, skeletons and empty/error states kept per page.
