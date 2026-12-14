# ATLAS · Kavics — function map (before → after) and parity audit

> Part of the Kavics experiment (`design/atlas-kavics`, baseline `origin/main` `ebdd02570`, issue
> `mezo-r36n9.435`). "Before" = the shipped app on the baseline (four tabs Ma · Napló · Edzés · Test, the food page
> pushed from Ma). "After" = this branch. Every new view is fed by the same stores, view models, builders and
> action closures as before; the old renderers stay in the tree, unused by the tabs.

## 1. The frame

| Before | After | Note |
|---|---|---|
| System tab bar: Ma · Napló · Edzés · Test + a separate „+” tab; „Kérdezd Boopot” accessory over it, minimising on scroll | Kavics bar inside each tab's root: **Ma · Étel · Napló · Edzés · Test** + Atlas pebble + „+”; folds on scroll into `[tab icon][Kérdezd Atlastól · mic][+]` | The system `TabView` stays (keeps every page and the workout player alive); its bar is hidden |
| Per page header: calendar button, page name, date | **One sticky row** on all five pages: `ATLAS` · „Ma” chip on another day · calendar (shows the short date) · settings (the account sheet) | Owner, 2026-12-13: no page title, no date line |
| Week strip on Napló, Edzés, Test; Ma had none | One shared week strip on all five, each with its own marks (Ma none · Étel day score ring · Napló entry dot · Edzés done/planned/missed + sport lane · Test weigh-in dot) | Spoken words per day kept / added |
| Each page keeps its own selected day | Same, plus a shared day (`KVShell.day`): a picked day carries to the next page where its rules allow it (`kvFollowDay`) | Future days only where the page allowed them (Edzés) |
| „+” capture panel, account sheet, chat | Unchanged, opened from the new bar / settings button | Same doors (`CaptureSheetTests`) |
| Food page pushed from Ma (Kaja) | **Étel = the second main tab** (`KajaRoot(asTab: true)`); Ma keeps a summary tile that opens it | `.room(.fuel)` now lands on the tab; deeper food pages open over it (`HiddenAreasTests` extended) |

## 2. Ma

| Before (block) | After (where) |
|---|---|
| Header: calendar, account | Shared header (calendar; settings = account) |
| Three dials Terhelés · Regeneráció · Alvás → score pages | `01 ÁLLAPOTOD`: three raised dial tiles, same zoom sources → the **Kavics score page** (`KVScorePage`) |
| Boop's daily message, „Beszéljük meg”, „Boop a tegnapodról” | Hero card „ATLAS · MA 06:40”, title, message, still life; „Beszéljük meg” → chat; „Atlas a tegnapodról” row → the same review sheet |
| A heted card / Heti tanulás tile | `03 A HETED`, same visibility rules and actions („Kezdjük” → A heted; „Megnézem” / „Rendben”) |
| „A mai napod” three-slide carousel (Kaja · Sport · Egészségfigyelő) | `02 A MAI NAPOD` bento: Étel tile (→ Étel tab, zoom id kept) · Mozgás tile („Indítás” → Edzés tab; Kész; pihenőnap) · Egészség tile (→ Test tab; all four of its states) |
| Szokások (chains, Most jön, Megvan, Rögzítem, wizard, offline) | „Most jön” card (every state) + `04 SZOKÁSOK` chain grid (→ Szokások room) |
| Rutin block (→ Rutin page) | `05 RUTIN`: running scene or the compact card of the other states; zoom ids `rutin-scene` / `rutin-card` kept |
| Szakértők (labels → page, quote, „Válaszolok” → sheet, +N) | `06 SZAKÉRTŐK` flat block, same pages and sheets |
| Timeline (read-only) | `07 A NAP ÍVE`: four rows + „A teljes nap” expander |
| Loading / offline / failed / empty / past day | Skeleton · `KVNotice` + „Újra” · `KVEmpty` with the empty-state still life · past day (dials disabled as before) |

Not carried: the meal macro chips inside timeline rows (kcal and protein stay as text).

## 3. Étel (was the pushed Kaja page)

| Before | After |
|---|---|
| Day score dial, verdict, sentence, energy | Honey hero card → the **Kavics quality score page** (`KVEtelScorePage`, Pontszám / Vércukor segment) |
| Macros with a g / % toggle | Three flat macro tiles showing both („cél 150 g · 27 %”) — the toggle is gone |
| Six capture doors (Fotó · Szöveg · Vonalkód · Recept · Kamra · Ital) | `01 RÖGZÍTÉS` 3 × 2 raised doors, each opens the composer at its entrance; job cards (Megnézem / Elvetem / Újra / Fotó feltöltése) under them |
| Hour grid of meals, drinks, back-dated „+” | `02 A MAI ÉTKEZÉSEK` meal rows (time, name, kcal, F/Sz/Zs, score ring) → meal page; drinks grouped; „Másik időre” menu |
| Minőség, Vércukorhatás | `03 MINŐSÉG` two tiles → score page on that tab |
| Goals, net energy | `04 CÉLOK ÉS ENERGIA` |
| Weekly menu, shopping list (Rutin only) | `05 A HETEM` |
| Search door (Receptek · Szokásos · Kamra) | `06 KERESÉS` field + three chips (open the search on that mode — a 4-line `initialMode` addition) |
| Glucose curve, quality factors (→ factor page) | Two expanders at the bottom |
| Offline, loading, error, empty, pull to refresh | Kept |

Addition: on a past day the capture doors open the composer at that day's noon (the meal lands on the day on screen).

## 4. Napló

| Before | After |
|---|---|
| „Boop a napról” (past day) | „Atlas a napról” flat card |
| Four check-ins: counter, open slot, Reggel · Délben · Délután · Este states, „Most kitöltöm”, details in place, „Pótlom”, „Új bejelentkezés” | Hero: counter + four pebbles on an arc (done / now / missed / later), primary pill, details open in place under the arc, „Pótlom” pills |
| Averages carousel (Energia · Hangulat · Feszültség · Test) | `02 A NAPOD ÁTLAGA` 2 × 2 flat bento |
| Manual: Víz, Koffein, Alkohol, Kiegészítők, Sport | `03 KÉZI RÖGZÍTÉS` raised tiles, same rules (7-day write window, today-only supplements) |
| A heted row | `04 A HETED` |
| Journal: field, Mentés, Másik napra, lines, Hozzáírás | `01 NAPLÓ` well field, Mentés, lines arriving with a soft move |
| Automatikus rows (Edzés row → Edzés tab) | `05 AUTOMATIKUS`, the Edzés row raised with a chevron |

Small deviations: a missed pebble is not itself tappable (the „Pótlom” pill is); minus disabled at 0 instead of hidden.

## 5. Edzés

| Before | After |
|---|---|
| Header gym button | `01 PROGRAM` trailing „Termem” link (same label „Mi van a termemben”) → **Kavics gym sheet** with Kavics switches |
| Today card, every variant (start, running, done, make-up, rest, sport day, none, loading, unreachable, other day) | Clay hero in every variant |
| Mezociklus card / Rutin builder card | `01 PROGRAM` |
| Egyedi edzés / Egyedi sport carousel | `02 SZABADON` two tiles |
| A heted: two load dials + Sport a héten | `03 A HETED` |
| Izmok terhelése | `04 IZMOK TERHELÉSE` (the existing muscle figure, ten-pill bars terem / sport) |
| Calendar with workout-day marks | `KVCalendarSheet` with the same marks |
| No-brief empty / loading page | Kavics frame (`KVEdzesEmptyPage`) |

Not carried: the optimal band is text only (not drawn on the ring); the fact icons. Other sheets of the tab
(Másik nap, sport log) and the pushed pages keep the Világos look.

## 6. Test

| Before | After |
|---|---|
| Three-card carousel (Alvás · Súly · Testadatok) | `01 ALVÁS, SÚLY, CÉLOK` three raised scene cards, same pages, pills and zoom ids |
| Egészségfigyelő card (all states) | The page hero, at the top |
| Setup nudge | Raised card, same rule |
| Three metric carousels (nine metrics) | Three groups of two-column trend tiles |
| Metric tiles not tappable | **New:** each opens `KVMetricPage` (value, status, tall sparkline with the personal band, min / max / count of the tile's own series) |

## 7. Representative detail pages and flows

1. **Ma → score page** (`KVScorePage`, all three kinds) — dial zooms into the big ring.
2. **Étel → quality score page** (`KVEtelScorePage`) with the pressed segment.
3. **Napló → check-in details in place** (embedded flow) and **the journal entry** (the data-entry flow).
4. **Edzés → „Mi van a termemben”** sheet with Kavics switches.
5. **Test → metric page** (`KVMetricPage`).

## 8. Intelligence program compatibility

No AI contract, agent or backend logic is touched. The Atlas entry opens the existing chat; the hero of Ma is the
existing daily message. Slots for the generative blocks of `feat/atlas-intelligence` are the section rhythm
itself: a generated block arrives as one more numbered section (raised when it carries an action, flat when it
only informs) with its „miért?” as a `KVExpander` — no new component family is needed. No mock data outside DEBUG
fixtures.

## 8b. The text diet (2026-12-14) — what changed in how things are reached

No action, route or datum was removed; these changed their door:

- **Icon buttons instead of text pills** on all five pages (Megvan, Mentés, Indítás, Rögzítem, Megnézem, Újra,
  Elvetem, Beállítom / Most nem, Másik napra, Másik időre, Termem, Új bejelentkezés). Each keeps the old words as its
  VoiceOver label plus a hint.
- **Napló:** the „now” check-in pebble is itself the „Most kitöltöm” button (the wide pill is gone); a missed pebble
  with a catch-up is tappable for „Pótlom” (the pills are gone).
- **Test:** „Részletek” on the sleep and weight cards became the card tap + chevron; „Megnyitom” on Testadatok the
  chevron.
- **Ma / Étel / Napló:** the target lines („cél 150 g”, „/ 2,5 l”, „Mai cél 20–40 %”, „Optimális sáv”) became
  notches and bands; the exact grams of a meal's macros and the goal targets are now spoken, not shown (they remain
  on the meal and goals pages). Ma's macro notch sits where the old bar was full (the same reference amount, now with
  room to show going over).
- **Edzés:** „Aznapi mozgás” and „Másik nap” are icon-only round buttons in the hero.

## 9. What was checked, and what was not

Checked in the simulator on built-in sample data (`-preview shell`), light and dark: all five pages top and
scrolled; the bar open and folded; Ma score page; Étel score page, loading and empty; Edzés running, done,
make-up, past day, loading, no mesocycle, no brief, gym sheet, calendar; Test deviations, no Health, empty, past
day, metric page; Napló top and scrolled.

**Not checked (honestly):** taps — the simulator could not be driven by touch in this run, so routes were checked
from code paths and DEBUG flags only; Dynamic Type at accessibility sizes (only Étel at AX XL top); VoiceOver;
Reduce Motion in practice; Napló's flags (`-previewOpen checkin|este|naploDay`, `-previewRefuse`,
`-previewOffline`) and saving a journal line end to end; Étel `-etelDay over|error`; Ma empty / offline / error
states, Regeneráció's warning card, A heted card; Test nudge and offline states. Test results: see
`05-onkritika.md` §Tests.
