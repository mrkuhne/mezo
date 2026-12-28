# Ízlés-lap — Atlas (iPhone + Watch)

> Olvasd el minden látható változás előtt. Legfeljebb 70 sor; soronként egy döntésszám (a `#` jelek a
> [döntésnaplóra](superpowers/research/boop-standalone/14-decisions.md) mutatnak) vagy a tulajdonos szava dátummal.
> Elutasításnál új sor, ugyanabban a munkában. Ellenőrizve: 2026-12-21.

## Így néz ki most az app (a fő ágon)
- **Név:** Atlas (2026-12-17); a telefonon is ez a neve 2026-12-23 óta (ikon, widgetek, engedélykérések; #315).
- **Egy kinézet van: Atlas · Porcelán** (2026-12-27, #328: „mehet az alap az új egyből, régit töröljük most tuti nem kell”). A régi kinézet és a kapcsolója kikerült; a szabályok lent (*A végleges arculat*) és a [`kanon.md`](../.claude/skills/atepites/kanon.md) lapján.
- **Alsó sáv:** Ma · Étel · Napló · Edzés · Test, külön „+”, felette a „Kérdezz Atlastól” sáv (`PorcelanShell.swift`).
- **Üveg, mindig sötétben** (2026-12-28, #333: „nagyon tetszik”, „nem lesz light mode”): a kártyák füstüvegből vannak, az oldal színes fényei átderengenek rajtuk; ami fölött görgetünk, az igazi üveg. Világos mód nincs, a widgetek is sötétek. **A kártya széle hajszálvékony**, vastag keretet ne kapjon („mindegyik nagyon bumbszli”).
- **Átmenet:** kártyából kinyílik, sorból és gombból oldalra nyílik, mindenhonnan vissza lehet húzni (#232).
- **Oldalfej** rögzített vissza gombbal, váz betöltéskor, egyféle gomb és egyféle lap (#239).

## Az első változat tíz visszatérő hibája (2026-12-21, #292)
Az átépítés első változatai ezekkel indultak, és újra meg újra ki kellett javíttatnia („vannak visszatérő elemek, amiket rendszeresen megcsinál magától … és nekem nem tetszenek”). Az első változat ezért **válogat** („Mehet, A”): mi marad elöl, mi megy ajtó mögé, mit javasol elhagyni; funkció nem vész el. Minden látható változásra érvényes, nem csak az átépítésre. Az önellenőrzés: [`elso-valtozat.md`](../.claude/skills/atepites/elso-valtozat.md).
- **1. Túl sok adat elöl.** Elöl csak az legyen, amiért az oldalra megy; régi érték, különbség, bizonytalanság, időpont, darabszám nem, hacsak nem épp erről szól az oldal („nagyon sok a bloat info”, Súly; „az áthúzott kalória nem kell”, Testadatok).
- **2. Ugyanaz kétszer.** Egy adat egy helyen; amit az ábra megmutat, azt nem írjuk ki; aminek van közös gombja (+, naptár), annak nincs második („fölösleges, mert duplázva van az info”, Heti tanulás; „rögzítés nem kell, ott a + gomb rá”, Súly).
- **3. Minden egy kártyára vagy oldalra ömlesztve.** Felül egy kiemelt rész, alatta kevés kártya, mindegyik egy dologról, a részlet a saját oldalán („minden be van tömörítve egy kártyára”, Súly; „túl sok minden keveredik egy helyre”, Szakértők).
- **4. Nincs rangsor, eltérő méretek.** Egy fő üzenet; azonos fajta adat azonos méretben; egy kártyán egyféle ábrázolás („nem látom mire figyeljek”, Súly; „három eltérő egység. nem jó így”, Rutin).
- **5. Szürke alcím és címke a számok alatt.** Szám, mértékegység és jelentés egy sorban, címke helyett ikon; nincs kategóriacím, amit a tartalom úgyis elárul („szürke subtitlek vannak így összevissza”, Súly; „a kcal ne subtitle legyen”, Étel; „nem kell kiírni, hogy Szokások”, 2026-12-13).
- **6. Töltelék és gépies szöveg.** Egy érthető, egész mondat; nincs alcím minden alatt, sablonos dicséret, jel a mondatban („ilyen bullshit szövegek nem kellenek”, Heti tanulás; „mi a saját, mi a 0,4 mi a febr 1.?”, Testadatok, 2026-12-21; „ebből nem értem mi a jóslat?”, Szakértők; „Jó nap volt”, 2026-12-13).
- **7. A testvér-kártyák nem egyformák.** Azonos váz és igazítás; a meglévő elemet használjuk újra, nem rajzolunk másikat („nincsen egységes struktúra”, Szakértők; „már van ilyen design. nem kell több”, Rutin).
- **8. Nincs beszédes ikon, érthetetlen ábra.** Minden kártyának saját ikon; a szokásos műveletek ikon-gombok (naptár, előzmény, „i”); az ábra magyarázat nélkül érthető („beszédes ikonokra”, Rutin; „nem értem most a csík az a cél vagy … mi a vége?”, Súly).
- **9. Hosszú görgetés, lista és magyarázat a főnézeten.** A főnézet egy-két képernyő, csak ami számít: a célokból, ami figyelmet kér, a tényezőkből a két legtöbbet adó és elvivő; előzmény, teljes lista és magyarázat egy koppintásra, saját oldalon („nem túl sok scrolling ez az oldalra?”, „Csak ami számít”, Étel, 2026-12-19; „tegyük egy info gomb mögé”, Szakértők).
- **10. Nincs kitéve a szimulátorba, szó nélkül eltűnik valami.** Az első változat kérés nélkül nyitva van a szimulátorban; amit levett vagy áthelyezett, felsorolja („tedd ki simulatorba pls”, öt munkamenetben; „miket vettünk le az oldalról?”, Súly).

## Mindig
- **Kevés szöveg, több ábra:** az irányt és a mércét mérő, sáv, szín vagy ikon mutassa, ne felirat („tüntessük el a szövegeket, amiket fölöslegesen írunk”, 2026-12-14). A részlet koppintásra nyílik.
- **Ami elérendő, az zöld felé halad, ami határ, az piros felé** (2026-12-14). A fogyás jó vagy rossz színe a célhoz igazodik (#203).
- **Vizuális rangsor:** felül egy hős elem, a dolog alakját mutató kis grafika, saját rajzolt ikon (`mezo-r36n9.177`, #204, #208).
- **A lapozható sor önállóan áll**, alatta pöttyök; soha nincs kártyán belül (#142).
- **Azonos dolog azonos alakban:** az aznapi sport ugyanolyan kártyát kap, mint az edzés (2026-12-14); a fejlécek és a napválasztók egyformák (#223, #224).
- **A szomszédos kártyák ne keveredjenek össze, de ne is üssenek el egymástól** („nem zavaró, hogy nagyon eltérő kártya designok vannak?”, 2026-12-11).
- **Amit elindíthat vagy felülírhat, azt előbb megnézheti**; a gombok alul vannak (`mezo-r36n9.177`).
- **Vissza lehet lépni** minden többlépéses folyamatban („nem tudok visszalépni”, #226).
- **Finom mozgás és rezgés**, ahol értéket állít; a jelző azonnal kövesse az ujját (2026-12-10, #204).
- **Látható változást a szimulátorban mutass**, kérés nélkül (`mezo-0jznu`).
- **Minden meglévő funkció marad**, amikor a kinézet változik („anélkül, hogy bármi elveszne”, 2026-12-12). Elérhető marad, de nem kell minden elöl legyen (#292).

## Soha
- **Csupa szöveg és lista**, végtelen görgetés vagy ömlesztett lista („puritán és béna”, `mezo-r36n9.177`; 2026-12-10, 2026-12-11).
- **„Kevés kártya, sok egymondatos tény”** irány (#119).
- **Fotó a jeleneteken, fejléceken és kártyákon**: rajz kell helyette (#219). Kivétel: a receptek képei (#188) és a saját ételfotói.
- **Nyíl a szövegben**: „A ↔ B” vagy „A → B” típusú cím és mondat (2026-12-13, #237). A szám melletti kis rajzolt irányjel (fel / le) megengedett, a Porcelán így mutatja az irányt (#263).
- **Ugyanaz az értesítésjel minden kártyán** (2026-12-13).
- **Széles, grafikonos kártyák egy aloldal tetején** és ütem-számlap a Súlyon (2026-12-19, Súly: „nagyon nem. küldtem egy referencet, ilyesmire gondoltam”; „84 ütem herot engedjük el”). Helyette kis kártyák egymás alatt, mellettük a figura.
- **Több szín egy grafikonon**, Atlas-ikon az üzenetkártyán, külön ítélet- és Atlas-kártya (2026-12-19, Súly: „megint három különböző színt haszálunk”, „az atlas ikon nem kell mégse”, „Igen, egy kártya”).
- **Egy terület mindene egy oldalon összekeverve**, rendezetlen, adatnehéz kártyák (2026-12-21, Szakértők: „túl sok minden keverdeik egy helyre”, „magyartalan és adat heavy”). Helyette: felül a mai teendő, alatta ajtók a saját oldalakra, minden kártya egy szerkezetben.
- **Emoji**, rendszerikon a saját rajzok helyett (#208; kivétel: a Porcelánban a vezérlők, például nyíl, pipa, plusz, egyvonalas jelek maradnak, minden más jel a saját agyag ikonkészletből jön, #263), „Mezo” a feliratokban (#260).
- Egy kártya alján több eltérő egység (számlap + „hét / 12” + jelvény), és egy oldal részei egy polcra ömlesztve: egy egység elég („7. hét” és a hetek csíkja), a részek kártyák, mindegyik saját részletes oldallal (Rutin, 2026-12-21, #293).
- Egy eredményről két sor, ami ellentmondhat egymásnak („A terv fölött", alatta „Pontosan annyi, amennyit a terv kért"): egy jel és egy mondat, amit egyetlen eredmény dönt el (Edzés közben, 2026-12-21, #296).
- Egy menüben ugyanaz kétszer (két csere, +1 és −1 szett, „Foglalt a gép" és „Később"), vagy ami a gyakorlathoz tartozik (jegyzet, rekordok, technika): összevonva, a gyakorlathoz tartozók kis ikonként a neve alatt (Edzés közben, 2026-12-21, #296).

## Szövegek
- Magyar, emberi, rövid. Statisztika helyett egész mondat arról, mit jelent neki (#237).
- „Rutin” a neve, nem „Évad” (2026-12-11, `mezo-r36n9.317`); „Regeneráció”, nem „Forma” (2026-12-07).
- A kísérő egyetlen hang, a neve Atlas; a szakértőket ő nevezi meg (#234).

## A végleges arculat: Atlas · Porcelán (2026-12-18, #263)
- **Eldőlt:** „megvan az elfogadott prototípus. a mostni Atlas Porcelán, ez lesz a végleges UI megoldás”. Az öt főoldal, a színek, a karakter, a rajzok, az ikonvilág és a szövegelrendezés végleges; a szabályai: [`kanon.md`](../.claude/skills/atepites/kanon.md). A többi terv (Kavics, Zúzmara, Harmat és társaik) lezárva.
- **Átállás:** kész (2026-12-18 – 12-27, #328). Csak a rejtett területek (Évad, Pénz, Levél, Kapacitás) viselik még a régi készletet; mielőtt bármelyik visszajön, át kell építeni. Térkép: [`terkep.md`](../.claude/skills/atepites/terkep.md).
- **Nincs heti napválasztó sor a főoldalak tetején** (2026-12-18, #267: „felesleges mindegyik oldalon a hétváltó sor a tetején. úgyis ott a naptár … nem fogok ilyen sűrűn ugrálni a napok között”). Napot a fejléc naptárában vált; ott a kiválasztott nap benyomódik az oldal színében, ahogy korábban a heti soron. Az új kinézetben ne hozzuk vissza.
- **A Naplón nincs edzés** (2026-12-19, #276: „az egész edzés blokkot vedd ki a naplóból”); utólagos edzésrögzítés az Edzés fülön lesz.
- **Napválasztás: kis naptár ikon, ami lenyit egy naptárt**, nem „Más nap” címke (2026-12-19, #276: „a másik nap gomb béna”).
- **Oldalról becsúszó lista: lebegő, felül-alul lekerekített panel, majdnem a képernyő szélességében**, nem a széltől szélig érő fiók (2026-12-19, beszélgetés-lista: „ne full screen legyen hanem alul és felül legyen lekerekítve picit mint a kártyák”).
- **A rögzített étkezések nem idővonalon vannak, és nincs rajtuk időpont** (2026-12-19: „ez a timeline így nem tetszik”, „az hogy hánykor logoltam tökre nem fontos”): egy kártyán sorok, elöl Atlas pontszáma, a név, és egy sorban a fehérje, szénhidrát, zsír és a kalória egyforma súllyal („a kcal ne subtitle legyen”). A célok és a tényezők előbb jönnek, mint amit már rögzített.
- **Pontszámon nincs mozgó csillogás** (2026-12-19: „a jobb felső sarkában legyen egy pici spark szerűség inkább, nem kell mozognia”): Atlas pontszámát egy kicsi, álló szikra jelöli a kör sarkán.
- **A makróknak saját ikonjuk van** (2026-12-19: „kapjon saját ikont a makró”): csirkecomb, cipó, fél avokádó; a villám, a levél és a csepp mást jelent.
- **Az aloldalak listái lapozható kártyák** (2026-12-19, Súly és Alvás: „mindenhol ahol listák vannak most a súly és alvás aloldalon, azokat váltsuk le kérlek carouselre lapozható kártyákra”); a teendők listája marad lista („az alvásnál a mit tehetsz maradhat lista, bocs”).
- **Egy rövid folyamat lépésenként, teljes képernyőn** (2026-12-21, Esti zárás: „nem kell a 4 egység címe, hanem ez legyen négy külön full screen oldal, kicsit mint a wizard vagy az onboarding”): nem egy hosszú oldal számozott lépéscímekkel.
- **Az ajtókártyákon elég a cím** (2026-12-22, Étkezés és recept: „subtlte nem kell a kártyákra elég a cím”): nincs alattuk állapotsor. **A kalória, a makrók és a „miért ennyi” értékelései magán az oldalon vannak**, nem ajtó mögött („jöjjenek ki a főloldalra kérlek”).
- **Egy étel oldalának tetején nincs kártya, a fotó teljes szélességű** (2026-12-22: „ne legyen hero kártya a felső hanem full screen width legyen”).
- **Az indoklás szép magyar mondat, nem gépi rövidítés** (2026-12-22, Edzés eleje: „a miért ez magyarázat nagyon magyartalan meg ez a -> + 2,5kg béna. ezt fogalmazzuk meg szépen mindig”): nincs benne nyíl, pluszjel és szakzsargon; a számok keretben állnak, legutóbb és ma egymás mellett.
- **A küldetéskártyán nincs szám** (2026-12-22: „a legutúbb szöve nem kell és a súly sem”): a képen pipa jelzi, ha vállalta, alatta a gyakorlat neve és a típusa.
- **Az edzés zárása egy oldal, nem kettő** (2026-12-22: „vonjuk össze a két oldalt … szépen csináld meg tagoltan, egységesen, szerkezet legyen strukturált, minden legyen helye”): csillagok, rekordok, számok, gyakorlatok, izmok, egyforma részekben.
- **A kerek ikonoknak finom, domború peremük van** (2026-12-22, #301: „Mehet a finom”): bal felül fény, jobb alul árnyék. Az erősebb, mélyebb árnyékú változatot nem választotta. Csak olvasható felületen nincs vetett árnyék, hogy az ikon ne tűnjön gombnak.
- **Az ételek listája nem folyhat egybe: minden étel külön kártya, rajta a kalória és a makrók** (2026-12-22, Étkezés rögzítése: „picit strukturálatlan lett a mostanihoz képest … nagyon le lett butítva szép design szempontból. a receptek … és a kamra itemek listázása is nagyon egybefolyik. hiányzik hogy lássam kártyákon a logolt étel makrót és kcalt szépen”). Az új kinézet nem lehet szegényebb a mostaninál.
- **A sorrend mindenhol: kalória, szénhidrát, fehérje, zsír** (2026-12-22: „mindenhol a kcal legyen elől és utána ch protein és fat”). **A rögzítendő étel fotója legfelül, teljes szélességben, rajta a kártyák**, „Ezt látom” cím nélkül („azt ezt látom rész nem kell”).
- **Az élő összesítő nem görög el** (2026-12-23, #308, a Rutin arány-lapja: „ha görgetek lefelé akkor nem látom már fent a dinamikus változást”): a lista rögtön a cím alatt kezdődik, a kör a makrókkal rögzítve áll a fő gomb fölött. Ugyanaz a szám ne álljon a kártyákon is; a színes csíkok maradnak, „azok szépek”. Ezen a lapon a fejezet neve és a cím alatti sor sem kellett.
- **Az egymás melletti számok nem folyhatnak össze** (2026-12-23, #309, Blokképítő: „nagyon összefolynak a sorozat ismétlés és tartalékok. valami kis színt vagy ikont vagy pillt tegyünk rá”): mindegyik a saját színű, besüllyesztett mezőjében áll, és egyforma méretű; egyik sincs „cska oda biggyesztve”.
- **Egy sáv egy szín** (2026-12-23: „a színeket nem értem a csíkban”): egy keretet mutató sávban nincs színes bontás.
- **A kártya mutat, a lentről feljövő fiók állít** (2026-12-23: „egyiket sem lehet innen állítani hanem ha koppintad feljön lentről a drawer … real-time mutatja mire milyen hatással van”): a hatás azonnal, egy-egy mondatban látszik. **Az ikonos mondat alatt nincs alcím** („megint csak nem kell subtitle”).
- **Ott lehessen javítani, ahol a gond látszik** (2026-12-23: „az izomcsoport kártyájára is ki kéne tenni a gyakorlatokat … és engedni hogy ott igazítsa az ember”), és egy oldalon egy hét számai szerepeljenek.
- **A kártyák a képernyő teljes szélességében futnak** (2026-12-23, #311: „megnéztem az oura appot és baromira tetszik hogy náluk full screen width minden kártya … ezt meg kéne csinálni mindenhol”; az első változatra: „tetszik”). A kártya mindkét szélig ér, a sarka lekerekített marad, a szövege a megszokott margón kezdődik. Csak a szélesség jön onnan: a színek, a betűk, a karakter és az ikonok a Porcelánéi. A margón marad: a cím és a puszta szöveg, a lapozható sorok, az egymás melletti két-három kis csempe, a gombok, címkék és mezők, minden lap és kérdező oldal, a beszélgetés, az edzés közbeni képernyő, a blokképítő szerkesztője, a fejléc és az alsó sáv.
- **A kártyák és az ikonok domborúsága visszafogott** (2026-12-23, #312: „picit visszább tudjuk-e venni a 3d hatást a kártyákon? nem teljesen eltűntetni … picit ilyen gyurma feelinget ad”; a három változatból: „Legyen 50%”). A kártyák, a benyomott felületek és a kerek ikonok körüli fény és árnyék fele akkora, mint az első változatban. Erősebb árnyékot sehol nem kér; a rajzolt tárgyak és figurák maradtak.
- **Atlas jele az összefonódó gyűrű, nem a gyöngy** (2026-12-23, #313: „ez a gyöngy nem tetszik, ezt le szerentém váltani”; a választása: „Összefonódó gyűrű”): az öt terület színe egymásba kapaszkodik, a közepe üres. Ugyanez a telefon ikonja, a fejléc jele és Atlas jele az üzeneteinél.
- **A mérők a logó gyűrűjét viselik, a terület saját színében** (2026-12-28, #334: „azt a karikát be kéne szerintem vinni meg azokat a színeket meg a karika stílust az appba … ahol progresst mérünk hogy legyen egy app kohézió”; a két változatból a választása: „Saját szín”): vastag, matt szalagok, egymásra fekvő kerek fejjel, gyöngy nélkül. **Egy gyűrűn belül minden szalag egy árnyalattal sötétebb az előzőnél, világostól sötétig** (2026-12-28, #337: „mindig mondjuk világostól egyre sötétebb? mert így most nagyon egybefolyik”). Megszámolható dolognál (3/5 szokás) egy kész tétel egy szalag. **A logó öt színe együtt csak Atlasén van** (a jele, az egyenleg, az első indulás). A vízszintes csíkok maradtak.
- **Ami még nem kész, a saját helyén várjon, és mutassa, mennyi van meg belőle** (2026-12-24, #318: „tetszik hogy megjeleníti az oura app hogy mennyi idő múlva lesz adata miről - olyan mint egy kis achievement”, és: „mindenhol legyen ott helyben … most tetszik, hogy látom hogy várom ezeket az adatokat”). A várakozó hely a leendő kártya ikonját és címét viseli, alatta a valódi szabály számlálója („4 / 6 edzésnap”) és egy mondat arról, mi lesz belőle. **Soha nem visszaszámlálás** („még 2 nap”), nem dátum, és nem szól kihagyott napról; nincs jelvény, sorozat, pontgyűjtés. Ha megvan az adat, de nincs mit mondani, azt mondja ki. Az első megérkezett eredmény egyszer egy kis „új” jelet kap.
- **A Ma főoldal elrendezése** (2026-12-27, #327, `mezo-r36n9.532`): egy vezető kártya, Atlas üzenetével, az alján a nap következő teendője egy gombbal („annyi tetszik a C-ből hogy ki van téve, hogy mi a következő task”). **Nincs rajta Étel és Mozgás kártya** („az étel és a mozgás fölösleges a mai oldalra, hiszen annak van külön felülete”). **A nap menete végig kint van** az oldal alján („ne legyen kattintós, az legyen kint végig”). **A Szokások az eredeti sorozat-kártya** (kör a kész szokásokkal, láng a napokkal, a hét pöttyei), **a napszak láncával** („látom mennyi van hátra a reggeliből vagy az estiből de ez változzon napszaktól”).
- **Ha Atlas egy mozgásról kérdez, látszik rajta a nap és hánytól hányig tartott** (2026-12-28, `mezo-r36n9.547`: „nem írjuk ki a mozgásnál hogy hánytól hányig volt és melyik napon - ez nem jó … mi van ha több lesz”).
- **A kártya legyen inkább magasabb, mint zsúfolt** (2026-12-27: „lehetnek a kártyák picit … hosszabbak vertikálisan és akkor szebben elfér az info rajta. Oura kártyák is nagyobbak”); a szív és a kör egymás mellett áll, nem egymás alatt.
- **Egy összesítő szám mondja meg, mit számol, és a koppintás vigyen oda, ahol ez látszik** (2026-12-27, Egészség: „mi a 9 érték? az nekem nincs meg és ha rámegyek sem visz sehova”).
