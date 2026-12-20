# Átépítés — 23 Sport (Atlas · Porcelán)

> bd `mezo-r36n9.421.21` · epic `mezo-r36n9.421` · branch `claude/atepites-23-sport-c00b4f` · skill `/atepites`

**Goal.** The Sport page (`SportRoom`, four inner pages Ma · Hét · Napló · Test) and its six sheets (log, correction,
skip, recurring slot, one-off event, „miért?") in Atlas · Porcelán behind the „Új kinézet" switch. Switch off = today's
app, test for test. Logic (`BoopCore/Sport`, `SportStore`) is shared, not forked. No server, API or data change; no new
picture (0 USD; the running total stays 9.44 of 10 USD).

## Map of the area (main, 2026-12-19)

2,323 lines in `ios/Boop/Sport/` (9 files). Changed since 2026-12-13: only the Porcelán icons wired through `PCSymbol`
(A1) and yoga as the twelfth kind (`mezo-r36n9.500`). No prototype version exists (the prototype had only the Edzés
page's sport card).

### Entries — all land on the new face with the switch on

| Entry | Path | Door |
|---|---|---|
| Edzés page (A5): the day's sport card, its tap, „Sport részletei", the week plan's Sport button | `actions.openSport` → `openDestination(.room(.sport))` | `NapView` room drill → `PSportPage` |
| Edzés page: the card's check, „Egyedi sport" | `actions.logSport` / `customSport` → `EdzesRoom` `SportLogSheet(withWhen:)` | `SportLogSheet.body` → `porcelain` |
| Old Edzés room „Ma sport van" link, the Ma wall's sport card, `MaiPath`, the old home | `.room(RoomEntry(.sport, tab:, sub: "log"))` | `NapView` drill; `roomEntry` honoured (tab, `sub: "log"` opens the log) |
| „+" panel → Sport (row 1 Keret) and the Napló's Sport row | `ShellView.quickSheet(.sport)` → `SportLogSheet(withWhen: true)` | `SportLogSheet.body` |
| Napló correction, Test „miért?", Hét sheets | presented by the page | each old sheet's `body` |
| Chat | no route opens the Sport page; the chat's sport cards write directly (row 3a, `kész`) | — |

Not brought back on purpose: the sport carousel on the Edzés page (owner, main-page rounds).

### Screens and states

`PSportPage` (loading · empty · error · offline · week; four inner pages) · `PSportMa` · `PSportHet` (load: data ·
none yet · offline · error · loading; slots and events: list · empty · error · loading; removed-slot undo) ·
`PSportNaplo` (offline · empty · list · waiting on the phone) · `PSportTest` (offline · map modes · shoulder · rest ·
hints) · sheets: `SportLogSheet` (log · watch-filled · with „Mikor?" · correction with delete confirm · problem) ·
`SportSkipSheet` · `SportSlotSheet` (new · edit · save failure → „Újra próbálom") · `SportEventSheet` (new · existing
read-only with delete) · `SportWhySheet`.

### Parity list (contract) — 144 of 144 present in the first cut (counted per item below)

| Screen | Items | Notes |
|---|---|---|
| Page frame | back · chat door · 4 inner pages · offline line + age · loading · error + retry · empty + „Heti rend megadása" · room entry (tab, log) · 9 toasts · swipe back | the old Boop dot and the two „Kérdezd meg" rows are one Atlas pearl in the head (same destination) |
| Ma | headline · Atlas sentence · week dial (done / planned + VoiceOver) · hero line · hero figures · chips · watch note · Ma kihagyom · Rögzítem most · Kiegészítem · Visszavonás · Sport rögzítése · A napod blocks, times, hour marks, key, trailing · week row: day, Ma, lines, pihenő, dots, VoiceOver · hints (lines, ok marks, empty line) | the old page's two heads are one scene card; „Heti rend" = the Hét inner page; the eyebrows are spoken |
| Hét | figures · 7×2 lanes + VoiceOver · key · 6-week load + VoiceOver + unknown note + 3 states · „A heti rend" line · slots (rows, count, empty, error, loading, new, undo of a delete) · events (rows with date seat and effect, count, empty, error, loading, new) · kinds he can enter (used ones lit) | |
| Napló | offline + age · empty + Sport rögzítése · 4-week figures · effort line · sentence · waiting rows · session rows (date, kind, load, chips, kcal, note, opens correction) | |
| Test | offline · Együtt / Kondi / sport map · map line · unknown note · figures · shoulder bars + line at 7 + sentence · rest rows + key + sentence · hints with „Miért?" | the muscle map keeps its native drawing |
| Log / correction sheet | watch block · kinds · length · „Mikor?" · effort 1–10 + word · sets · shoulder + word · note · problem · save · delete + confirm · correction date | |
| Skip sheet | title · time · why the reason helps · 8 reasons · problem · Kihagyom | |
| Slot sheet | kinds · day · start · length · edzés / meccs · place · „Ez változik" + clash · problem · Felveszem / Mentés / Újra próbálom · delete | „Mikor sportolsz?" title → „Új rendszeres alkalom" |
| Event sheet | existing: date + line + effect + delete states · new: kinds, day, start, length, edzés / meccs, place, effect, Felveszem / Újra próbálom | |
| Why sheet | title · sub · „Amit látok" facts · „Ki mit lát benne" · closing | |

### My decisions (the owner may correct them)

1. **Hue:** the page and its sheets wear the Edzés page's rose; inside the drawings the two layers keep the Edzés
   page's pair, gym rose and sport blue, so they mean the same on both pages.
2. **One head:** the old page had a big dial head and a today card under it; now one scene card carries today's
   sport, the week dial, the numbers and the one action. The scene follows the day's sport (existing pictures).
3. **Atlas:** the head's sentence is Atlas's pearl note; the chat door is the pearl top right.
4. **Inner pages:** one raised tray, the open page pressed in, in rose (the Étel search's kinds tray).
5. **Sheets:** the Keret sheet frame and form parts; effort and day as small raised tiles, the chosen one pressed in.

### After the review (fresh-context, most capable model, 2026-12-19)

The review found the parity list short by two rows; both are now built and counted (146 / 146):

- **The log door on every tab and state.** The old hero carried „Sport rögzítése" everywhere (also loading, empty,
  error, Hét, Napló, Test); the new head has a round „Sport rögzítése" (pencil) beside the Atlas pearl. A pencil, not a
  plus, so it does not echo the shell's „+" right below it.
- **The inner pages' heads.** Hét shows the week's headline („Négy röpi, hat kondi") in its lead and the two-lane
  sentence from Atlas; Napló and Test have their head sentence from Atlas.
- Also fixed: the shared „Boop átrendezte a napodat." says Atlas on the new face only (`PSportText.atlas`); with no
  sport today the lead names the next one („Legközelebb: Röplabda · …") and VoiceOver no longer repeats „Ma nincs
  sport"; the Test map chips wrap at large text; „Rögzítem most" as on the old page; the event sheet keeps „Mikor
  lesz?" and a saved event has no empty foot.
- Left as on the old page: the event read line says the weekday twice („vasárnap · vasárnap 09:00", shared builder).

## Build (after the OK)

1. Keep the first cut: `ios/Boop/Porcelan/Sport/` (`PSportPage`, `PSportTabs`, `PSportParts`, `PSportSheets`,
   `PSportText`), `BoopTests/PSportTextTests.swift`.
2. Doors: one line in `NapView`'s room drill; each old sheet's `body` picks its face (their `@State` lost `private` so
   the Porcelán extension shares the same state and save). No other file.
3. Verify every *Kész, ha…* item below; fix; fresh-context review on the most capable model; rebase; merge.

## Kész, ha…

- [x] Parity: 146 / 146 with a still or a test; nothing new invented.
- [x] Switch off: `SportRoom` and every sheet unchanged (app tests; one still).
- [x] Entries: Edzés card and its buttons, Egyedi sport, „+" Sport, Napló Sport row, room entry with `sub: "log"`.
- [x] Looks: light and dark, largest accessibility size, smallest iPhone, empty / loading / error / offline, Reduce Motion.
- [x] VoiceOver: every control labelled, removed eyebrows spoken, the figure hidden.
- [x] Canon: one coloured card per inner page, rose, one scene, `PCSymbol`, drawn controls; `kanon.md`, `kepek.md`, `IZLES.md`.
- [x] Gates: `xcodebuild test` BoopKit + app; `gen-codemap`; `lint-docs` 0 errors.
- [x] Books: `terkep.md` row 23, `kanon.md` §10, `boop-ios.md`, roadmap, decision in `14-decisions.md`.
- [ ] Shipped: merged to main and pushed; the phone install is the coordinator's (on the owner's word).

## Amire most adsz engedélyt

- Merge to main and push (local `--no-ff`, no PR).
- Picture budget: **0 USD** (no new picture; total stays 9.44 of 10 USD).
- Files outside the area: one line in `ios/Boop/Nap/NapView.swift` (the room drill) and the face switch in the old
  sheets (`SportSheets.swift`, `Het/SportHetSheets.swift`, `Test/SportTest.swift`), behaviour unchanged with the
  switch off. No kit or shell file.
- No phone install from this session: the coordinator installs on your word.
