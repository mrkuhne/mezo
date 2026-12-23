# Átépítés — 13 Étkezés rögzítése (`mezo-r36n9.421.41`)

> Row 13 of the Atlas · Porcelán rebuild (`/atepites`). The meal capture (the capture sheet and its steps, photo,
> text, barcode, the confirmation card, the „pillanat" sheet) in the final look, behind the „Új kinézet" switch.
> Branch `claude/atepites-13-etel-rogzites-dd8c33`. One OK covers the look and this plan (SKILL.md §5). The first cut
> is designed, not carried over (#292): sorting below.

## How it is built (no fork)

- **Two doors, both shared by every entry.** `MealComposerSheet.body` (`ios/Boop/Etel/Composer.swift`) is the only
  view the four composer hosts present (the shell, `KajaPage`, `EtelRoom`, `MealDetailPage`): it picks
  `PMealComposer` on `PorcelanLook.on`. `MealMomentPresenter` (`ios/Boop/Etel/MealMoment.swift`) is the one presenter
  of the moment sheet: it picks `PMealMomentSheet`. The gate, the „Részletek" page and the undo stay its own.
- **The model is the old one.** `MealComposerModel` (draft, outbox path, parking, save, correction, clientRef) saves
  as before; `isNow` was added for the „Mikor" row; its sheet setup and the entrance's first move moved out of the old host into
  `MealComposerModel.sheet(start:food:ritmus:)` and `.begin(_:)` (and the DEBUG `previewCompose`), which both faces
  call. `MealScanView.steps(photo:)` is shared. `BarcodeScanModel`, `BarcodeScanner`, `ServingConfirmation`,
  `CameraPicker`, `mealPhotoLibrary`, `draftBadges`, `scanSensitivityLine`, `draftNotice` are reused as they are.
- **New, in `ios/Boop/Porcelan/EtelRogzites/`:** `PMealComposer` (host, pick, queued, working), `PMealDraft`
  (confirmation card, a line, „Melyik volt?"), `PMealLists` (recipes, pantry, usual meals), `PMealBarcode`
  (barcode, serving), `PMealMoment` (the moment sheet), `PMealParts` (step page with a back, door row, „Mikor" row,
  four-value line, badges). The Kamra keeps the old `BarcodeScanView`; nothing else changes.
- No server, API or data change. No kit (`PC…`) or shell edit.

## Entries (all through the two doors)

| Entry | How it opens | With the switch on |
|---|---|---|
| „+" panel: Fotó, Szöveg, Vonalkód, Recept, Kamra, Ital | shell `meal` sheet → `MealComposerSheet` | new |
| Étel page: the „+" of the meal shelf | `KajaPage` composer sheet | new |
| Étel search: a recipe, a usual meal, a pantry food | `KajaPage` composer sheet (`.recipe` / `.usual` / `.serving`) | new |
| A job card „Átnézem", the ready drawer „Megnézem" | `KajaPage` composer sheet with the card | new |
| Pantry „Megeszem" | `KajaPage` composer sheet (`.serving`) | new |
| A meal's page „Javítás" | `MealDetailPage` composer sheet (`.edit`) — the page itself is row 14 | new composer over the old page |
| Chat attach „Étel rögzítése" | opens the „+" panel | new |
| Chat meal proposal | writes through the chat, opens no capture | — |
| Ma food rows | read-only rows, open no capture | — |
| Notification „Kész a … naplózása" | lands on the Étel page, the ready drawer offers the card | new |
| After any save with a score | `MealMomentPresenter` | new |

## Sorting (owner decision #292)

157 rows: **139 elöl, 7 ajtó mögött, 10 elhagyásra javasolva, 1 dropped by the owner** (the
confirmation card's title, 2026-12-22). Every control, input, route and state stays.

**Ajtó mögött (7):** the time chips Most · fél órája · 1 órája · 2 órája · Tegnap · Más időpont and the date picker,
behind the folded „Mikor etted · Most · Ebéd" row (pick and draft).

**Elhagynám (10, shown text only):** the eyebrow „Rögzítés · Ebéd · 12:30" (the Mikor row says it);
„A vázlathoz utána is hozzátehetsz…" (the draft shows the doors); „a fotó megvan" (the photo shows it); the drink
line „Boop abból tanulja…"; „ÖSSZESEN"; „A nyilvános adatbázis adagadata…"; on the moment
sheet „A NAPOD RÉSZE LETT", the time (owner: the time of a logged meal does not matter), „Boop értékelése" (the
spark says it) and the five stars (the score says it).

**Replaced by an icon, the words kept for VoiceOver (kanon §5.4):** a line's source („becslés", „kamra", „<recept>
része", „nálad szokásos …"), Atlas's guess on „Melyik volt?", „Mennyiség".

**Moved:** every „Vissza" is the round back on the step's top left; „Mégsem" / „Elvetem" of a draft is the round
discard in the foot (the same confirmation); a correction's „Mégsem" is the close (it did the same); „Vissza a naphoz"
is the moment sheet's close.

## The owner's first round (2026-12-22) and the second cut

He said of the first cut: „ez picit strukturálatlan lett a mostanihoz képest", „nagyon le lett butítva szép design
szempontból", „a receptek listázáas és a kamra itemek listázása is nagyon egybefgolyik", „hiányzik hogy lássam
kártyákon a logolt étel makrót és kcalt szépen". The second cut:

- **Every food is its own raised card** (`PMealFoodCard`): recipes, pantry, usual meals; on the draft every line too.
- **Four value tiles on every food** (`PMealMacroTiles`), each on its own soft hue
  with its clay icon; larger with the icon above on the draft's total, the serving page and the moment sheet. The
  pantry now shows all four (it showed only kcal); a usual meal shows the sum of its lines, and no tiles when the
  server sends no lines.
- **A pantry food wears its food group's drawing** (`PMealGroupArt`, the pantry's existing 17; no new picture).
- **The first page in groups:** when · the photo card with what Atlas does with it · „Vagy írd le" · „Vagy válassz"
  with four raised door cards. Four texts of the first drop list came back this way.
- Recipe photos stay out: the capture has no loaded copy, each would be an extra download on opening the list.

**His second round (2026-12-22):** „azt ezt látom rész nem kell, kaja és a képe legyen legfelül mint most csak full
screen width és a kártyák rajta így, de mindenhol a kcal legyen elől és utána ch protein és fat". So the confirmation
card's head is the plate itself (`PMealPlateHero`): the photo edge to edge from the top of the sheet, the name and the
four total tiles on it; without a photo the same head in honey with the eating figure. „Ezt látom" / „Nézd át" /
„Javítás" are only spoken, in front of the name. **The order of the values everywhere in this area: kcal ·
carbohydrate · protein · fat**, spoken too; the other rebuilt areas are a follow-up issue.

## Patterns

Composed from the canon; one new arrangement for the owner to see: **a sheet with steps** (`PMealStepPage`) — the canon's
sheet with a round back on the top left and the close beside it, for a step inside a sheet (lists, barcode, serving).
The confirmation card reuses the meal row's grammar (`PEtelMealShelf`): score first on the moment, four equal
value tiles with the clay macro icons everywhere.

## Az én döntéseim

- Étel's honey everywhere; the one coloured card is the photo card (pick), the plate (draft), the product (barcode).
- Scenes: `foto` (pick), `kave` (drink), `etkezik` (draft without photo, usual meals, moment), `recept`, `kamra`,
  `bevasarlas` (barcode), `nincsnet` (kept on the phone). No figure while Atlas reads the photo, on the serving
  editor, on „Melyik volt?". No new picture: no budget.
- While Atlas reads words only, the pearl (`PCAtlasMark`) breathes in place of the old orb.
- The barcode door stays a drawn symbol, as on the „+" panel.

## Kész, ha…

- [x] Parity: every row reachable; the 10 texts dropped on his „Mehet" (#303). The review gave back what had been lost
      unnoticed: the word under the points, „N tétel", „Szokásos italaid", „Segíts Atlasnak a fotóhoz", the usual meal's slot and
      window, the scanning tip, the serving editor's typed amount.
- [x] Switch off: no difference found by the review; the old card seen in the simulator; app tests green.
- [x] Entries: „+" (Fotó, Szöveg, Vonalkód, Recept, Kamra, Ital), the Étel page's button, search, the ready drawer,
      „Javítás", the moment after a save: seen on the new face. The notification lands on the Étel page, whose drawer is
      the same one. The chat proposal and the Ma rows open no capture.
- [x] Looks: light, dark, the largest text (first page, card, barcode, moment), iPhone SE, offline, reading, reading
      failed, barcode without camera, known and unknown code, keyboard up, amounts, allergen line, Reduce Motion.
      **Not checked:** the live camera, the system's permission question and a real photo recognition (the simulator has
      no camera; the preview has no server).
- [x] VoiceOver: labels read from the accessibility tree on every screen above; not listened to on a phone.
- [x] Canon and first cut: `kanon.md`, `kepek.md`, `IZLES.md`, `elso-valtozat.md` §3.
- [x] Gates: the app's 1407 tests green; BoopKit (untouched by this row) 2219 tests, only the two known timing tests
      failed under load (`mezo-r36n9.217`, `mezo-r36n9.443`), both green alone; `lint-docs` 0 errors.
- [x] Fresh-context review (most capable model): 12 findings, all fixed; two older faults filed (`mezo-r36n9.421.58`, `.59`).
- [x] Books written. Shipped: see the roadmap entry; the phone install is the coordinator's.

**Changed after his OK:** the empty plate says its message once (two sentences said the same); a capture opened later shows
its own time; the close is off while a meal is being saved.

## Amire most adsz engedélyt

Merge to main and push; no picture budget (0 USD; the ledger stays at its total); no file of another issue (the
door lines are in this row's own files; `KajaPage`, the shell and the kit are not touched). The phone install comes
from the coordinating session on his word.
