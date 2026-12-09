---
cim: Rutin
szint: Funkció
terulet: Terv
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [B6, Újratervezés]
osszefoglalo: A Rutin néhány hétre szóló terved: egy 20 lépéses, félbehagyható varázsló felépíti, és egyetlen jóváhagyással az egész appot ehhez állítja — a célt, a kalóriát, a hetet, az edzésblokkot, az étkezéseket, a kiegészítőket és az alvást.
---

## Mit csinál
A **Rutin** az Évad új neve és új módja. Egy Rutin 4–8 hétig tart, egy céllal és egy edzésblokkal (mezociklussal), ami
ugyanolyan hosszú, és a Rutinnal együtt indul. Éves terv nincs: egy Rutin, egy blokk.

**A Ma tetején egy Rutin kártya** mutatja, hol tartasz. Öt állapota van:
- még nincs Rutinod: „Építsük fel a Rutinod”;
- félbehagytad a varázslót: „Folytasd (N / 20)”;
- még nem indult el: „indul: <nap>” (például „indul: dec. 14.”);
- fut: „N. hét / M”, mellette a mai kalóriád;
- lejárt.
Ha a Rutinod tervezett vagy fut, a kártya a **Rutin oldalt** nyitja, különben a varázslót.

**A Rutin oldal:** hétgyűrű, a Rutin neve és időszaka, a mai súlyod, egy tempó-jelzés, a súlygörbe, és három csempe a
blokkról, az ételről és az alvásról. Két gomb van rajta:
- **„Rutin módosítása”** — ugyanaz a varázsló nyílik meg az összegző lépésnél, a mostani Rutinoddal kitöltve. A futó
  edzésblokk és az indulás napja megmarad, kivéve ha új programot választasz.
- **„Rutin lezárása”** — megerősítés után még ma lezárja a Rutint. Az edzésblokkod fut tovább, amíg új Rutint nem építesz, és az adataid megmaradnak.

**A varázsló** 20 számozott lépés, plusz a bevezető, a közbeszúrt kis lapok, az „Építem” és a „Kész”. Végigmész a
testadataidon, a célodon (fogyás, tartás, lean bulk, izomépítés, mindegyiknél 2–3 tempóval), a napi mozgásodon, az
edzés- és sportnapjaidon, a hét képén, az étkezéseid számán, az étkezési korlátaidon, a célokon és határokon, a
kiegészítőkön, a kedvenc receptjeiden és a kamrádon, az első heted menüjén és az alvásodon. Bármelyik lépésnél
kiléphetsz („Félbehagyod?”), és a Ma kártyáról ott folytatod, ahol abbahagytad. A végén **egyetlen jóváhagyás** menti az
egészet; ha valami nem sikerül, semmi sem változik, a kitöltött lépéseid megmaradnak. Az új Rutin a következő
hétfőn indul (vagy még ma, ha azt választod).

## Hogyan működik
1. A telefon lépésenként tárolja a kitöltést, így félbehagyható és folytatható.
2. Minden lépésnél a háttérrendszer előre kiszámolja a következményeket (kalória, hét, alvás), és megmutatja.
3. Jóváhagyáskor a háttérrendszer egyetlen lépésben menti a Rutint, az edzésblokkot, az étkezések számát, az
   érzékenységeidet és a saját célértékeidet.
4. Közvetlenül utána a telefon elmenti a kiegészítőket és elkészíti az első heti menüt; ha ez valamiért nem sikerül,
   a Rutin attól még él, és a menüt az Étel szobában pótolhatod.
5. Az étkezési mód három közül választható (egyenletes, napfüggő, erős ciklus); a heti összes kalória mindháromnál ugyanannyi.

## Miért így
Eddig a célt, az alvásigényt, a blokkot és az étkezések számát négy különböző helyen lehetett átírni, és ezek
ütötték egymást. A tulajdonos döntése (2026-12-09): ami a Rutiné, az **csak a Rutinban** módosítható; egy Rutin egy
blokk; az éves tervet most elengedjük; a varázsló félbehagyható. Lásd a Döntések naplót (R1–R8).

## Beállítások
Nincs külön kapcsoló a használathoz; a funkció egy kiadási kapcsolóval került élesre (`RutinFeature`, a telefonon).

| Beállítás | Mit állít | Alapérték |
|---|---|---|
| Rutin hossza | A Rutin és a blokk hossza, 4–8 hét | a varázslóban választod |
| Étkezési mód | Egyenletes · napfüggő · erős ciklus | napfüggő |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `season` | A Rutin (a háttérrendszerben továbbra is „season”) |
| `biometric_profile` | A testadataid, köztük a napi lépésszámod |

## Mi jön még
A **vasárnapi heti Rutin-átnézés** (külön jegyen): a hét végén egy rövid végigjárás a Rutin alapján.

## Mi marad ki
- **Éves terv:** egy Rutin = egy blokk, ezért a 52 hetes térkép és a „Következik” kártya eltűnt.
- **Régi vezetett beállítás:** a Test fülön és az első indításkor a varázsló veszi át.
- **Korábbi Rutinok oldal:** még nincs az appban.
