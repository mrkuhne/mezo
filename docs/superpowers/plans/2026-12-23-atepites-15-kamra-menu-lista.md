# Átépítés — 15 Kamra, menü, lista (`mezo-r36n9.421.64`)

> Row 15 of the Atlas · Porcelán rebuild (`/atepites`). The pantry and adding to it, one pantry food's page, the weekly
> menu with its swap, the shopping list with earlier lists and staples, in the final look, behind „Új kinézet".
> Branch `claude/atepites-15-kamra-menu-55c51c`. One OK covers the look and this plan (SKILL.md §5). The first cut is
> designed, not carried over (#292): sorting below. State when written: the first cut is built and seen; no test run yet.

## How it is built (no fork)

- **The doors are the old views' bodies**, shared by every caller; each picks its new face on `PorcelanLook.on`, the
  old body stays as it was: `PantryAddSheet` (`Etel/PantryAdd.swift`), `PantryItemDetailSheet`
  (`Etel/PantryItemDetail.swift`), `EtelMenuPage` (`Etel/EtelMenu.swift`), `EtelListPage` (`Etel/EtelList.swift`).
  The pantry page itself is a destination of `KajaPage`, opened by a „Kamra" door on `PEtelPage`,
  beside row 14b's „Receptek", right under the search (the owner's answer in row 14b's session, 2026-12-23).
- **New, in `ios/Boop/Porcelan/KamraMenu/`:** `PKamraPage` (shelf, search, catalog, overview), `PKMItemPage` (a food,
  its label and allergen sheets), `PKMAdd` (four ways, barcode, link, label photo, reading, confirm), `PHetiMenuPage`
  (week, day strip, meal cards, swap), `PBevasarlasPage` (list, earlier lists, staples), `PKMParts` (pure builders).
- **The logic is the old one:** `EtelStore`'s shelf, `PantryAddModel`, `BarcodeScanModel`, `EvadMenuStore`. No server,
  API or data change; no kit (`PC…`) or shell edit.

## Entries

| Entry | How it opens | With the switch on |
|---|---|---|
| Étel page: „Kamra" | `PEtelPage` → `KajaPage` `.pantry` | new; **the new look had no door to the pantry before** |
| Étel page: weekly menu, shopping list | `KajaPage` week destinations | new |
| Étel search: a pantry food, „Új étel" | `KajaPage` sheets | new item page / new adding |
| Bell cards, wall card and notification links to the menu and the list | shell `menu` / `lista` | new |
| Weekly review: the menu | `WeeklyReviewFlow` → `EtelMenuPage` | new |
| Recipe review: „Új étel" for a missing ingredient | `RecipeReviewBody` → `PantryAddSheet` | new |
| Chat plan cards | rows of the chat; open none of these pages | — |
| Rutin page | no link to the menu found; to be confirmed in the build | — |

## Sorting (owner decision #292)

201 rows: **162 elöl, 27 ajtó mögött, 12 elhagyásra javasolva**. Every control, input, route and state stays.
A thing moved off the pantry card is counted where it now is.

### Elöl

- Kamra: + (felvétel) · keresés · keresés törlése · „Mind" szűrő · csoportszűrők · étel megnyitása · csoportrajz · név · márka · pontszám · becsült jel · kcal · fehérje · mennyiségi alap · nincs tápérték-adat · allergénjelzés · lehúzásos frissítés · töltés · nem érhető el + Újra · üres kamra · nincs találat · katalógus találatai · katalógus keres · katalógus nem érhető el · katalógusban sincs
- Egy étel: vissza · rajz · név · csoport · márka · mennyiségi alap · katalógusból való · becsült jel · négy érték · nincs mértékegység · Megeszem belőle · Felveszem a kamrámba · becslés magyarázata · Pontosítom vonalkóddal · Pontosítom címkefotóval · Pontosítom kézzel · pontszám · egymondatos ítélet · Atlas összefoglalója · nincs elég adat a ponthoz · szempontok kártyái · allergénjelzés
- Vonalkód: élő kamera · szkennelési tanács · kamera nem érhető el · kód beírása · Megkeresem · keresés közben · talált termék és értékei · allergén-figyelmeztetés · Átnézem és felveszem · ismeretlen kód · ismeretlen kód: címkefotó · ismeretlen kód: kézzel · offline · szolgáltatáshiba · Újra · Másik kód · vissza
- Link, címkefotó: cím mező · Kiolvasom · mit csinál a link · mit csinál a fotó · Lefotózom · képtár · olvasás közben · hibaszövegek · vissza
- Átnézés: név · márka · csoport · energia · szénhidrát · fehérje · zsír · rost · cukor · só · telített zsír · feldolgozottság · hiányzó sorok · nincs allergén-adat · Átnéztem jelölő · mi hiányzik a mentéshez · mentési hibák · Felveszem / Átírom · mentés közben · vissza
- Heti menü: melyik hét · mit tegyek szöveg · Kiválasztom · Összeállítom most · Jóváhagyom · Kérek másikat · jövő heti menü · ismétlődő ételek · offline kora · műveleti hiba · hét napja · nap fajtája · nap kcal · étkezés neve · étel · kép · étkezés kcal · változott · csere megnyitása · elmúlt nap · engedett receptek száma és ajtaja · nincs Rutin · töltés · hiba + Újra · frissítés
- Csere: mostani étel · mostani kcal · jelöltek neve · jelölt kcal · adag · eltér a kerettől · csere · nincs más · hiba · bezárás
- Bevásárlólista: melyik hét · kosárban / összes · polcok · tétel · mennyiség · pipálás · változott · már nem kell · szokásos tételek ki-be · megosztás · korábbi listák gomb · szokásos tételek szerkesztése · offline kora · műveleti hiba · még nincs lista + menühöz · töltés · hiba + Újra · frissítés
- Korábbi listák: hetek · tételszám és megvett · egy hét polcai · tételek · mennyiségek · üres · hiba · vissza
- Szokásos tételek: lista · törlés · új tétel mező · hozzáadás · mentés · üres · hiba · elvetés

### Ajtó mögött

- Az új étel „+" gombja mögött: Vonalkód · Link · Címkefotó · Kézzel
- „Milyen a kamrád" gomb mögött: ételek száma · alig feldolgozottak száma · jelzéssel neked · feldolgozottsági megoszlás · csoportok darabszáma
- Az étel oldalán (a kamra kártyájáról): csoport neve · NOVA · katalógusból való · allergén nincs adat
- „A címke adatai" mögött: rost, cukor, só, telített zsír · feldolgozottsági skála · határod fölött · forrás · vonalkód · ki vette fel
- „Allergének" mögött: amire figyelsz · a termék szerint · nincs szabály · szabály nem érhető el · „nincs adat" magyarázata · nincs allergén-adat
- Szempont lapja mögött: az értékelés biztonsága
- Lista fejgombja mögött: melyik ételhez kell

### Elhagynám (csak látható szöveg)

- Kamra: „Még N tétel, összesen M" (a lista magától tölt tovább)
- Egy étel: „önmagában" kétszer (a mondat mondja) · hány szempontból van adat · „nincs NOVA, nincs allergén-adat" címke (a két lap mondja)
- Átnézés: vonalkód száma (az étel oldalán megvan) · „hány %-os biztonsággal" (a felolvasó kimondja)
- Heti menü: a kiválasztott receptek száma a szövegben (az ajtón ott van) · „ha többet választasz, változatosabb lesz"
- Csere: „ugyanebbe az ablakba, a keretéhez igazított adaggal" magyarázat
- Bevásárlólista: „Minden tétel alatt látod, melyik ételhez kell" (a fejgomb adja) · bevezető mondatok az oldalcím alatt

## Patterns

Everything is composed from the canon and its rebuilt neighbours (the row-13 food card, the step sheet, the day tray of
row 12). No new pattern; one new arrangement to see: **the page's rarer actions as round buttons in the head**
(pantry: overview and „+"; list: meals, share, earlier lists).

## Az én döntéseim

- Étel's honey everywhere. One coloured card: the score (food), what the week waits for (menu), the basket (list).
- Scenes, all existing pictures: `kamra`, `bevasarlas`, `foto`, `fozes`, `naptar`. None on a food's page or the review form.
- The pantry has no lead card: it is a search-and-list page, its foods lead.
- Allergen marks in plain words („Tej van benne", „Tej nyomokban lehet benne").
- A menu that cannot load now offers „Újra"; the old page kept showing the loading state.
- **Not here:** deleting a pantry food exists on no screen today (only the server knows it), so none was invented.
  The settings card „Heti menü" is row 16's; the recipe list the menu opens is row 14b's.

## Kész, ha…

- [ ] Parity: every row above reachable with a still or a test; only the texts he agreed to are gone.
- [ ] Switch off: the old look unchanged (app tests; one still per page).
- [ ] Entries: every row of the table lands on the new face.
- [ ] Looks: light, dark, largest text, smallest iPhone, empty / loading / error / offline, keyboard up, Reduce Motion.
- [ ] The brief's list: search and groups; barcode, photo, link, by hand; unknown barcode; replacing a food's numbers;
      allergen states; swap, approve, regenerate, refit; week with no menu, no allowed recipe; ticking; staples.
- [ ] VoiceOver: every control labelled, the figure hidden (accessibility tree).
- [ ] Canon and first cut: `kanon.md`, `kepek.md`, `IZLES.md`, `elso-valtozat.md` §3.
- [ ] Gates: `KamraMenuPorcelanTests` and the app's tests; BoopKit; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Fresh-context review on the most capable model; Critical and Important fixed.
- [ ] Books; merged and pushed. The phone install is the coordinating session's, on his word.

## Amire most adsz engedélyt

Merge to main and push; dropping the shown texts under „Elhagynám"; no picture budget (0 USD, the running total stays
11.64 USD); small switch lines in `KajaPage.swift` and `PEtelPage.swift` (row 14b edits near them, agreed by message).
No phone install by this session, no server or data change.
