# Boop chat: nagy tervek végigvezetve (2. kör, design + terv)

> mezo-r36n9.414 · a mezo-r36n9.407 folytatása · irány: **A, kettébontva** (tulajdonosi döntés, 2026-12-12).
> Állapot: jóváhagyásra vár.

## Miért
Az értéket az adja, ha a tulajdonos **bizonytalan**, és Boop azzal segít tisztázni, amit az appból tud. Az 1. kör a napi
dolgokat hozta. Itt a nagy tervek jönnek: kevés kérdés, gyors vázlat, szóban javítható, a végén egy tudatos igen.

## Cél, nem cél
- **Cél:** szokás, recept, Rutin (súlycél + edzésblokk + évad), heti menü + bevásárlás, kísérlet a beszélgetésből.
- **Nem cél:** Rutin elfogadása kártyán; futó Rutin lezárása; meglévő szokás/recept szerkesztése vagy törlése; új
  edzésgyakorlatok összeállítása a chatben (a végigvezetőben marad); az RPG app (`ios/Rpg`).
- **Kudarc lenne:** kérdőívvé váló beszélgetés; vázlat, amely felülírja a félbehagyott Rutint szó nélkül.

## Sorrend és ok
Élesben **nincs aktív évad**, és a heti menü meg a kísérlet aktív évadhoz kötött (`requireActive`). Ezért:
1. **Szokás + recept** (ma is működik) → 2. **Rutin átadása** → 3. **Heti menü + kísérlet** (a Rutin indulásától él).

## Közös viselkedés
- Amit az app tud, azt nem kérdezi. Legfeljebb 3 kérdés, egyszerre egy; aztán vázlat, jelölt feltételezésekkel.
- „Csináld meg, ahogy gondolod” → rögtön vázlat.
- Szóbeli javítás: új kártya `correction=true`, a régi lezárul, a változott sorok **„változott”** jelölést kapnak.
- A még nem koppintott terv-kártya **7 napig** él (a napi kártyák a nap végéig). Koppintáskor újraellenőrzés.
- Hiányzó feltétel (nincs Rutin, nincs engedett recept) → nincs kártya; Boop megmondja, mi kell, és felajánlja.
- Minden más az 1. kör szerint: csak a koppintás ír, 24 óra visszavonás, offline nem koppintható.

## A kártyák

| Kártya | Vázlat (írás nélkül) | Koppintás | Visszavonás |
|---|---|---|---|
| `habit` | cím, miért, mikor/mi után, melyik lánc; XP és készség alapérték; mindig kézi pipa | `HabitAdminService.createDef` | `deleteDef`; ha már pipált rá: `CHAT_ACTION_CHANGED` |
| `recipe` | `RecipeWorkshopService` új `preview` ága: nincs `ensureItem`, az LLM-hívás tranzakción kívül; javításnál az előző vázlat a `draft` | katalógustétel → `addFromCatalog`, majd `RecipeService.create` (`clientRef` = kártya id) | recept törlése; ha azóta szerkesztett vagy ettek belőle: `CHANGED`. A polcra került tétel marad |
| `rutin` | `firstDraft` (vagy a futó Rutin) + a megadott mezők, `previewDraft` számaival | **szerver nem ír**; az app a `RutinDraftStore`-ba teszi, és megnyitja a végigvezetőt az összefoglalónál | nem kell: elfogadás csak a végigvezetőben |
| `menu` | a `MenuPlanner` tiszta terve; `generate` kettébontva: `plan` (tiszta) + mentés | hét mentése + `approve` (bevásárlólista) | új `MenuService.revert`: lista törlése, előző állapot vissza; ha már pipált a listán vagy cserélt: `CHANGED` |
| `experiment` | cím, hossz 7–28 nap (alap: 14), tárgy | `ExperimentService.create` | `dismiss`; ha már jelölt napot: `CHANGED` |

Szabályok a vázlatnál:
- **Szokás:** láncban legfeljebb 5 aktív; ha tele van, Boop megmondja, és másik láncot vagy cserét ajánl.
- **Recept:** allergia és kerülendő (`SensitivityProfile`) szűrése; ütközésnél nincs kártya, hanem másik alapanyag.
- **Rutin:** a tempót a meglévő cél-ellenőrzés fogja; a túl gyors fogyásra nincs kártya, Boop megmondja a határt. Van
  félbehagyott vázlat → a telefon megkérdezi: „Lecseréled a félbehagyott Rutinodat?” Futó Rutinnál a módosító út
  nyílik (`RutinDraft(modifying:)`), Boop változtatásaival.
- **Menü:** alapból a jövő hét; jóváhagyott hetet nem tervez újra, azt megmondja.
- **Kísérlet:** egyszerre egy futhat; ha fut, Boop azt mutatja.

## Megjelenés
Az 1. kör kártyakerete (`ChatCardFrame`, `ChatActionEditor`). Új belső részek:
- **szokás:** cím nagyban, „mikor” és „miért” sor; cím, lánc és időzítés átírható.
- **recept:** név, adag, kcal és fehérje egy adagra, az első 5 hozzávaló + „és még N”; *Megnézem* teljes lap
  lépésekkel, ahol az adag és a mennyiség átírható.
- **Rutin:** cél → cél-súly, hetek, edzésnapok sávja, alvás, napi kcal; gomb: **Átnézem a végigvezetőben**.
- **menü:** hét nap összecsukva, vacsora a címsorban; *Megnézem* teljes lap napokra; „Kérek másikat”.
- **kísérlet:** cím, naptár-sáv a hosszal, kezdő és záró nap; hossz átírható.

## Technikai rész
- **Backend** (`feature/chataction`): 5 új handler a meglévő szerződésre; `ChatActionHandler.validFor()` (alap: nap vége,
  terv: 7 nap); `propose_habit|recipe|rutin|menu|experiment` a `ProposeTools`-ban; `types` lista bővül.
  Szeletek: `MenuService.plan/revert`, `RecipeWorkshopService.preview`. Season/goal ciklus-kivételek miatt a
  `ArchitectureTest` minden lépésben fut.
- **Rutin handler:** `execute` nem ír domainadatot; „kész” = átadva. A kártya `payload`-ja a teljes `SeasonDraft`.
- **Beszélgetés:** `PROPOSE_RULES` + `WITH_CARDS`: kérdezési szabály, feltételezések jelölése, hiányzó feltétel.
- **Időkorlát:** propose lépés 45 mp; a recept LLM-hívása 30 mp saját korláttal, utána „nem sikerült, újra?”.
- **iOS:** `ChatAction(Text)` új típusok; `ChatPlanCards.swift`; `ChatPlanSheet.swift` (recept, menü teljes lap);
  `RutinDraftStore` betöltés + `RutinWizardCover` nyitása a chatből; `cardWritten` jelzés szokásra, receptre, menüre, évadra.
- **API:** a `companion.yml` payload-ja már szabad objektum; nincs új végpont, **nincs adatbázis-változás**.
- Régi app + új szerver: ismeretlen típus nem rajzolódik ki, ezért a típusok élesben **a telepítés után** kapcsolnak be.

## Lépések
0. Jegy, `_jegyek.json` sor, ez a leírás.
1. **Szimulátoros próba:** öt kártya, recept- és menülap, „változott”, hiányzó feltétel, kis kijelző, legnagyobb betű →
   **tulajdonosi OK** (egyszeri megállás).
2. Szokás végig (handler, eszköz, kártya, visszavonás, `validFor`).
3. Recept (preview ág, allergia, teljes lap, szóbeli javítás).
4. Rutin átadása (új és módosító út, félbehagyott vázlat kérdése).
5. Heti menü (plan/revert) és kísérlet.
6. Beszélgetéspróba a valódi modellel: a meglévő 23 + kb. 20 új, kitalált eset; hangolás; költségmérés.
7. Friss átnézés, teljes ellenőrzés, beolvasztás, élesítés, telepítés, bekapcsolás, dokumentáció, Notion.

## Kész, ha…
- [ ] Handlerenként: vázlat nem ír, koppintás egyszer ír, visszavonás visszaállít, `CHANGED` ha közben módosult, idegen kártya 404.
- [ ] Recept vázlata nem tesz tételt a polcra; allergén nem kerülhet kártyára.
- [ ] Rutin kártya nem ír a szerveren; félbehagyott vázlat csak külön igenre cserélődik; a végigvezető a kitöltött értékekkel nyílik.
- [ ] Nincs aktív Rutin → menüre és kísérletre nincs kártya, érthető válasz van.
- [ ] Beszélgetéspróba: legfeljebb 3 kérdés a vázlat előtt; tiszta kérésre rögtön kártya; a régi 23 eset nem romlik.
- [ ] Teljes backend-tesztsor **helyben végig** zöld, `ArchitectureTest`; BoopKit + Boop `xcodebuild test`.
- [ ] Legnagyobb betű, VoiceOver-feliratok, csökkentett mozgás, kis kijelző, offline, hiba; sima görgetés a receptlapon.
- [ ] `companion.md`, `boop-ios.md`, `season.md`, `recipe.md`, `habit.md`, kézikönyv; `gen-codemap`, `lint-docs` 0 hiba.
- [ ] main, deploy zöld, telefonon fent, bekapcsolva.

## Approaches
A) önálló kártyák + Rutin átadása a végigvezetőnek — **választott**. B) a Rutin elfogadása is kártyán — elvetve: nem
visszavonható, nem átlátható. C) csak beszélgetés és képernyőnyitás — elvetve: minden beírás a tulajdonosé marad.

## Prior art
- [OpenAI deep research](https://help.openai.com/en/articles/10500283-deep-research-in-chatgpt): rövid tisztázás →
  szerkeszthető terv → futtatás; átvéve.
- [Apple HIG, Generative AI](https://developer.apple.com/design/human-interface-guidelines/generative-ai): a javítás és
  visszavonás az eredmény mellett, látható visszajelzés a változásról, konkrét haladási szöveg; átvéve.
- A kérdések ideális számára és a teljes lapos áttekintésre nem volt elsődleges forrás; ez saját döntés.

## Codebase terrain
Minták: `chataction/service/*Handler`, `MealAiDraftService.preview`, `RutinDraftStore`, `RecipeReviewBody`, `EtelMenu`.
Csapdák: a `generate` ma ír; a műhely a tranzakcióban hív AI-t és polcra tesz; `clearForeignFields` a szokásnál; Linuxon
finomabb óra (mikroszekundumra vágni). Szomszédos munkák: `.409` (recept oldalai — nem nyúlunk hozzájuk), `.380`
(szokások), `.331` (vasárnapi átnézés, erre épülhet), `mezo-iooxb` (tempóváltás nem számol újra — a módosító út érinti).
