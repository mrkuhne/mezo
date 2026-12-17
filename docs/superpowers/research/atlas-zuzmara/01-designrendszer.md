# Atlas · Zúzmara — tervezési rendszer

> Kísérleti ág `spike/atlas-zuzmara`, jegy `mezo-r36n9.439`. A kánon (koncepció, szabályok) a
> [`00-kreativ-irany.md`](00-kreativ-irany.md); ez a fájl a rendszer teljes leltára. Kód:
> `ios/BoopKit/Sources/BoopDesign/Zuzmara/` (minden név `ZM` előtaggal).

## 1. Elv egy mondatban

Fagyott tábla: tejfehér és mély palakék csempék, köztük **egyetlen** nagy pala „fókuszcsempe” képernyőnként, egy
téli **ablak** oldalanként, és a **kör alakú érme** mint aláírás-műszer. A szín visszafogott: a gleccserkék az
egyetlen kiemelő szín, minden más tinta és fagy.

## 2. Színek (világos és sötét külön tervezve)

> **3. kör (2026-12-17):** meleg törtfehér alap és öt téma-pasztell (`ZMTopic`), részletek:
> [`09-fenyalak.md`](09-fenyalak.md). A kékek változatlanok és dominánsak.

| Token | Világos | Sötét | Mire |
|---|---|---|---|
| `ground1` / `ground2` | `#F7F1E8` / `#E9E4DE` | `#0B121A` / `#111C27` | a lap alja (függőleges átmenet + halvány fagyfény) |
| `milk` | `#FFFCF6` | `#16212D` | az alap csempe |
| `slateA` → `slateB` | `#2B4760` → `#42657F` | `#BFD5E6` → `#E7F1F8` | fókuszcsempe (sötétben **jégcsempe**: világos lap sötét tintával) |
| `sunk` | `#F1EBE1` | `#0E1822` | „kút” a csempén belül (sor, következő lépés) |
| `ink` / `ink2` / `ink3` | `#122131` / `#46596A` / `#6E7F8E` | `#EEF4F8` / `#A7B7C4` / `#75879A` | szöveg három szinten |
| `onSlate` / `onSlate2` | `#F2F8FC` / `#B6CBDB` | `#10243A` / `#3C5871` | szöveg a fókuszcsempén |
| `glacier` (+`glacierSoft`) | `#3F7CAE` | `#8DBBE0` | az egyetlen kiemelő szín: kiválasztott nap, aktív fül, elsődleges gomb |
| `good` / `watch` | `#3D8F7B` / `#C0453F` | `#7CC7B2` / `#F08F86` | cél felé zöld, határ felé piros |
| `steel` | `#7890A6` | `#9FB3C6` | második adatsor |
| `hairline` | `#1E3A52` 10 % | fehér 8 % | elválasztók, keretek |

A sötét mód nem a világos invertálása: a talaj mélyebb éjkék, a tejcsempék fényt nyelnek, a fókuszcsempe pedig
megfordul (jégfehér) — így sötétben is egy világos pont vezeti a szemet, ahogy a referencián a fehér csempék.

## 3. Tipográfia

| Szerep | Betű | Megjegyzés |
|---|---|---|
| Oldalnév | rendszer `.largeTitle`, **light** | nagy, vékony, sok levegő („Ma”, „Étel”) |
| ATLAS védjegy | `.title3` bold, 5 pt betűköz, gleccserkék (összecsukva `.caption`) | minden fő oldal fejlécének egyetlen sorában, mindig látszik |
| Címke (`ZMLabel`) | `.caption2` semibold, nagybetű, 1,4 pt köz | csempék neve |
| Szám (`ZMNumeral`) | rendszer **light**, monospace számjegy, `numericText` átmenet | a műszerek nyelve: vékony, nagy |
| Atlas hangja (`ZMVoice`) | **serif italic** (`.callout` / `.title2`) | csak ott, ahol Atlas beszél |
| Törzs | `.subheadline` / `.footnote` | minden Dynamic Type méretben skálázódik |

## 4. Tér, sarok, mélység

- Lapszél 16 pt, csempék közt 10 pt (a referencia szoros mozaikja), csempe belső 14–18 pt.
- Sarok: csempe 22 pt, belső elem 18 pt, gomb/érme kapszula vagy kör — „continuous” görbe mindenhol.
- Mélység: tejcsempe = 1 pt fehér él + nagyon puha, kékes árnyék (világosban 10 %); pala csempe = belső fénycsík
  felül. Üveg (Liquid Glass) csak a lebegő krómban: alsó sáv, érmegombok, összecsukott fejléc.

## 5. Komponensek (az oldalak csak ezeket használják)

| Komponens | Mire |
|---|---|
| `ZMPage` | görgethető oldal: fejléc + tartalom, húzásra frissítés, összecsukott fejlécsáv 150 pt görgetés után, görgetési jel a sávnak |
| `ZMHeader` | egyetlen sor: ATLAS + „Vissza ma” (másik napon) + naptár- és beállítás-érme; alatta a **közös hétsáv**. Oldalcím és dátumsor nincs (tulajdonos, 2026-12-13) |
| `ZMWeekStrip` / `ZMWeekDay` / `ZMDayMark` | hét nap, kiválasztott gleccser-érme (együtt csúszik), mai gyűrű, oldalanként saját jel: gyűrű / pipa / pötty / kész / elmaradt; söprés = előző/következő hét |
| `ZMTile` / `ZMTapTile` | csempe: `milk`, `slate`, `tinted`, `topic(…)`, `clear`; a koppintható változat nyomásra 0,97-re húzódik + könnyű rezgés |
| `ZMPair` | két csempe egymás mellett (1:1 vagy 3:2), nagy betűméretnél egymás alá kerül |
| `ZMCoin` | az aláírás-műszer: érme szám + címke + vékony haladásgyűrű (körvonal / telt / kiemelt) |
| `ZMDial` | fagytüske-tárcsa: 60 vonás, a kitöltött vonások mutatják az értéket, a célsáv a peremen |
| `ZMSpark`, `ZMBars`, `ZMTicks`, `ZMMeter` | vékony vonalgrafikon sávval és hiányzó napokkal; oszlopok; vonássor (lépés, kísérlet napjai); mérőcsík határvonallal |
| `ZMButton`, `ZMChip`, `ZMPillToggle`, `ZMRowLink`, `ZMSectionHead` | elsődleges/csendes/pala gomb; címke-kapszula; kapszulás váltó (mint a referencián); sor nyíllal; szakaszfej |
| `ZMWindow` | a téli ablakcsempe: jelenet + alsó sötétítés + fehér szöveg; oldalanként egy |
| `ZMFigureWindow` / `ZMFigure` | a fényalak a Ma és a Test nagy képén, fényekkel a mért helyeken |
| `ZMSkeletonTile`, `ZMEmptyTile`, `ZMErrorTile`, `.zmShimmer` | töltés (fagyos csillogás), üres állapot teendővel, hiba/nincs net „Újra” gombbal |
| `ZMNavBar` | alsó sáv: öt fül kapszulában + Atlas-érme + „+”; összecsukva: aktív fül érméje + „Kérdezd Atlastól” mező mikrofonnal + „+” |
| `ZMGlyphView` | saját vonalikon-család (34 jel, 24-es rács, 1,6 pt vonal, kerek végek) |

## 6. Ikonok

Saját rajzolt család (`ZMGlyph`): a fülek (ma = felkelő nap a horizonton, étel = tál gőzzel, napló = nyitott könyv,
edzés = súlyzó, test = alak), Atlas = hatágú jégkristály, valamint 28 eszközjel (naptár, mikrofon, alvás, víz, súly,
szív, pulzus, lépés, láng, levél, szikra, óra, könyv, kávé, pohár, kapszula, futás, kereső, lista, cél, hullám…).
SF Symbols nincs a Zúzmara-felületeken.

## 7. Adatmegjelenítés

- Egy grafikon = egy kérdés. Vékony (1,5 pt) vonal, a szokásos sáv halvány mező, a mai pont telt kör.
- Hiány = szakadás, sosem nulla. Becsült rész szaggatott.
- Szám mindig a grafikon fölött, mértékegységgel; a grafikon csak alakot mutat.
- Szín: gleccserkék az elsődleges sor, `steel` a második; állapot csak `good`/`watch` pöttyön, nem a vonalon.

## 8. Állapotok

| Állapot | Megjelenés |
|---|---|
| Töltés | a csempék helyén fagyos csontváz, csillogás (Reduce Motion alatt áll) |
| Üres | `ZMEmptyTile`: jel, cím, egy mondat, egy teendő (pl. „Kapcsold össze”) |
| Hiba / nincs net | `ZMErrorTile` a lap tetején „Újra” gombbal; a fejlécen „nincs net” címke; a meglévő adat marad |
| Múltbeli nap | a hétsávon kiemelt nap + „Vissza ma” kapszula a fejléc sorában; csak az adott naphoz tartozó blokkok |
| Jövőbeli nap | csak Étel és Edzés enged előre (menü, tervezett edzés); a többi oldalon a jövő napjai zárva |

## 9. Hozzáférhetőség

- Minden koppintható elem legalább 44×44 pt, VoiceOver-címkével és tipppel („Megnyitja …”).
- Dynamic Type a legnagyobb méretig: a párok egymás alá kerülnek, csak a sűrű műszerek (tárcsa, hétsáv) vannak
  felülről korlátozva.
- Kontraszt: tinta a tejen ≥ 7:1, `ink2` ≥ 4,5:1; a fókuszcsempén `onSlate` ≥ 7:1.
- Reduce Motion: rugók helyett 0,2 s áttűnés, nincs lépcsőzetes beúszás, nincs vonalrajzolás.
