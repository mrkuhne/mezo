# 14. Living Atlas — a végleges kompozíció és a komponensrendszer (ötödik mérföldkő)

> Jegy: `mezo-r36n9.415` · ág: `spike/boop-atlas-ma` (nincs beolvasztva) · 2026-12-12
> **Jóváhagyva 2026-12-12.** A tulajdonos szavaival: „Jóváhagyom a végleges Ma képernyő vizuális és kompozíciós rendszerét. A Living Atlas és az
> öt kompozíciós primitív legyen az alkalmazás további redesignjának hivatalos alapja.” A Ma képernyő arculata lezárva. Kiadás előtti
> követelmény marad (jegy: `mezo-r36n9.418`): teljesítményteszt valódi készüléken, VoiceOver-ellenőrzés, a fennmaradó állapotok tesztje (lásd 6. pont).
> Megbízás: a tulajdonos döntése a három elrendezés-kísérlet után (szó szerint a jegy megjegyzésében, „OWNER BRIEF —
> ROUND 5”). Előzmény: [13. elrendezés-kísérlet](13-living-atlas-elrendezes.md).
> Ez a Living Atlas vizuális és kompozíciós alapjának lezárása: nem új ötletelés, hanem a kiválasztott elemek egy
> rendszerbe rendezése, ellenőrizve.

## 1. A döntésed, és ami belőle a képernyőn lett

A **C · Hibrid** az alap, néhány célzott módosítással. A Ma képernyő fentről lefelé:

| Blokk | A döntésed | Ami most a képernyőn van | Melyik primitív |
|---|---|---|---|
| Felső körmérők | a korábbi szimmetrikus, egy vonalban álló három műszer, külső feliratokkal | három egyforma műszer egy sorban, a név és a magyarázó sor a műszer alatt, doboz nélkül a lapon | 1 · Floating Instruments |
| Boop napi üzenete | B változat, a belső kártya helyett elegáns elválasztóvonallal | a mély petrol felületen a „Boop a tegnapodról” sort egy hajszálvékony, két végén elhalványuló vonal választja el; nincs doboz a dobozban | 2 · Narrative Surfaces |
| Heti tanulás | C | világos, rajzos felület a nagy számmal, a hét pöttyeivel és a két gombbal | 2 · Narrative Surfaces |
| Heti összegzés (hétfőn „A heted”) | C | ugyanaz a felület a 0/9 mérővel és a „Kezdjük” gombbal | 2 · Narrative Surfaces |
| A mai napod | a meglévő illusztrált lapozó | változatlan: három lapozható, rajzos kártya, alatta a pöttyök | 3 · Illustrated Interactive Cards |
| Szokások | C aszimmetrikus bento | a soron lévő lánc széles csempét kap, a másik keskenyet; a csempék egymás felé hajolnak | 4 · Organic Bento |
| Rutin | C, háttérbe integrált adatvizualizációval és grafittextúrával | keret nélkül a lapon: a hetek sora, a súly és a cél, a görbe; alatta szürke grafit domborzat mint háttér | 5 · Fluid Canvas |
| Szakértők | C | mély kék felület az idézettel, a szakértők ikonjaival és a „Válaszolok” gombbal | 2 · Narrative Surfaces |
| Idővonal | C, önálló kártyák nélkül | egyetlen folytonos vonal állomásokkal, a sorok a lapon állnak | 5 · Fluid Canvas |

A sorrend, a tartalom, az adatok, a gombok és az úticélok ugyanazok, mint eddig. Az alsó sáv és a „Kérdezd Boopot”
mező nem változott. A többi képernyőhöz nem nyúltam.

## 2. Az öt kompozíciós primitív — mikor melyiket használjuk

A Living Atlas nem csupa kártya. Öt építőelemből áll; mindegyiknek megvan, hogy milyen **feladatra** való és
**hogyan néz ki**. Új képernyő tervezésekor először azt döntjük el, a tartalom melyik feladatot látja el, és abból
következik a forma.

### 1 · Floating Instruments — önálló mérőműszerek

- **Mire való:** az a két-három állapotszám, amit egy másodperc alatt le kell olvasni a képernyő tetején („hogy
  állok most?”). Mindegyik koppintható, és a saját részleteihez visz.
- **Hogyan néz ki:** nincs doboza, a lapon lebeg a saját mélységével (árnyék, perem). Egy sorban, egyforma méretben
  állnak; a név és a magyarázó sor a műszer **alatt** van, nem benne. Legfeljebb három egy sorban.
- **Mikor ne:** felsorolásra, hosszabb szövegre, gombnak. Kártyába soha nem kerül, és nem keveredik más elemmel
  egy sorban.
- **A Ma képernyőn:** Terhelés, Regeneráció, Alvás.
- **Később máshol:** például az Edzés vagy a Test képernyő fejlécében az ottani két-három fő szám.

### 2 · Narrative Surfaces — karakteres, illusztrált kiemelt felületek

- **Mire való:** amikor az alkalmazás **mond valamit**: Boop üzenete, a heti tanulság, egy szakértő véleménye. Egy
  fő állítás, legfeljebb két gomb.
- **Hogyan néz ki:** színes, nagy lekerekítésű felület (mély petrol, mély kék vagy világos, rajzos), a rajz a
  felület része, a szöveg a rajztól távolabbi oldalon áll. Ha a felületen belül két rész van, **vonal** választja el,
  nem még egy doboz. Egy képernyőnyi nézetben egyszerre legfeljebb egy mély felület látszik, hogy megmaradjon a súlya.
- **Olvashatóság mély felületen:** az apró betű krétafehér, a címkék sötétített alapot kapnak, és a rajz megvilágított
  sarka alá finom árnyék kerül, hogy a felirat ott se vesszen el.
- **Mikor ne:** adatsorokra, listára, egymás utáni több állításra; ha minden ilyen felület lenne, semmi nem lenne
  kiemelt.
- **A Ma képernyőn:** Boop üzenete, Heti tanulás, A heted, Szakértők.
- **Később máshol:** például egy edzés utáni összegzés vagy a Napló heti gondolata.

### 3 · Illustrated Interactive Cards — interaktív funkcionális kártyák és lapozók

- **Mire való:** egy **dolog, amivel csinálsz valamit**: megnyitod, elindítod, rögzíted, lapozod. Ahol több
  egyforma súlyú dolog közül választasz, ott lapozósor.
- **Hogyan néz ki:** kártya saját rajzzal (jobb fent), címkével (bal fent), alul a fő számmal és a gombbal. A
  lapozósor soha nincs másik kártyában; alatta pöttyök mutatják, hány lap van.
- **Mikor ne:** puszta tájékoztatásra, amihez nem tartozik teendő — az lebegő műszer, felület vagy vászon.
- **A Ma képernyőn:** A mai napod három kártyája (Kaja, Sport, Egészség).
- **Később máshol:** receptek, edzésnapok, szokásláncok választója.

### 4 · Organic Bento — összetartozó adatok aszimmetrikus csoportja

- **Mire való:** ugyanannak a témának **több kisebb adata, amelyek együtt értelmesek, de nem egyforma fontosak**.
  A fontosabb (ami most soron van) kapja a nagyobb csempét.
- **Hogyan néz ki:** egy közös cím alatt két-három csempe, közös külső keret nélkül. A csempék egymás felé
  „hajolnak”: kívül nagy, a szomszéd felé kicsi a lekerekítés, ettől látszik, hogy összetartoznak. Nagy betűméretnél
  egymás alá kerülnek.
- **Mikor ne:** egyetlen adatra, vagy egymástól független dolgok egymás mellé tételére.
- **A Ma képernyőn:** Szokások (reggeli és esti lánc).
- **Később máshol:** például a Kaja makrói vagy a Test mérései.

### 5 · Fluid Canvas — térképszerű, a lapba simuló grafikonok, idővonalak és folyamatok

- **Mire való:** ami **időben folytonos**: görbe, heti út, a nap idővonala, egy folyamat lépései. A szemnek
  végig kell tudnia követni, ezért nem daraboljuk kártyákra.
- **Hogyan néz ki:** nincs kerete, közvetlenül a lapon áll; fölötte egysoros cím. Mögötte lehet halk háttérrajz
  (lásd a következő szakasz szabályát).
- **Mikor ne:** ha a tartalomhoz saját gomb vagy kiemelt üzenet tartozik — az kártya vagy felület.
- **A Ma képernyőn:** Rutin (a hetek sora, a súlygörbe, a három szám), Idővonal.
- **Később máshol:** a Test trendjei, az Edzés heti terhelése, a Napló időrendje.

## 3. Közös szabályok

| Szabály | Mit jelent |
|---|---|
| Doboz a dobozban soha | Ha egy felületen belül két rész van, vonal választja el. |
| A háttérrajz nem adat | A háttér mindig szürke grafit (sötétben krétaszín), soha nem az adat színe; nincs körvonala, tengelye, pontja vagy felirata; a széleinél elhalványul; az erőssége felülről korlátos; a számok és a görbe alatt fut, nem rajtuk. A tényleges adat mindig éles vonal, jelölt pontokkal és felirattal. A felolvasó a háttérrajzot nem olvassa fel. |
| Érintési felület | Minden koppintható elem legalább 44 pont magas területen fogad érintést, akkor is, ha maga a felirat kisebb. |
| Legnagyobb betűméret | Semmi nem vágódik le: a szövegek tördelődnek, a címkék egymás alá kerülnek, a csempék egymás alá rendeződnek, a műszerek sora megmarad. |
| Kontraszt | Apró betű legalább 4,5 : 1, nagy szám és cím legalább 3 : 1 a saját hátterén, világosban és sötétben is. |
| Mozgás | A díszítő mozgás (hullámzó vonalak, Boop „lélegző” jele) megáll, amíg az oldal görög, és ugrás nélkül folytatja. Csökkentett mozgásnál és alacsony töltöttségű módban egyáltalán nem mozog. |
| Két színmód | Mind az öt elem világosban és sötétben is ugyanazt a szerepet tölti be; a mély felületek sötétben is elválnak a laptól. |

## 4. Funkcionális ellenőrzés — a végleges oldalon végigkattintva

A szimulátorban, próbaadatokkal, a végleges elrendezésben minden sort **megkoppintottam**, és megnéztem, hová visz.

| Blokk | Amit megkoppintottam | Eredmény |
|---|---|---|
| Fejléc | naptár; egy múltbeli nap; „Vissza a mai napra”; fiók | ✔ megnyílt a naptár; a dec. 9-i nap betöltött; a gomb visszahozta a mai napot; megnyílt a fiók lap |
| Három körmérő | Regeneráció; a Terhelés **neve** a műszer alatt | ✔ mindkettő a saját részletoldalára vitt (a név is a műszer része) |
| Boop üzenete | „Beszéljük meg”; „Boop a tegnapodról” | ✔ megnyílt a beszélgetés; megnyílt a tegnapi összegző lap |
| Heti tanulás | „Megnézem”; „Rendben” | ✔ megnyílt a Heti tanulás oldal; a „Rendben” után a csempe eltűnt |
| A heted | „Kezdjük” | ✔ megnyílt A heted |
| A mai napod | a Kaja kártya; lapozás; a Sport kártyán „Indítás” | ✔ megnyílt a Kaja; a lapozó a Sport kártyára váltott; az „Indítás” az Edzés mai edzéséhez vitt (ott indítható, mint eddig) |
| Szokások | a cím; a „Reggeli lánc” csempe; „Megvan” | ✔ a cím és a csempe a Szokások szobába vitt; a „Megvan” elérte a műveletet (a próbakörnyezet nem ment, ezért ugyanazt a „Most nincs kapcsolat” sort adja, mint az összes korábbi változatban) |
| Rutin | a blokk | ✔ megnyílt a Rutin oldal |
| Szakértők | a címkesor; az idézet; „Válaszolok” | ✔ a címkesor a szakértők oldalára vitt; az idézet és a gomb a válaszlapot nyitotta |
| Idővonal | — (nincs koppintható sora, ahogy eddig sem) | ✔ minden sor megvan: idő, ikon, cím, részlet, az alvás gyűrűje |
| Állapotok | betöltés; „Nem frissült — nincs net”; „Nem frissült”; üres nap; múltbeli nap | ✔ mind az öt megjelenik a végleges elrendezésben |
| Váltó | a jobb szélen lévő fül | ✔ öt sor: Végleges, és a négy korábbi változat összehasonlításhoz |
| Alsó sáv és „Kérdezd Boopot” | — | ✔ változatlan |

**Eredmény: egyetlen funkció, adat, gomb vagy úticél sem veszett el.** A szélesített érintési területeket külön
próbáltam: a „Vissza a mai napra”, a Szokások címe, a „Megvan” és a Szakértők címkesora a felirat **mellé**
koppintva is működött.

Amit a próbaadatokkal nem lehet elérni, ezért csak a kódból tudom, hogy megvan: a Szokások „Befejezem” gombja
(kész láncnál), a Szakértők „+N további ma” sora (több vélemény esetén), az esti Boop-rajz.

## 5. A kért öt ellenőrzés

### Vizuális hierarchia

A szem útja fentről lefelé: három műszer (állapot) → Boop mély felülete (a nap üzenete, a legnagyobb súly) → heti
felület (világos, halkabb) → a mai nap lapozója (teendők) → Szokások csempéi → Rutin a lapon (adat) → Szakértők
mély felülete (a második kiemelés) → Idővonal. Egy képernyőnyi nézetben egyszerre csak egy mély felület látszik. A
keret nélküli részek (Rutin, Idővonal) és a kártyák váltakoznak, így a görgetés ritmust kap, és nem egyforma dobozok
sora.

### Érintési felületek

Minden koppintható elemet végignéztem. Hat volt 44 pont alatt, ezeket megnöveltem (a kinézetük nem változott):
a Szokások címe, a „Megvan”, a „Befejezem”, a „Vissza a mai napra”, a Szakértők címkesora, a „+N további ma”.
A többi eleve megfelelt (naptár és fiók 44, műszerek, Boop gombjai 46–52, a kártyák gombjai 44–50).

### Legnagyobb betűméret

A legnagyobb akadálymentes méreten négyféle hibát találtam és javítottam: Boop üzenete öt sor után levágódott; a
Szakértők címkéi rövidültek és a mondat nem nőtt; a Rutin, a Heti tanulás és a Szokások nagy száma kisebb maradt,
mint a mellette álló mértékegység; A heted és a Heti tanulás dátumcímkéje rövidült. Most minden szöveg teljes, a
címkék egymás alá kerülnek, és a szám mindenhol nagyobb, mint a mértékegysége. A három műszer szándékosan egy sorban
marad (a műszer mérete korlátos, a felirata nő).

### Kontraszt

A kész képernyőképeken mértem, 16 szövegmintán, világosban és sötétben (mind a 32 mérés megfelel). A mérés előtt három
szöveg volt a küszöb alatt a mély felületeken (Boop feladó-sora, a Szakértők „szerint” sora és címkéje); ezeket
javítottam.

| Szöveg | Kell | Világos (jellemző / legrosszabb) | Sötét (jellemző / legrosszabb) |
|---|---|---|---|
| Műszer neve (Terhelés) | 4,5 | 12,7 / 11,8 | 12,4 / 11,1 |
| Műszer alsó sora (Mai cél 20–40 %) | 4,5 | 6,5 / 6,3 | 8,2 / 7,7 |
| Boop: feladó és idő | 4,5 | 5,3 / 4,9 | 5,3 / 4,9 |
| Boop: az üzenet szövege | 4,5 | 6,5 / 4,9 | 6,5 / 4,9 |
| Boop: a tegnapodról sor | 4,5 | 9,6 / 8,1 | 9,6 / 8,1 |
| A heted: apró sor | 4,5 | 6,6 / 5,2 | 7,6 / 6,1 |
| Kaja kártya: / 2 400 kcal | 3,0 | 7,1 / 6,9 | 8,1 / 7,8 |
| Szokások: Most jön | 4,5 | 8,0 / 7,4 | 8,3 / 8,0 |
| Szokások: nap | 4,5 | 7,9 / 7,7 | 8,5 / 8,1 |
| Rutin: 7. hét / 12 | 4,5 | 6,3 / 5,9 | 8,0 / 7,4 |
| Rutin: cél 82,0 kg | 4,5 | 5,0 / 4,6 | 7,5 / 6,3 |
| Rutin: kcal edzésnapon | 4,5 | 6,9 / 6,4 | 9,0 / 8,0 |
| Szakértők: A Táplálkozód szerint | 4,5 | 6,8 / 6,5 | 6,8 / 6,5 |
| Szakértők: Táplálkozó címke | 4,5 | 9,5 / 8,8 | 9,5 / 8,8 |
| Idővonal: időpont | 4,5 | 6,4 / 6,2 | 8,1 / 7,8 |
| Idővonal: Még hátravan | 4,5 | 6,6 / 6,2 | 8,5 / 7,1 |

A „legrosszabb” a szöveg alatti háttér legkedvezőtlenebb tizedéhez mért arány (a rajzos felületeken a háttér nem
egyenletes). A leggyengébb érték 4,6 : 1, tehát minden minta a küszöb fölött van.

### Görgetés

A szimulátorban mértem, valódi ujjmozdulatokkal, hogy görgetés közben mennyi idő telik el két képkocka között
(a cél 16,7 ezredmásodperc).

| Mit mértem | Mozgó képkocka | Átlag | Lassú képkocka (25 ms fölött) |
|---|---|---|---|
| Eredeti kinézet (viszonyítás) | 113 | 16,8 ms | 1 |
| Végleges, a javítás előtt | 61 | 37,8 ms | 27 |
| Végleges, a javítás után | 106 | 18,1 ms | 5 |

A lassulást a két folyton mozgó díszítés okozta az oldal tetején (a hullámzó vonalak Boop felületén és Boop
„lélegző” jele): görgetés közben újra és újra kirajzolódtak. **Javítás:** amíg az oldal mozog, ezek megállnak, és
ugrás nélkül folytatják. Ugyanezzel a méréssel a végleges oldal könnyebb, mint a korábban jóváhagyott kártyás
változat (gépi görgetéssel: másodpercenként kb. 70, illetve 110 ezredmásodpercnyi akadás a javítás előtt).

**Amit ez nem bizonyít:** a szimulátor nem telefon. A végső szót egy valódi telefonos próba mondja ki; ezt most
nem végeztem el, mert az a te alkalmazásodat írná felül egy kísérleti változattal.

## 6. Amit nem ellenőriztem

- **Valódi telefon:** sem a görgetés, sem az érintés nem volt kézben.
- **Felolvasó (VoiceOver) füllel:** a feliratok a kódban megvannak és változatlanok, a háttérrajzok rejtve vannak
  előle, de nem hallgattam végig.
- **Teljesítménymérő műszerrel** (az Apple fejlesztői eszközével) nem mértem; a fenti saját mérés csak
  összehasonlításra jó.
- A 4. szakasz végén felsorolt három állapot (kész lánc, több szakértői vélemény, esti rajz).

## 7. Saját döntéseim a megbízáson belül

1. **A végleges elrendezés ötödik sorként került a váltóba**, és ez az alapértelmezett; a négy korábbi változat
   („Korábbi · …”) érintetlenül megmaradt összehasonlításhoz.
2. **A Rutin háttere a korábbi kékeszöld gerinc helyett szürke grafit**, és lejjebb, alacsonyabban fut, hogy ne
   érjen a három szám ikonjaihoz, és ne lehessen adatnak nézni.
3. **A kontraszt- és nagybetűs javítások csak a végleges elrendezésben élnek**, a korábbi változatok úgy maradtak,
   ahogy jóváhagytad őket.
4. **Két régi gomb érintési területe minden kinézetben nőtt** („Vissza a mai napra”, „Befejezem”): eddig csak a
   felirat fogadta az érintést. A kinézetük nem változott.
5. **A címkék a második akadálymentes betűméretnél nem nőnek tovább**, hogy a legnagyobb méreten is kiférjenek;
   a mellettük lévő szöveg tovább nő.
6. **A díszítő mozgás görgetés közben megáll** (lásd Görgetés). Ez látható változás: görgetés közben a vonalak és
   Boop jele nem mozognak.
7. **Nem készült új kép**, nem volt fal.ai-költés, nincs új AI-funkció, nincs szerveroldali változás, semmi nincs
   beolvasztva vagy kiadva.

## 8. Képek

| Kép | Mit mutat |
|---|---|
| [vegleges-vilagos.jpg](kepek-atlas-ma/vegleges-vilagos.jpg) | a teljes végleges Ma képernyő világosban, fentről lefelé (az utolsó kockán a Heti tanulás, amikor nincs heti összegzés) |
| [vegleges-sotet.jpg](kepek-atlas-ma/vegleges-sotet.jpg) | ugyanez sötétben |
| [vegleges-komponensrendszer.jpg](kepek-atlas-ma/vegleges-komponensrendszer.jpg) | az öt primitív a Ma képernyő valódi elemeivel, világosban és sötétben |
| [vegleges-mukodes.jpg](kepek-atlas-ma/vegleges-mukodes.jpg) | a végigkattintás: hová visz egy-egy koppintás |
| [vegleges-allapotok.jpg](kepek-atlas-ma/vegleges-allapotok.jpg) | betöltés, nincs net, hiba, üres nap, múltbeli nap, a váltó |
| [vegleges-nagy-betu.jpg](kepek-atlas-ma/vegleges-nagy-betu.jpg) | a legnagyobb betűméret |
| [vegleges-kis-telefon.jpg](kepek-atlas-ma/vegleges-kis-telefon.jpg) | a legkeskenyebb mai iPhone |

## 9. Így nézd meg

A szimulátorban a jobb szélen lévő kis fülre koppintva a menü közepén öt sor van: **Végleges** (ez él), alatta a
négy korábbi: *Korábbi · Kártyák*, *Korábbi · A Fluid*, *Korábbi · B Organikus bento*, *Korábbi · C Hibrid*.
Ugyanitt válthatsz világos és sötét, illetve az eredeti és a két Living Atlas kinézet között.

## 10. Kapuk — mit futtattam le a végleges kódon

| Ellenőrzés | Eredmény |
|---|---|
| Az alkalmazás teljes tesztköre | **1102 teszt, 136 csoport, mind átment** (benne az elrendezés-tábla három új tesztje: a végleges kompozíció a te választásod, ez az alapértelmezett és a korábbiak megmaradnak, és mind az öt primitívet használja). Kétszer futott le, másodszor az utolsó javítás után. |
| A közös csomag teljes tesztköre | 2083 teszt. A megjelenés-készlet **127 tesztje mind átment** (benne a hét új: az öt primitív és a nevük, melyik hoz felületet, a csempék dőlése, a kiemelt felület lekerekítése, a háttérrajz erősségének korlátja, és a díszítő mozgás órája, amely szünet után ugrás nélkül folytat). A teljes körben ugyanaz a három időzítés-érzékeny teszt bukik el, mint az előző mérföldkőnél (sport heti gyorstár, reggeli betöltés sorrendje, tanulási szünet lejárta), ha minden egyszerre fut; külön futtatva mindhárom átmegy (31 teszt, 3 csoport). Ezekhez a részekhez ez a kör nem nyúlt; külön jegyen vannak (`mezo-izh93`, `mezo-r36n9.217`). |
| Kódtérkép | `node scripts/gen-codemap.mjs` — naprakész, nem kellett módosítani |
| Dokumentum-ellenőrzés | `node scripts/lint-docs.mjs` — 0 hiba; 1 „elavult” jelzés szándékos (a fő funkcióleírás a `main` ágat írja le, ez a kísérlet nincs beolvasztva) |

## Technikai melléklet (angolul)

### The kit — `ios/BoopKit/Sources/BoopDesign/Atlasz/ATComposition.swift`

| Primitive (`ATPrimitive`) | Pieces | Rules carried in code |
|---|---|---|
| `.instrument` Floating Instruments | `ATInstrumentRow { … }`, `ATInstrument(name) { dial } note: { … }`, `ATInstrumentNote` | no surface; equal columns, top-aligned; name and note outside the dial |
| `.narrative` Narrative Surfaces | `.atNarrative(kind, lean:, art:)`, `ATRule(onDeep:)`, `ATVeil(corner, strength:, radius:)`, `ATChipRow { … }`, `ATChip(_, deep:)` | uniform radius `ATLean.narrative` (26); a hairline rule instead of an inner box; shaded chips and a veil for small type on a deep surface; chip rows stack when they do not fit and stop growing at `accessibility2` |
| `.card` Illustrated Interactive Cards | `.atCard(kind, art:)` (`ATSurface.swift`), `MaNapCarousel` | unchanged from the approved illustrated look |
| `.bento` Organic Bento | `ATBento { row in … }`, `.atTile(kind, lean:, padding:, art:)`, `ATLean` | tiles of one height in a row, stacked when the row does not fit; corners lean toward the neighbour (30 outside, 12 between) |
| `.canvas` Fluid Canvas | `ATCanvasHead(title:detail:chevron:)`, `ATCanvasTexture(plate:pigment:tone:strength:)`, `ATThread`, `.atSettle(_)` | no surface; texture is graphite or chalk only, no outline, masked at its edges, strength capped at `ATCanvasTexture.ceiling` (0.6), hidden from VoiceOver |
| all | `.atTouch(vertical:horizontal:)` | widens a control's touch area without moving it |

`ATPrimitive.hasSurface` is true for narrative, card and bento. Motion: `.atCalmWhileScrolling()` on a page's scroll
view sets `EnvironmentValues.atPageMoving`; `ATLively` (`.atLivelyMotion`) reports false while it is set;
`ATMotionClock` keeps a decoration's own time so a pause never shows as a jump (`ATFlowLines`, `ATBoopMark`).

### The Ma page

`MaLayout.vegleges` (`ios/Boop/Ma/MaLayout.swift`) is `MaLayout.standard`; `MaLayout.isFinal` gates every
final-only refinement, so `kartyak`, `fluid`, `bento`, `hibrid` render as approved in round 4.
Forms: dials `.card` (the symmetric row), boop `.module` (with `ATRule`), tanulas `.module`, napCarousel `.card`,
szokasok `.module`, rutin `.open`, szakertok `.card`, timeline `.open`. `MaBlock.primitive` maps each block to its
primitive (tested: the final composition uses all five).

Launch arguments: `-maLayout final|cards|fluid|bento|hybrid`; DEBUG `-maScrollProbe YES` (drives the page) or
`passive` (listens for 45 s while real swipes move it), result in the app's `Documents/scroll-probe.json`
(`ios/Boop/Ma/MaScrollProbe.swift`).

### Tests

`ATCompositionTests` (five primitives and their names, which bring a surface, tile lean, narrative radius, the texture
cap), `ATMotionClockTests` (stands still while paused, carries on from the same moment), `MaLayoutTests` (the final
composition is the owner's choice, it is the standard and the earlier ones stay, it uses all five primitives).

### Measurements

Contrast: Otsu split of text and ground in named crops of full-resolution screenshots, WCAG ratio against the typical
ground and against the least favourable tenth of it. Scroll: `CADisplayLink` frame intervals on the main thread, only
frames in which the page moved; a frame counts as slow from 25 ms. Both are comparisons on one machine, not device
numbers.
