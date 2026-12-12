# 7. Design Lab — öt irány a telefon-szimulátorban

> 2026-12-12 · jegy: `mezo-r36n9.413` · az éles alkalmazás nem változott · a munka külön ágon van, nincs beolvasztva.
> A képeken látható számok és mondatok kitalált minták („például”), nem a te adataid.
> **Irányt nem választottam helyetted.** A végén ajánlok, a döntés a tiéd.

## A lényeg fél percben

- Elkészült egy külön próbaalkalmazás, a **Design Lab**: benne az öt irány, mindegyikben a négy fő képernyő
  (Ma, Napló, Edzés, Test) — összesen **húsz kipróbálható képernyő**, világos és sötét változatban.
- Mindegyik a **mostani alkalmazás teljes tartalmát** hordozza, ugyanazokkal a gombokkal. Semmi nem lett
  kihagyva, és nem került bele kitalált egészségmutató.
- A legtöbb pontot a **Grafitműhely (7,75)** és az **Élő térkép (7,65)** kapta; a különbség köztük a hibahatáron
  belül van. A Napi lenyomat 7,2, a Szén-főkönyv 7,0, a Mozgásvonal 6,85.
- **Mind a négy képernyőn más irány a legjobb:** Ma → Grafitműhely, Napló → Szén-főkönyv, Edzés → Mozgásvonal,
  Test → Élő térkép. Ezért nem egy tiszta irányt, hanem egy **keveréket ajánlok**, a Grafitműhely alapjára.
- Fizetős generálás ebben a szakaszban nem történt. A 9 dolláros keretből 1,65 $ fogyott el összesen.

## Hogyan próbálhatod ki

A Lab a telefon-szimulátorban fut ezen a gépen, **„Boop · Arculat Lab”** néven, és nyitva hagytam neked: a Claude
alkalmazásban, ennek a beszélgetésnek az iPhone-szimulátor paneljén látod (ezen a gépen nincs külön szimulátor-ablak).

1. A nyitóoldal a **galéria**: öt sor, soronként egy irány. A sor négy gombja a négy képernyőt nyitja.
2. Bármelyik képernyő tetején van egy kis **„X · Lab” fül**. Ezzel váltasz irányt, világos/sötét módot és
   állapotot (rendes nap, betöltés, üres nap, nincs hálózat, hiba), vagy mész vissza a galériába.
3. A galéria alján a **„Két irány egymás mellett”** két élő képernyőt tesz egymás mellé.
4. Ugyanott megnézheted **Boop jelét mind a hét állapotában**, a három mozgást és a kódból rajzolt grafikákat.

Ha a szimulátor közben bezárult, szólj, és újra megnyitom. (A műszaki leírás: `design-lab/README.md`.)

## Mit tud mind az öt változat

Ezek mindenhol működnek, nem csak képek:

| Mit próbálhatsz ki | Hol |
|---|---|
| Lapozás a négy fül között, a „+” gomb és a „Kérdezd Boopot” sáv | minden képernyő alján |
| Beszélgetés Booppal: a jel figyel, gondolkodik, válaszol (minta-válaszokkal) | „Kérdezd Boopot” |
| Napi bejelentkezés kitöltése, pótlása, a nap átlaga frissül | Napló |
| Víz, koffein, alkohol léptetése; naplóbejegyzés mentése | Napló |
| Szokások kipipálása, „Most jön” lépés | Ma |
| Másik nap kiválasztása a heti sávon, naptár megnyitása | Napló, Edzés, Test |
| Edzés indítása: eligazítás → indító mozgás → sorozatok pipálása → záró mozgás | Ma és Edzés |
| A három pontszám magyarázata, a tegnapi nap, a szakértők kérdései | Ma |

Ami az alkalmazásban másik oldalra visz (például a súly részletei), az a Labban egy rövid lapot nyit, ami megmondja,
hová vezetne. Új funkciót egyik irány sem kapott.

## Az öt irány egymás mellett

Felső sor: világos, alsó sor: sötét változat. Balról jobbra: Szén-főkönyv, Grafitműhely, Mozgásvonal, Élő térkép,
Napi lenyomat.

### Ma

![Ma — az öt irány első képernyője](kepek-lab/lab-ma-teteje.jpg)

Lefelé görgetve (ugyanaz a három pont mindegyik irányban):

![Ma — görgetve](kepek-lab/lab-ma.jpg)

### Napló

![Napló — az öt irány első képernyője](kepek-lab/lab-naplo-teteje.jpg)

![Napló — görgetve](kepek-lab/lab-naplo.jpg)

### Edzés

![Edzés — az öt irány első képernyője](kepek-lab/lab-edzes-teteje.jpg)

![Edzés — görgetve](kepek-lab/lab-edzes.jpg)

### Test

![Test — az öt irány első képernyője](kepek-lab/lab-test-teteje.jpg)

![Test — görgetve](kepek-lab/lab-test.jpg)

## Irányonként: mi az erőssége, mi a gyengéje

### A · Szén-főkönyv (Carbon Ledger) — „mérőlap”

![Szén-főkönyv — négy képernyő](kepek-lab/lab-a-negy-kepernyo.jpg)

- **Erős:** a legtöbb adat fér egy képernyőre, és a leggyorsabb kitölteni. A Ma első képernyőjén már látod a nap
  vonalzóját, a három értéket a célsávval, Boop teljes üzenetét és a heti tanulás elejét. Nagy betűméretnél is
  ez bírja a legjobban.
- **Gyenge:** bármelyik komoly mérőalkalmazás kinézhetne így. Boopnak alig van benne jelenléte, a grafitvilágból
  szinte semmi nem látszik. Megbízható, de nem emlékezetes.

### B · Grafitműhely (Graphite Atelier) — „galéria”

![Grafitműhely — négy képernyő](kepek-lab/lab-b-negy-kepernyo.jpg)

- **Erős:** a legkifinomultabb. A grafittábla, a vékony nagy számok és Boop dőlt betűs hangja együtt azonnal
  felismerhető, és sötétben (krétaként) ugyanolyan jó. A nyitott gyűrű és a pont itt van leginkább otthon.
- **Gyenge:** a tábla a Ma első képernyőjének közel felét elviszi, és csak lazán kötődik az adatokhoz. A nagyon
  vékony számok távolról és gyenge látással nehezebben olvashatók. A Test három lapozható táblája közül kettő
  félig üres.

### C · Mozgásvonal (Kinetic Line) — „plakát”

![Mozgásvonal — négy képernyő](kepek-lab/lab-c-negy-kepernyo.jpg)

- **Erős:** a legnagyobb erejű. A hatalmas számok egy pillantásra olvashatók, az edzés indítása plakát és egy
  teljes szélességű gomb — ennél egyértelműbb felhívás nincs az öt között.
- **Gyenge:** az oldalak a leghosszabbak: ahol a többi irány már az idővonalnál jár, ez még a nap közepén tart.
  A Naplón és a Testen hangos. És a legfontosabb: a kék–fekete, vastag nagybetűs világ **sportmárkának hat**,
  pontosan az, amitől óvtál. Egy napba egy ilyen hangos pillanat fér, nem négy képernyőnyi.

### D · Élő térkép (Bioform Atlas) — „atlasz”

![Élő térkép — négy képernyő](kepek-lab/lab-d-negy-kepernyo.jpg)

- **Erős:** itt lesz az adatból kép. A Testen egyetlen alakon, mutatóvonalakkal látod mind a nyolc mért értéket;
  az Edzésen az izmok terhelése domborzati térkép; a Mán a három érték három pálya. Ez a legeredetibb, és ez
  felel a legjobban arra a kritikára, hogy a művészet csak dísz volna.
- **Gyenge:** a mutatóvonalas ábra a legkényesebb. Nagy betűméretnél át kell rendeződnie, az apró gépírásos
  feliratok az olvashatóság határán vannak. Az ábrák alatti kártyák hétköznapibbak, mint maga az ábra.

### E · Napi lenyomat (Daily Print) — „újság”

![Napi lenyomat — négy képernyő](kepek-lab/lab-e-negy-kepernyo.jpg)

- **Erős:** a legjobb szövegrend. Fejléc, rovatcím, főcím, kéthasábos táblázat: mindig tudod, hol jársz, és sok
  minden elfér egy képernyőn. Boop itt rovatvezető, ami jól áll neki.
- **Gyenge:** az újság a főszereplő, nem Boop. A raszteres „fotók” díszek, nem adatok. Sötétben fordított
  újságpapírnak hat. Fél év után könnyen jelmeznek érződik.

## Állapotok, közös lapok, edzésfolyamat

Üres nap, betöltés, hálózat nélkül — mind az öt irányban megvan, a saját hangján:

![Állapotok](kepek-lab/lab-allapotok.jpg)

Rögzítés, beszélgetés Booppal, napi bejelentkezés. Ezek közös lapok; az irány betűje és színe öltözteti fel őket:

![Közös lapok](kepek-lab/lab-mukodes.jpg)

Edzés előtti eligazítás, a záró mozgás, és egy korábbi nap a Naplóban:

![Edzésfolyamat](kepek-lab/lab-edzes-folyamat.jpg)

## Kis telefon és legnagyobb betűméret

A legkisebb iPhone-on mind a húsz képernyő megáll, szöveg nem lóg ki:

![A legkisebb iPhone-on](kepek-lab/lab-kis-telefon.jpg)

A legnehezebb eset a legnagyobb betűméret a legkisebb telefonon. Az első körben itt több irány elbukott: a
fejléc szó közben tört el, az alsó sáv feliratai összeértek. A felső sor a javítás előtti, az alsó kettő a
javítás utáni állapot:

![Legnagyobb betűméret](kepek-lab/lab-legnagyobb-betu.jpg)

## Két kritikai kör: mit találtam, mit javítottam

**Első kör** — az első teljes fényképsorozat (130 kép) és a kis telefonos sorozat alapján:

| Mit láttam | Hol | Mi lett vele |
|---|---|---|
| Az edzés a Mán „4 gyakorlat, 60 perc”, az Edzésen „5 gyakorlat, 68 perc” volt | mind az öt | a mintaadat egységes lett |
| Az „Indítás” gomb a plakát alá szorult, görgetni kellett érte | Mozgásvonal, Edzés | kisebb plakátcím, a gomb felkerült az első képernyőre |
| Az izomtérkép megelőzte a napi edzést, a gomb lecsúszott | Élő térkép, Edzés | a napi edzés került előre, a térkép utána jön |
| Négy nagy, szinte üres kártya a nap átlagainál | Élő térkép, Napló | egy kártya, négy sorral |
| A grafika a kis betűs szöveg mögé futott | Mozgásvonal, Ma | halványabb lett |
| A mikrofon jele rajzszögnek látszott | Mozgásvonal | újrarajzolva |
| Betöltéskor a cím és a mondat egy sorba folyt össze | Szén-főkönyv | külön sorba kerültek |
| Legnagyobb betűméretnél szó közben törő fejléc, összeérő alsó sáv, széteső heti sáv | négy irány | javítva (lásd a fenti képet) |

Előtte és utána a három legfontosabb javításról:

![Javítások előtte és utána](kepek-lab/lab-javitasok.jpg)

**Második kör** — a javítások után az egész sorozatot újra lefényképeztem (nagy telefon, kis telefon, legnagyobb
betűméret):

| Mit láttam | Hol | Mi lett vele |
|---|---|---|
| A kisebb plakátcím után a három edzésadat összeért a legkisebb telefonon („68 perc5”) | Mozgásvonal, Edzés | térköz került közéjük |
| A nagy betűs javítás mellékhatásaként a fejléc rendes betűméretnél is két sorba tört | Mozgásvonal, Ma | rendes méretnél újra egy sor, két sor csak nagy betűnél |
| A legnagyobb betűméretnél a fülnevek még összeértek | Mozgásvonal, alsó sáv | javítva |
| A heti sáv jelmagyarázata szó közben tört a legnagyobb betűméretnél | Napi lenyomat, Edzés | nagy betűnél egymás alá kerül |
| A szakaszcím szó közben tört a legnagyobb betűméretnél („BEJELENTKEZÉS-E”) | Grafitműhely, Mozgásvonal, Napi lenyomat — Napló | a cím ilyenkor annyit zsugorodik, hogy a szó egyben maradjon |
| Betöltéskor kétszer állt egymás alatt a „Betöltöm” szó | mind az öt, Edzés | a második mondat más lett |
| A kis „Lab” fül rálógott a képernyő címére | mind az öt | feljebb került, a cím fölé |

Amit a második körben rendben találtam: az „Indítás” gomb mind az öt irányban az első képernyőn van a nagy
telefonon; a legnagyobb betűméretnél a Ma, a Napló és az Edzés tetején már sehol nem törik szó közben a fejléc,
a szakaszcím, a heti sáv és az alsó sáv; a sötét változatok és a betöltés állapota rendben van.

Mit néztem meg a második körben és mit nem: a javítások által érintett képernyőket egyenként néztem újra, a
négy képernyő tetejét mind az öt irányban világosban és sötétben az összehasonlító táblákon. A lejjebb görgetett
részeket, a közös lapokat és az edzésfolyamatot az első körben néztem végig; ezeken a második körben csak a fenti
javítások változtattak. A legnagyobb betűméretet a Test képernyőn és a lejjebb görgetett részeken nem próbáltam.

Amit szándékosan nem javítottam, mert az irány jelleméhez tartozik, és az értékelésben számoltam vele: a
Mozgásvonal hangossága a Naplón és a Testen; a Grafitműhely nagyon vékony számai; az Élő térkép apró feliratai;
a Napi lenyomat díszítő képei.

## Súlyozott értékelés

A megbízásban megadott nyolc szempont és súly szerint, 1–10 pontig. A pontok az én ítéleteim a szimulátorban
látottak alapján, nem mérések.

| Szempont | Súly | A · Szén-főkönyv | B · Grafitműhely | C · Mozgásvonal | D · Élő térkép | E · Napi lenyomat |
|---|---|---|---|---|---|---|
| Eredetiség | 15 % | 4 | 8 | 8 | **9** | 7 |
| Vizuális kifinomultság | 15 % | 6 | **9** | 7 | 8 | 7 |
| Szakmai hitelesség | 10 % | **9** | 8 | 6 | 8 | 7 |
| Napi használhatóság, gyorsaság | 20 % | **9** | 7 | 6 | 7 | 8 |
| Saját arculat, felismerhetőség | 10 % | 4 | **9** | 7 | 8 | 6 |
| Betű és szövegrend | 10 % | 7 | 8 | 7 | 7 | **9** |
| Adatábrák | 10 % | 8 | 7 | 7 | **9** | 6 |
| Nagy betű, kis kijelző, akadálymentesség | 10 % | **9** | 6 | 7 | 5 | 7 |
| **Súlyozott összeg** | | **7,00** | **7,75** | **6,85** | **7,65** | **7,20** |

Hogyan olvasd:

- **A két első között nincs valódi különbség.** A Grafitműhely szebb és inkább „Boop”, az Élő térkép többet mond
  az adatokról. Tized pontokon nem érdemes dönteni.
- **A Szén-főkönyv a legjobb szerszám és a legkevésbé saját.** Ha csak a napi használat számítana, ez nyerne.
- **A Mozgásvonal az utolsó, de nem azért, mert gyenge**, hanem mert négy képernyőn át túl sok. Egyetlen
  pillanatra — az edzés indítására — ez a legjobb az öt közül.

## Melyik irány melyik képernyőn a legjobb

| Képernyő | A legjobb | Miért | Második |
|---|---|---|---|
| **Ma** | B · Grafitműhely | A reggeli olvasáshoz ez a legnyugodtabb, és itt szól Boop a legszebben | D · Élő térkép (a három érték egy ábrán) |
| **Napló** | A · Szén-főkönyv | Itt a gyorsaság számít: sorok, léptetők, semmi dísz | E · Napi lenyomat (négy bejelentkezés négy hasábban) |
| **Edzés** | C · Mozgásvonal | Az indítás pillanata plakát és egy nagy gomb | D · Élő térkép (az izomtérkép) |
| **Test** | D · Élő térkép | Nyolc mért érték egyetlen alakon, mutatóvonalakkal | B · Grafitműhely (a pályás tábla) |

Négy képernyő, négy különböző győztes. Ez azt jelenti, hogy egyik tiszta irány sem jó mindenre.

## Lehetséges keverék

**Grafitműhely alapon, három kölcsönvett elemmel:**

| Honnan | Mit veszünk át | Hová |
|---|---|---|
| **B · Grafitműhely** (alap) | a papír, a betűk, a grafittáblák, Boop gyűrűje és hangja, a sötét kréta változat | mindenhová |
| **D · Élő térkép** | az adatból rajzolt ábra mutatóvonalakkal | Test (az alak a nyolc értékkel), Edzés (izomtérkép), a Ma táblája (a három érték pályái a por helyett vagy fölött) |
| **A · Szén-főkönyv** | a sűrű sorok, a célsávos skálák, a nap vonalzója | Napló, minden részletlista |
| **C · Mozgásvonal** | a nagy, sűrített cím és a teljes szélességű kék gomb | csak az edzés indítása és lezárása: napi egy hangos pillanat |

Az E · Napi lenyomatból egy dolgot tartanék meg: a kéthasábos táblázatot a sok apró értékhez.

Ez a keverék nincs megépítve, ezért a pontszáma becslés: **nagyjából 8,3**. Ott javul, ahol a Grafitműhely
gyenge (használhatóság, adatábrák), és megtartja, amiben erős.

A betűkezelés így egységes marad, ahogy kérted: egy betűcsalád mindenhol, a sűrített vastag változat egyedül az
edzés pillanatában jelenik meg.

## Az ajánlásom

**A Grafitműhely-alapú keveréket vinném tovább** — mert ez az egyetlen, amelyik egyszerre felismerhetően Boop,
és nem kér áldozatot a napi használatban.

| Lehetőség | Amit csinálunk | Mi az ára |
|---|---|---|
| **Keverék Grafitműhely alapon** (ezt ajánlom) | A fenti táblázat szerint építünk egy végleges próbaváltozatot a négy képernyőre, azt hagyod jóvá | Még egy próbakör a szimulátorban, mielőtt az alkalmazáshoz nyúlunk |
| Tiszta Grafitműhely | A mostani B változatot csiszoljuk | Gyorsabb, de a Napló és a Test gyengébb marad, mint lehetne |
| Tiszta Élő térkép | A mostani D változatot csiszoljuk | A legeredetibb, de a legtöbb munka a nagy betűs és kis kijelzős esetekkel |

A Szén-főkönyvet és a Napi lenyomatot önálló irányként nem vinném tovább; összehasonlítási alapnak beváltak.

## Előzetes arculati rendszer az ajánlott irányhoz

Ez vázlat a döntéshez, nem végleges szabálykönyv.

**Szín**

| Szerep | Világos | Sötét (kréta) |
|---|---|---|
| Papír (háttér) | `#F2F0EA` | `#111210` |
| Tábla (grafikák alatt) | `#F8F7F3` | `#171816` |
| Tinta (szöveg, grafit) | `#1A1A18` | `#EBE8DF` |
| Grafit (másodlagos szöveg) | `#5A5B58` | `#A5A49D` |
| **Terhelés** — csak erre | `#2438B8` ultramarin | `#8E9BFF` |
| **Regeneráció** — csak erre | `#2F6B58` viridián | `#74BFA3` |

- A felület 97 %-a színtelen. A kék és a zöld vonalként, pontként és az edzés gombján jelenik meg.
- Az alvásnak és az ételnek nincs saját színe: tinta és mintázat (vonalkázás, pöttyözés) különbözteti meg őket.
- Szín egyedül soha nem hordoz jelentést: mindig van mellette szó, forma vagy mintázat.

**Betű**

| Mire | Betű | Megjegyzés |
|---|---|---|
| Nagy számok | Avenir Next, nagyon vékony | csak 40 pont fölött; kisebb méretben rendes vastagság |
| Címek, szöveg | Avenir Next | az iPhone része, nincs licencdíj |
| Feliratok | Avenir Next félkövér, nagybetűs, ritkított | 11–12 pont |
| Boop hangja, idézetek | New York (dőlt szerif) | ettől lesz Boopnak saját hangja |
| Az edzés pillanata | Avenir Next Condensed, vastag | sehol máshol |

**Építőelemek** (mind megvan a Labban, kipróbálható)

- **Tábla:** grafika ablakban, alatta leltári felirat. Képernyőnként legfeljebb egy.
- **Függő címkés szakasz:** bal oldalt keskeny hasábban a felirat, mellette a tartalom; nagy betűnél egymás alá kerül.
- **Katalógustétel:** sorszámozott sor (01, 02, 03) a nap dolgaihoz.
- **Mutatóvonalas ábra:** alak vagy térkép, az értékek a szélén, vékony vonallal bekötve.
- **Célsávos skála** és **megszokott sávos vonaldiagram:** minden számhoz, aminek van célja vagy szokásos tartománya.
- **Heti sáv két réteggel:** a terem és a sport formával különbözik (négyzet és kör), nem színnel.
- **Gombok:** egy fekete fő gomb képernyőnként; az edzésé kék; a többi vékony keretes.
- **Alsó sáv:** „Kérdezd Boopot” sor Boop jelével, négy fül, „+”.

**Grafika és mozgás**

- 44 grafitkép és 3 mozgás a közös könyvtárban (4 MB és 3 MB), plusz a kódból rajzolt készlet.
- **Boop jele** a nyitott gyűrű és a pont, hét állapottal. Nem forog, nem töltésjelző.
- Mozgás három helyen: megérkezés (Origin), edzés indítása (Ignition), lezárása (Completion). Mozgáscsökkentésnél
  állókép.

**Akadálymentességi szabályok, amiket ez a kör kikényszerített**

- A nagyon vékony betű 40 pont alatt tilos.
- A mutatóvonalas ábrának mindig van „egymás alá” változata nagy betűmérethez.
- Az alsó sáv és a heti sáv betűje egy ponton túl nem nő tovább; hosszan nyomva nagyítva jelenik meg.
- Minden gomb legalább 44 pontos, és felolvasható neve van.

## Javasolt bevezetés

Csak a választásod után indul, és addig az éles alkalmazáshoz nem nyúlunk.

1. **Végleges próbaváltozat** a kiválasztott irányból (vagy a keverékből) a négy képernyőre, a szimulátorban.
   Ezt hagyod jóvá képernyőnként.
2. **Alapkészlet az alkalmazásban:** színek, betűk, építőelemek, Boop jele — a mostani mellé, úgy, hogy még
   egyetlen képernyő sem változik.
3. **Képernyőnként átállás**, mindegyik külön kiadás: **Test → Ma → Edzés → Napló**. A Test az első, mert ott a
   legtöbb az adat és a legkevesebb a gomb, így ott derül ki a legolcsóbban, ha valami nem működik.
4. **A belső oldalak** (edzéslejátszó, részletoldalak, lapok, első indítás) a négy fő képernyő után.
5. **Ikonok:** a mostani 43 fényes ikon helyére a vékony vonalas jelek.
6. **A régi kinézet kivezetése**, amikor minden oldal átállt.

Amit érdemes tudnod hozzá:

- **A futó „egységes kinézet és mozgás” munkád** a mostani kinézetet csiszolja. Ha irányt választasz, annak a
  kinézetre vonatkozó részét érdemes megállítani, a mozgásra és viselkedésre vonatkozó része megmarad.
- **Pénz:** a keretből 7,33 $ maradt. A végleges változathoz várhatóan néhány jobb minőségű kép kell majd; ez
  külön engedélyed után, a kereten belül megoldható.
- **Kockázat:** a nagy betűméretű és kis kijelzős esetek az új irányban több figyelmet kérnek, mint a mostaniban.

## Amit ez a kör nem fed le

- A felolvasó (VoiceOver) feliratai benne vannak a kódban, de kézzel nem hallgattam végig őket.
- A sebességet nem mértem műszerrel; a szimulátorban minden képernyő akadás nélkül görgethető volt.
- A belső oldalak (edzéslejátszó, részletek) közösek, nem irányonként tervezettek.
- A keverék le van írva, de nincs megépítve.
- A tartalom mintaadat; a te adataiddal egyik változat sem futott.

## Hol van minden

| Mit | Hol |
|---|---|
| A próbaalkalmazás forrása | `design-lab/BoopLab/` (közös alap: `Core/`, `Graphics/`; irányonként: `Concepts/A…E/`) |
| Műszaki leírás, indítás, szabályok | `design-lab/README.md` |
| A mostani alkalmazás tartalmi leltára, amihez mértem | `design-lab/TARTALOM-LELTAR.md` |
| Összehasonlító képek | `kepek-lab/` |
| A fényképező és táblakészítő eszközök | `design-lab/tools/` |
