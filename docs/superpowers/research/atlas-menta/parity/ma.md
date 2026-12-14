# Parity — Ma (MentaMaPage) + Menta score page

Replaces `MaPage` inside `MentaShell` (the old page stays on `main` and behind `-look eredeti`). Same stores, same
tasks and reloads, same presentations on the page root. Audit: `audit/01-ma.md`.

| Function (audit §2–§3) | Where now |
|---|---|
| Page head (title, date, calendar, account) | Shared one-row header (owner rule): Atlas wordmark · calendar · settings; „Vissza a mai napra" round button only when another day is picked. No title, no date line |
| Calendar sheet + `pick(_:)` | Shared header calendar + week strip (`MentaDay`, one day for all five pages). `pick` keeps the `ymd` race guard (`day.pickedKey` re-check). Future days are not selectable on Ma |
| Hero panel (phase greeting, forma headline) | `MentaMaHero`: lead „Jó reggelt, / Szép napot, / Jó estét," (past day: „Így telt:"), title = `maiCopy(brief, .forma).headline`, object by phase; one primary pill = the next step |
| Next step (new, from existing routes only) | before 12 without check-in → `RitmusRouter.open(.checkin)`; after 18 → `.este`; unfinished session → Edzés tab; otherwise a soft „Beszéljük meg Atlasszal" → chat. No new logic, only existing entry points |
| Three dials (Terhelés, Regeneráció, Alvás) | Three `MTMetricTile`s (sneakers, heart, pillow) with band bar and the dial's own subline; `.vkZoomSource(MentaRoute.score(kind))`; disabled on past days; stack at accessibility sizes; nil = „–" never 0 |
| Skeleton (first load only) | `MTSkeletonSlab`, same 200 ms rule, cached brief first |
| Boop's message scene | `MTAtlasNote` „Atlas · ma HH:mm" + „Beszéljük meg" → chat (name Boop → Atlas in visible strings) |
| „Boop a tegnapodról" + `NapErtekelesSheet` | `MTRow` „Atlas a tegnapodról" → same sheet on the page root; „Kérdezem…" → chat |
| Heti tanulás card (Megnézem / Rendben) | `MentaMaTanulas`: price tag (signed change, struck old base, „új alap" chip), headline, week dots, suspicious-day line, „Megnézem" → `TestadatokRoot(.het)` push, „Rendben" → `dismissCard()` |
| A heted card | `MentaMaHeted`: book object, ring done/steps, asks line, streak chip → `AHetedPage` push (zoom source kept) |
| „A mai napod" carousel (Kaja / Sport / Egészség) | `MentaMaDayRail` product rail: Étel card (bowl, score chip, kcal) → Étel tab; sport card → Edzés tab; steps card; health card (today only, gap copy, `suly.load()` after 2 s) → Test tab |
| Szokások card | `MentaMaHabits`: chain rings + streak, next habit with `MTCoin` „Megvan" (`tick`), „Rögzítem" → log room, „Befejezem" (`applyLancaid`), empty → `SzokasVarazslo` cover; head → `SzokasokRoom` destination. Feature switch kept |
| Rutin card | `MentaMaRutin`: copy from `RutinMaCard` (eyebrow, title, line, target), weeks road, weight price tag + spark, three figure boxes; → `RutinPage` / `RutinWizardCover`. Feature switch kept |
| Szakértők row | `MentaMaExperts`: digest, day/hit dots, per-kind actions, „+N további ma", check-in → `RitmusRouter.open(.checkin)`, page/sheet as before. No forced dark scheme |
| Idővonal | `MentaMaTimeline`: object per entry kind, time, sleep score chip, „tervben" |
| Empty / Health connect / resync | `MTEmpty` from `napEmptyState/napCopy`; „Összekötöm" → `connectCover`; „Újra próbálom" → `link.syncNow()` |
| Problem / offline | `MTProblem` with „Most nem érem el Atlast." and „Újra" → `morning.load` / `pick(pastDay)` |
| scenePhase reloads, `mealDraftsTick`, `szokasokChain` onChange(initial: true) | kept as in `MaPage` |
| Ask accessory / „+" | shell-owned: the new Menta bar (Atlas entry + „+") |

## Score page (representative detail, `MentaScorePage`)

All data from the unchanged `ScoreDetailContent`. Compact top row (back · Atlas · info → `ScoreInfoSheet`), large
title, hero slab with a 132 pt ring + percent + band/over chips + hero word + baseline, value tiles, week tile,
Regeneráció warning (`MTProblem .notice`) and „Miből jött össze" `MTLedger` (Alap 70 + contributors = total),
„Miért nincs adat?" / reading as `MTAtlasNote` (→ chat), timeline, „Trendek" slabs (price tag + spark). The date
eyebrow was dropped (owner: no subtitles).

## Checked (simulator, `-preview shell`)

| State | Args | Shot |
|---|---|---|
| Today, light, top | `-mtab ma` | `shots/ma/light-top.png` |
| Today, light, scrolled | `-mtScrollY 700` | `light-scrolled.png` |
| Today, dark, top / scrolled | `-boop.appearance dark` | `dark-top.png`, `dark-scrolled.png` |
| Score page Regeneráció, light | `-previewScore regeneracio` | `score-light.png` |

## Not checked

- Taps: nothing was tapped (no tap tool on this simulator run); every push, sheet and cover above is wired to the
  same symbols as `MaPage` but not exercised.
- Past day, empty day (`-previewEmpty YES`), loading (`-holdLoading YES`), offline (`-previewOffline YES`).
- Szokások / Rutin / Szakértők / A heted fixture states (`-szokasokPreview`, `-previewRutin`, `-szakertok`,
  `-previewAHeted`), `MorningProblem.limit/noSession`.
- Dynamic Type at accessibility sizes, VoiceOver reading order, Reduce Motion, smallest iPhone width.

## Known look issues

- In the evening the hero reads „Jó estét, / Elég jó reggel": the forma headline is the morning's own copy. The old
  page shows the same headline; the new greeting makes the mismatch visible.

## Text cut (2026-12-14, two rounds — owner: „Ma oldalon még mindig sok a rizsa”)

| Words removed | What says it now | Where the words live |
|---|---|---|
| Score tile captions („Mai cél 20–40 %”, „jó formában”, „7 ó 12 p”) | the band on the tile's bar, its colour | tile VoiceOver label |
| Past-day date line in the hero | the picked day in the week strip | — |
| Atlas's message beyond two lines | tap the text to open it all; chat bubble button | full text read by VoiceOver |
| „Beszéljük meg →” | chat bubble icon | its label |
| Heti tanulás: headline sentence, date-range chip, day letters | new base as the price tag, old struck through, arrow + step; seven dots | price tag value, chip label |
| „Megnézem” / „Rendben” | arrow / check icons | their labels |
| „A mai napod” subtitle; rail card lines („fehérje 0/150 g”, „4 gyakorlat · kb. 60 perc”, „cél 10 000”) | title + value only | card labels |
| Habit chains: „12 nap sorban · egy kihagyás elengedve”; next step's anchor line | flame + number | chip label, row value |
| „N. hét sorban” | flame + number | chip label |
| Rutin card line (repeats the three stat boxes) | the stat boxes | card value |
| Szakértők: „A Táplálkozó szerint”; „Válaszolok” / „Döntök” / „Rögzítem a mérést” / „Megnézem a próbát” | the expert chip; arrow / plus / pencil icons | lead label, button labels |
| „Igen / Nem”, habit „Rögzítem” | check / cross, plus | labels |
| Timeline: „Még hátravan”, second facts („· ébredés 06:17”, „· 22 g fehérje”), „tervben” | clock mark; first fact only | row value |
