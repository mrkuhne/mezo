# Boop chat: kártyák — a beszélgetésből el is intézi (design + 1. kör terve)

> mezo-r36n9.407 · a tulajdonos 2026-12-12-én jóváhagyta (leírás + 1. kör engedélyei); a kinézet OK-ja a szimulátoros próba után jön.


## Context – miért csináljuk

A beszélgetés ma csak olvas: Boop sokat tud rólad, de semmit sem tud megtenni. A kérésed: mindent el lehessen
intézni a chatből, amit az app tud, és Boop vezessen végig rajta. Az igazi érték szerinted ott van, **amikor
bizonytalan vagy**: Boop tisztáz, reflektál, használja, amit rólad tud, és a végén a döntés meg is történik.

**Amit eldöntöttél:** kártya + egy koppintás · gyors beírás és végigvezetett nagy dolgok is · saját kártya a
beszélgetésben (A út); amihez még nincs kártya, ahhoz Boop a megfelelő képernyőt nyitja meg.

## Mit kapsz

> **Te:** Nem tudom, menjek-e ma edzeni.
> **Boop:** 5 óra 40 percet aludtál, és ma lábnap van. Fáradt vagy, vagy fáj is valami?
> **Te:** Csak fáradt.
> **Boop:** Akkor nem hagynám ki, inkább holnapra tenném.
> `Lábnap: ma → holnap 17:30` **[Áthelyezem]** [Módosítom] [Mégse]

*(kitalált példa)*

**Hogyan viselkedik Boop** (az én javaslataim, itt javíthatsz bele)
- **Bizonytalan vagy:** előbb megnézi az adataidat, egyszerre egy dolgot kérdez, és csak akkor ad kártyát, ha már
  van mit eldönteni. Egyszer elmondja, ha mást javasolna; utána azt készíti elő, amit te választasz.
- **Pontosan tudod, mit akarsz:** nem kérdezget, rögtön jön a kártya. Egy mondatból több kártya is lehet
  („két tojás, fél liter víz, 82,4 kg” → három).
- **Semmi nem íródik be koppintás nélkül.** A beírt „igen” sem elég; olyankor Boop a kártyára mutat.
- **A becslés látszik** („kb.”), és minden szám átírható a kártyán. Szóban is javíthatsz: új kártya jön, a régi lezárul.
- **Koppintás után** a kártya „Kész” állapotú, 24 óráig rajta a *Visszavonom*. Ha közben máshol módosítottad a
  tételt, nem írja felül, hanem szól.
- **Régi kártya nem ragad ott:** ha már nem érvényes (elmúlt a nap, az edzés már megvolt), „Lejárt” lesz.
- **Net nélkül** a kártya látszik, de nem koppintható. Dupla koppintás nem ment duplán.

## A három kör

| Kör | Ami bekerül |
|---|---|
| **1. Napi dolgok** (ez a terv) | étel · víz · súly · kitöltés · naplóbejegyzés · edzés áthelyezése, kihagyása, időpontja · étkezés kihagyása · kímélő mód · esti zárás · **minden más: „Megnyitom” gomb** |
| **2. Nagy tervek, végigvezetve** | súlycél · heti menü és bevásárlás · recept · edzésblokk · évad · rutin · kísérlet |
| **3. A többi** | kamra · kiegészítők · sport rögzítése · Boop beállításai · emberek · Pénz |

A 2. és a 3. kör saját tervet és jóváhagyást kap.

**Kimarad:** gyógyszeradag, jelszavak és fiókok összekötése, teljes előzmények törlése; edzés közbeni
sorozatrögzítés (arra az edzéslejátszó való). Alvás és Apple Egészség: maguktól jönnek.

## Amire most adsz engedélyt (1. kör)

- A leírás és a terv mentése, majd **szimulátoros próba** a kártyákról. **Itt egyszer megállok**, hogy megnézd.
- A kinézet OK-ja után kérdés nélkül végig: építés, ellenőrzés, beolvasztás, élesítés, telepítés a telefonra, Notion.
- Éles adatbázis: **egy új, üres tábla** a kártyáknak. Meglévő adat nem változik. Visszaút: a funkció kikapcsolása.
- Az éles próbánál egy vízbejegyzést rögzítek és rögtön vissza is vonok.
- Pénz: nincs új előfizetés; a chat kérdésenként kicsit több AI-t használ, ételnél még egy becslés fut. A valós
  költséget a próbakérdéseken mérem, és a végén megírom.
- A te dolgod: a próba megnézése, és a telefon feloldása a telepítéskor.

---

## Megoldás (technikai rész)

### Approaches
A) tipizált kártya + képernyőnyitás tartaléknak — **választott**. B) csak mélylink: kilép a beszélgetésből.
C) generikus API-hívó: gyenge áttekinthetőség, sok hibalehetőség 200+ írásnál.

### Alapelv: az AI csak javasol, a koppintás ír
1. **`propose_*` eszközök** a meglévő tervezőkörben (`TurnPlanner` → `PlanValidator` → `PlanExecutor`). Domainadatot
   **nem írnak**: ellenőriznek, piszkozatot készítenek, és a kör javaslatgyűjtőjébe teszik. Az eredményt a válaszoló
   hívás is látja, így a szöveg és a kártya egyezik. Hiányzó adatnál „hiányzik: …” eredmény → Boop rákérdez.
2. **Mentés** a válasszal (`ChatService.completeTurn`): `chat_action` tábla — owner, message_id, type, payload jsonb,
   status (PENDING/DONE/UNDONE/DISMISSED/SUPERSEDED/EXPIRED), expires_at, executed_at, undo jsonb, version. Külön tábla,
   mert a `tool_outcomes` 90 nap után törlődik.
3. **Végrehajtás külön kérésben:** `POST /api/companion/actions/{id}/confirm` (opcionális átírt payload), `/undo`,
   `/dismiss`. Sorzár + újraellenőrzés + egyszeri végrehajtás egy tranzakcióban; a `chat_action.id` a `clientRef` ott,
   ahol a szolgáltatás támogatja. Ismételt confirm ugyanazt az eredményt adja vissza.

Nem a Spring AI `requiresConfirmation` megoldása: az a 2.1-től van (itt 2.0.1), a szüneteltetett modellkör pedig nem
illik a saját tervezőkörhöz.

### Backend
- **Új szelet: `feature/chataction`** (controller, service, entity, repository, handler-ek). Függhet a companiontól és
  a domainektől, rá senki. A companion csak egy új `companion/port` interfészt lát (javaslat készítése, kártyák
  betöltése), így a `feature_slices_are_cycle_free` nem sérül.
- Handlerenként: `type`, payload-séma, `draft`, `validate`, `execute`, `undo`. **Meglévő szolgáltatásokra épül:**

| Kártya | Végrehajtás | Visszavonás |
|---|---|---|
| étel | `MealAiDraftService.draft` → `MealService` mentés | étkezés törlése |
| víz · napló | meglévő mentés | meglévő törlés |
| súly | meglévő mentés | **új törlés kell** (ma nincs) |
| kitöltés · esti zárás | meglévő mentés | előző állapot visszaírása, vagy ha nem volt, törlés |
| edzés másik napra / időpontra | `capacity` `MOVE_SESSION_DAY`, `SHIFT_SESSION_TIME` | adjustment törlése |
| edzés/étkezés kihagyása | `train/skips` szolgáltatás | skip törlése |
| kímélő mód | `train/recovery` | recovery törlése vagy előző állapot |
| képernyő megnyitása | nincs írás; zárt céllista | – |

- **Ellenőrizendő az első lépésben:** a capacity-áthelyezés ma javaslathoz kötött (`ProposalService.accept`); ha közvetlenül
  nem hívható, kap egy közvetlen belépési pontot ugyanazokkal a szabályokkal (üres nap, azonos hét).
- **Szövegek együtt:** `ConversationTurnService.VOICE`, `TurnPlanner.planConversation`, `ChatService` régi prompt:
  „nem tudsz módosítani” → „javasolhatsz kártyát, a koppintás végzi el”; plusz a fenti viselkedési szabályok.
- **`ActionClaimCheck` marad.** Boop koppintás előtt továbbra sem mondhatja, hogy „felírtam”. A végrehajtott kártyák
  állapota bekerül az előzménybe; a múlt idejű állítás csak ilyenkor megengedett.
- A `MealAiDraftService` ne tartson adatbázis-kapcsolatot az AI-hívás alatt; a lépésidő-korlátot ehhez nézni.
- Kapcsoló: `mezo.companion.actions.enabled` + típusonkénti lista. `FakeCompanionLlm` kap `[fake-propose]` ágat.
- **Biztonság:** csatolt fájl vagy kép szövege nem válthat ki kártyát, csak a felhasználó üzenete.

### API és iOS
- `companion.yml`: `MessageResponse.actions[]` + a három végpont; Liquibase; Swift és Java újragenerálása.
- `BoopCore/Chat`: `ChatAction` modell (laza dekódolás, ismeretlen típus → nem jelenik meg), `ChatAPI` zárások,
  `ChatStore2` confirm/undo/dismiss a meglévő `decide`/`undo` mintára, visszagörgetéssel.
- `ios/Boop/BoopChat/ChatActionCard.swift` a `ChatAnswerView` alá (minta: `TurnMemoryChips`); *Módosítom* a kártyán belül
  nyílik, ételnél tételenként. Színek, ikonok a meglévő készletből, emoji nincs.
- **Frissítés:** új, kicsi jelzés („ez a terület változott”), amelyre a Ma, Étel, Edzés, Súly és Napló tárolói
  újratöltenek; ma ilyen nincs.
- *Megnyitom*: `ShellPage` célra navigál.

### Lépések
0. bd-jegy a `mezo-r36n9` alatt (a `mezo-wdtdp` ebbe olvad, megjegyzéssel), `_jegyek.json` sor, *Kész, ha…*; a spec és a
   terv a `docs/superpowers/` alá. Indulás előtt: nyitott munkák ellenőrzése — a `mezo-r36n9.405` (közös felületelemek)
   érintheti a chat fájljait; a `.321` és a `.399` kódja már a mainen.
1. **Szimulátoros próba** saját ágon: étel, áthelyezés, három kártya egyszerre, módosítás, kész/visszavonva/lejárt/hiba,
   kis kijelző, legnagyobb betű. → **tulajdonosi OK**
2. Alap végigvezetve **vízzel**: tábla, port, végpontok, kártya, visszavonás, frissítési jelzés.
3. Súly, napló, kitöltés, esti zárás.
4. Étel (becslés, tételenkénti szerkesztés).
5. Edzés: áthelyezés, időpont, kihagyás, kímélő mód; étkezés kihagyása.
6. „Megnyitom” tartalék és a bizonytalan helyzetek beszélgetésvezetése, élő próbakérdésekkel hangolva.
7. Átnézés, élesítés, telepítés, dokumentáció, Notion.

Minden lépés külön beolvasztható; a kapcsoló a 7. lépésig az éles rendszerben ki van kapcsolva.

### Prior art
- [Jóváhagyás mint protokoll](https://hackernoon.com/human-approval-is-a-protocol-not-a-button): tárolt javaslat, lejárat,
  egyszeri végrehajtás, újraellenőrzés — átvéve (egy szerző véleménye).
- [Spring AI tool confirmation](https://docs.spring.io/spring-ai/reference/api/tools/tool-call-confirmation.html) — elvetve, lásd fent.
- [WWDC25 275](https://developer.apple.com/videos/play/wwdc2025/275): a kártya csak megjelenít, a *Mégse* teljes értékű — elv átvéve.
- Vezető egészségappok megerősítő kártyáiról nem találtunk elsődleges forrást.

### Codebase terrain
Fő fájlok fent. Csapdák: a `PlanExecutor` párhuzamos és időkorlátos, ezért **ott írás nem futhat**; a kártyát menteni
kell, mert az app a `done` sort veszi át; a system üzenetek sorrendje a gyorsítótár miatt nem változhat (`.399`).

## Ellenőrzés
- **Backend** (`-Dmezo.test.use-testcontainers=true`): handlerenként confirm + undo; dupla és egyidejű confirm; lejárt;
  közben megváltozott tétel; idegen felhasználó kártyája; fájlszöveg nem vált ki kártyát; `ArchitectureTest`.
- **iOS:** BoopKit- és Boop-tesztek (`xcodebuild test`): dekódolás ismeretlen típussal, visszagörgetés hibánál, net nélkül.
- **Beszélgetéspróba a valódi modellel,** kb. 20 kérdés: bizonytalan helyzet (kérdez, nem siet), egyértelmű kérés (nem
  kérdez), több tétel, „igen” szöveggel, tiltott kérés (gyógyszer), sima csevegés (nincs kártya). Itt mérem a költséget is.
- **Szimulátor:** minden kártya végig, VoiceOver, legnagyobb betű, csökkentett mozgás, kis kijelző.
- **Élesben:** víz rögzítése és visszavonása a chatből, a sor ellenőrzése az adatbázisban, végigjárás a telefonon.
- `gen-codemap`, `lint-docs` 0 hiba; `companion.md`, `boop-ios.md`, a *Mit tud a beszélgetés* és a *Boop fül* kézikönyvoldal.
