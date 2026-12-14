---
cim: Értesítések a csengő mögött
szint: Funkció
terulet: Ma
allapot: Élesben
hol: [iPhone app]
szulo: 00-attekintes
szakasz: [B5]
osszefoglalo: Minden fül fejlécében egy csengő; a rajta lévő szám mutatja, hány teendő vár rád, koppintásra kinyílik a lap egy-egy kártyával és egy gombbal, ami egyenesen a helyére visz.
---

## Mit csinál
Mind a négy fül (Ma, Napló, Edzés, Test) fejlécében ott a csengő. A piros szám azt mutatja, hány dolog vár rád
most; ha nincs semmi, nincs szám. A csengőre koppintva kinyílik az **Értesítések** lap, rajta minden teendőhöz egy
kártya és egy gomb:

| Kártya | Mikor látszik | A gomb hova visz |
|---|---|---|
| **Kész a jövő heti menü** | a menü elkészült, de még nem hagytad jóvá (a menü napjától a hét kezdetéig) | Étel → jövő heti menü, ahol a „Jóváhagyom” gomb is van |
| **Lezárhatod a hetet** | nyitva a múlt heti összefoglaló | Napló → A heted |
| **Nyitva az esti bejelentkezés** | este 18:00-tól, amíg nem jelentkeztél be | Napló |
| **Holnap reggel mérj** | szerdától szombatig este 18:00-tól, ha ezen a héten még kevés napon mértél a heti tanuláshoz | Test → Súly |

Kártyánként egy **„Később”**: aznap éjfélig félreteszi (a szám is csökken). Felül **„Mind olvasott”**: eltűnnek a
piros pöttyök, a teendők maradnak. Alul a **„Korábban”** rész: amit az elmúlt két hétben elintéztél, és ha a menüt
jóváhagytad, a kész bevásárlólista.

A két „hangos” teendőnél a **telefon is szól**: a menünél a menü napján, a menü idejénél fél órával később
(például szombat 18:30), a mérésnél aznap este 20:00-kor. Ha közben elintézted, nem szól.

## Hogyan működik
A telefon maga rakja össze a listát abból, amit az app már amúgy is betölt (a heti menü állapota, A heted,
a mai napló, a mérések). Nincs hozzá új szerverfunkció és nincs távoli értesítés: a két telefonos jelzést a
telefon ütemezi be magának, és minden appmegnyitáskor újraszámolja — ami már nem igaz, azt visszavonja.

Egy kártya akkor tűnik el, amikor a dolog valóban elintéződött (például jóváhagytad a menüt), vagy amikor a gombjára
koppintottál — ilyenkor a „Korábban” alá kerül. Ha csak megnézted a menüt, de nem hagytad jóvá, másnap újra ott van.

## Miért így
- **A telefon számol, nem a szerver** (tulajdonosi döntés, 2026-12-14): a távoli értesítés nincs beállítva, és
  minden adat már a telefonon van — így gyors, és nem kerül pénzbe.
- **A mérés csak akkor szól, ha kevés** (tulajdonosi döntés, 2026-12-14): a heti tanuláshoz hetente legalább két
  mérési nap kell; ha megvan, nincs mit szólni.
- **Csak két dolog szól a telefonon** (tulajdonosi döntés, 2026-12-14): a többi a csengőn elég, nem akarunk
  zajt a zsebben.

## Beállítások
- A telefonos jelzéshez az app értesítési engedélye kell (iPhone Beállítások → Boop → Értesítések). Ha nincs
  engedély, a csengő ugyanúgy működik, csak a telefon nem szól. A csengő maga sosem kér engedélyt.
- A heti minimum mérési napok száma a Testadatok heti tanulásából jön (alapból 2).

## Adattáblák
- A telefonon fiókonként egy kis fájl: melyik teendőt láttad, melyiket tetted félre éjfélig, melyiket intézted el
  és mikor. Két hét után törlődik. Szerveren nincs új tábla.

## Mi jön még
- Az új Atlas-külső (Grafit) ugyanezt a csengőt kapja meg.

## Mi marad ki
- Nincs szerverről érkező (távoli) értesítés.
- A bevásárlólista nem szól és nem teendő, csak a „Korábban” alatt látszik.
- Az esti bejelentkezés és A heted nem szól a telefonon (azoknak megvan a saját emlékeztetőjük).

## Szabályok
- Sosem nyit üres oldalt: ha valamelyik rész még nem töltődött be, annak a kártyája nem jelenik meg.
- A fal saját menü-emlékeztetője és a csengő menüjelzése nem szól egy órán belül kétszer.
