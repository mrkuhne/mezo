# Parity — Napló (Menta)

Code: `ios/Boop/Menta/Naplo/MentaNaploPage.swift`, `MentaJournalSheet.swift`. Audit: `audit/03-naplo.md`.

| Function (audit) | Now |
|---|---|
| Hero calendar button, week strip, swipe week | Shared `MTPage` header (calendar, strip with dots, "vissza mára"); day = `MentaDay`. Dots: leaf = closed day, peach = entries but not closed (same `NaploWeek.hasEntry` rule, 90 days) |
| Title + date line | Dropped (owner rule) |
| env == nil skeleton | `MTSkeletonSlab` x3 + A heted row |
| Past-day review card | `MTAtlasNote` "ATLAS A NAPRÓL" (good + "Másnapra") + tone chips; same `dayReviews.load` task |
| Four check-ins scene (done / missed / now / upcoming) | Slab "A nap négy bejelentkezése", one `MTRow` per moment; done row opens answers grid, note, snapshot figures, "még a telefonon" chip (`CheckinDone.answers/figures`, `showsPending`) |
| "Most kitöltöm · X" / Este | Hero primary pill (+ row "Kitöltöm"): `openPick(.cover(.checkin / .este))`; Este pill reads "Lezárom a napot" |
| "Új bejelentkezés" | Hero quiet pill when nothing is open (today) |
| Pótlom (<= 7 days) | Row pill -> page-level `catchUpCover` (CheckinView / EsteView, unchanged) |
| "A napod átlaga" carousel | Slab with 4 `MTPriceTag` (day avg, struck-through week avg, delta chip) + fold "Napszakonként" (`MTColumns`); hidden when no data; same `NaploDayAverages` |
| A heted row | Menta row with ring, `onHeted` |
| Víz (+2 dl, markNote) | Row + coin -> `etel.addWater(200)`; "most nem elérhető" / "–" kept |
| Koffein / Alkohol steppers, 7-day rule, nil = "–" | `MTStepper` via `env.stepDayMark`; read-only older days with a caption; error text kept |
| Kiegészítők (today) / Sport rögzítése | Rows -> `openPick(.quick(.supplements / .sport))` |
| Journal inline field + Mentés + Másik napra + Hozzáírás | Slab with lines (newest first, blank hidden, `icloud.slash` pending) and "Írok egy sort" -> `MentaJournalSheet` (same `env.captureJournal`, same fields: text + Melyik nap now/yesterday/own moment within 7 days, same error line; success chip "Naplóba írva · ..."). Past day: the sheet starts on that day (<= 6 days back) |
| Automatic rows (Lépés, Edzés, Kardió, Stressz, Kaja) | Slab: bars for Lépés and Kaja, rows for others; Edzés -> `onTab(.edzes)`; same `NaploNumbers`, same words ("még zárva", "nincs pontszám", baseline word) |
| Keyboard Kész | Sheet toolbar |
| Loading/refresh, scenePhase, mealDraftsTick, stale-answer guards | Same, driven by `day.pickedKey`; pull-to-refresh added (`MTPage.onRefresh`, on the page, not a sheet) |
| Debug hooks | `-naploDay` (calls `day.pick`), new `-mtJournal YES`, `-mtJournalText "..."`; `-naploScroll/-naploCalendar` replaced by `-mtScrollY/-mtCalendar` |
| New | Tiles (Bejelentkezés, Energia, Feszültség), "A hét" columns (check-ins per day, tap picks the day) |

Deliberate wording change: "délbeni" -> "déli bejelentkezés".

## Checked in Simulator (light + dark unless noted)
Today with `-previewPhase napkozben`: top, scrolled, bottom (light), dark top/scrolled; journal sheet light/dark (`-mtJournal YES`, prefilled text); past day `-naploDay 2026-12-11`.

## Not checked
Tapping anything (no taps): journal save, offline pending look, steppers, catch-up cover, done-row detail, Dynamic Type accessibility sizes, Reduce Motion, "A heted" row (no store in preview), review note, evening hero (`candle`).

## Known gaps
- Gym/close catch-up and meal photos (only in legacy `NaploDayDetail`) not brought back, as before; check-in catch-ups kept.
- Journal list is ledger-only (audit trap 7), unchanged.
- The "+" sheet's Napló tile still opens the old `JournalSheet`.

## Text cut (2026-12-14)

| Words removed | What says it now | Where the words live (VoiceOver) |
|---|---|---|
| Hero „Az esti lezárás után a nap egy helyen zárul." | nothing (restated the title) | – |
| Tile „4 hátra" / „mind kész" | four segments, filled = done | „Bejelentkezések", value „1 a négyből kész, 3 hátra" |
| Tile „nincs adat" (Energia, Feszültség) | the dash + an empty `MTGauge` track | gauge label „nincs adat" |
| Tile delta „a szokott" | `equal` symbol + 0 in a neutral chip | chip label „a szokott" |
| Row „kész" chip | `MTStateMark(.done)` | „kész" |
| Row line „kimaradt" / chip | `MTStateMark(.missed)` | „kimaradt" |
| Row chip „később" | `MTStateMark(.waiting)` | „később" |
| Row line „most nyitva" | the coin (play / moon) | „Kitöltöm · most nyitva", „Lezárom · most nyitva" |
| „Koppints egy kész bejelentkezésre…" | nothing (the row's chevron opens it) | row value „nyitva / zárva" |
| „áthúzva: a megelőző hét átlaga" | the struck-through number | hint on the title |
| Fold line „reggel · dél · délután · este" | the R/D/Du/E column labels | – |
| „· ezen a napon" in the marks title | the page's selected-day header | – |
| Line „mai adagok" (Kiegészítők) | – | – |
| Stress row „magasabb a szokottnál" etc. | number colour (berry / leaf) | number label „6 a tízből, magasabb a szokottnál" |
| Steps „nincs adat" | the dash | – |
| „hány bejelentkezés volt naponta" (A hét) | the column heights | hint on the title |
| A heted line „Lezártad a hetet" / „A múlt heted egy helyen" | the ring (shows „kész") | – |

Buttons that became icons: hero „Írok egy sort" → `square.and.pencil` icon pill beside the primary pill (past day: icon pill alone, „Hozzáírok egy sort"); „Kitöltöm" / „Lezárom" → coin `play.fill` / `moon.stars.fill`; „Pótlom" → coin `arrow.uturn.backward`; journal sheet „Mentem" → `checkmark` icon pill (busy and disabled kept). Kept as words on purpose: the primary hero pill, the journal slab's „Írok egy sort" pill, „A jelölőket csak az elmúlt 7 napra…" (explains missing steppers).
