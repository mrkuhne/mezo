# Felfedező: hogyan indítanak a profi appok, és hol tart ehhez képest az Atlas

> Készült: 2026-12-19, a tulajdonos kérésére („küldj egy részletes felfedezőt hogy a profi appok hogy csinálnak
> onboardingot, mert a miénk hiányos szerintem"). Ez a beszélgetés kezdete, nem a terv: a végén három irányt ajánlok,
> és a te véleményedre várok. Jegy: `mezo-r36n9.421.18`.
>
> **Hogyan olvasd:** az 1. rész az egész egy oldalon. A 2–3. rész a profik mintái, a 4. a mai Atlas lépésről lépésre,
> az 5. a hiánytábla, a 6. a három irány az ajánlásommal. A 7. rész megmondja, mit ellenőriztem saját szememmel és
> mit nem.

## 1. Egy oldalon

**Igazad van: a mai indulás hiányos, és közben túl hosszú is.** Egy új ember az első megnyitástól a Ma oldalig
nagyjából **38 képernyőn** megy át és **45–55 dolgot** ad meg vagy dönt el, mégsem kapja meg azt a hármat, amit a jó
appok az első öt percben megadnak:

1. **Ígéret.** Sehol nem mondjuk el, mi az Atlas és mit fog adni. Az első képernyő egy belépő űrlap, ami az új
   embernek is azt mondja: „Jó újra látni".
2. **Első érték.** Behúzzuk 60 nap alvását, mozgását és edzését, de csak darabszámot mutatunk róla („58 éjszaka, 60
   nap mozgás, 21 edzés"), felismerést nem. A végén Atlas három másodpercre köszön, aztán egy üres Ma oldal jön.
3. **Vezetés az első napokban.** Nincs „első három lépés", Atlas nem szól elsőként, és akinek nincs órája, az akár
   két hétig azt látja: „Még ismerkedem a ritmusoddal", haladás nélkül.

Közben az indulás **három külön épült darab egymás után** (alapadatok, összekötés, a 22 lépéses Rutin-felépítő),
három külön számlálóval, és ha az app a közepén bezárul, az összekötés és a Rutin már nem jön elő újra magától.

**Amit a profik tudnak, és átvehető** (a fizetőfalas trükkök nélkül, mert nálunk nincs mit eladni):

- az érték előbb jön, mint a kérés (Duolingo: a regisztráció hátrébb tolása kb. 20 %-kal több napi használót hozott);
- kevés kérdés, de mindegyik látható eredménnyel (Headspace: néhány kérdés után a kezdők aránya 31-ről 63 %-ra nőtt);
- engedélyt egyenként, a haszonnal együtt, abban a pillanatban kérnek (az Apple saját szabálya is ez);
- őszintén megmondják, mikor lesz pontos a szám (WHOOP, Oura, MacroFactor: napok, hetek);
- az AI társ megmondja, mit lát és mire emlékszik, és ez megnézhető, törölhető (Oura).

**Az ajánlásom a „B" irány: rövid indulás, gyors első érték.** Kb. 12–14 képernyő, 3–4 perc, a végén Atlas a behúzott
adataidból mond rólad két-három igaz dolgot, a Ma oldalon pedig három első lépés vár. A Rutin felépítése kikerül a
kötelező útból: felajánljuk, de később is megcsinálható. Részletek a 6. részben.

## 2. Hogyan csinálják a profik, és miért működik

Minden mintánál: mit csinálnak, miért működik, és mennyire erős a bizonyíték. **Fontos szűrő:** a nyilvános adatok
nagy része előfizetéses appoktól jön, ahol a cél a fizetés. Az Atlas meghívásos, személyes app, fizetőfal nélkül,
ezért csak azt vettem át, ami a megértést, a bizalmat és a megmaradást segíti.

### 2.1 Ígéret, még mielőtt bármit kérnének

- **Mit csinálnak:** az első képernyő nem űrlap, hanem egy mondat és egy kép arról, mit kapsz. A Cal AI egy rövid
  bemutatóval nyit arról, hogyan fotózol ételt; a Duolingo a nyelvválasztással és azonnal „építi a tanfolyamodat".
- **Miért működik:** egy felmérés szerint az első képernyőn esik ki a legtöbb ember, nagyjából ötször annyi, mint
  bármelyik későbbin; aki azon átjut, az a közepén már alig morzsolódik. Vagyis az első képernyő a legdrágább hely,
  nem illik űrlapra pazarolni. *(Adapty 2026, előfizetéses appok; a kutató olvasta, én nem tudtam megnyitni a számokat.)*
- **Apple:** az indulás legyen „gyors, szórakoztató és kihagyható", és ne tanítsunk sokat egyszerre.

### 2.2 Hol van a fiók létrehozása

- **Mit csinálnak:** aki teheti, hátra tolja. A Duolingónál előbb egy lecke, a széria elindítása, és csak utána a
  profil. Közben többször felajánlják („Később" gombbal), mielőtt kötelező lenne.
- **Miért működik:** előbb megkedveled, aztán adod meg az adataidat. A Duolingo saját kísérlete: néhány lépéssel
  hátrébb tolt regisztráció kb. 20 %-kal több napi használó; a finomítás később még 8,2 %.
- **Nálunk:** az adataid a szerveren élnek, és meghívó kell, ezért a belépés nem tolható a végére. Az Apple szerint ez
  rendben van, ha a fiók a működéshez kell, de **el kell mondani, mit ad a fiók**, és a belépés legyen kényelmes
  (jelszókezelő, Face ID, jelszó nélküli belépés). Amit átvehetünk: **az ígéret a belépés elé kerül.**

### 2.3 Személyes kérdések: mennyi és milyenek

- **Mit csinálnak:** nagy a szórás. Egy 986 appos felmérésben az átlag 25 képernyő, az egészség-appoknál kb. 36; a
  Noom 113, a Duolingo 76, a másik végen 2–4 képernyő. Az derül ki belőle: a hosszú indulás ott van, ahol az appnak
  előbb meg kell ismernie téged, hogy működni tudjon.
- **Miért működik, amikor működik:** öt dolog teszi elviselhetővé a hosszút: haladásjelző, személyes kérdések,
  „tükör" (visszamondja, amit megtudott), egy kóstoló a termékből, és egy terv, ami a válaszokból épül.
- **Bizonyíték mindkét irányba:** egy páros app 28 lépésről 19-re rövidített, és többen értek a végére (78 → 87 %),
  de aki a rövidebbet kapta, az kevésbé kötelezte el magát. Tehát nem a szám a lényeg, hanem hogy **minden kérdésnek
  legyen látható eredménye**.
- **Jó részletek:** a kényes kérdésnél megmondják, miért kérdezik, és kihagyható (Flo, Noom); a kutatók (NN/g)
  szerint az induláskor csak azt érdemes megkérdezni, ami nélkül az első képernyő nem tud személyes lenni.

### 2.4 Célkitűzés és elköteleződés

- **Mit csinálnak:** egy fő cél, és egy saját vállalás. A Duolingónál te választod a széria hosszát; a Headspace
  megkérdezi, mikor, hol és hogyan fogsz meditálni.
- **Miért működik:** amit magad mondtál ki, azt nagyobb eséllyel tartod. Headspace-kísérlet: a „mikor, hol, hogyan"
  terv után 7,5 %-kal több megnyitás. **De** ugyanott a tényleges meditálás nem nőtt: az indulás önmagában nem csinál
  szokást, a folytatás az első napokon múlik.

### 2.5 Engedélyek: Egészség, értesítés, naptár

- **Mit csinálnak a jók:** egyenként kérik, egy rövid előkészítő képernyővel, ami a hasznot mondja el, és akkor,
  amikor az a funkció szóba kerül. A Cal AI külön képernyőn mondja el, mire kell az Egészség; a Flo megmutatja,
  milyen értesítést kapnál; a Strava a helyadatot az első rögzítésnél kéri, és van út nélküle is.
- **Miért működik:** az ember egy haszonra mond igent, nem egy ismeretlen ablakra. Egy kutatásban már egy gyenge
  indoklás is 12 %-kal több engedélyt hozott, a jó indoklás a rosszhoz képest 81 %-kal többet.
- **Az Apple szabályai** (saját szememmel olvastam):
  - Induláskor csak azt kérd, ami nélkül az app nem működik; a többit akkor, amikor először kell.
  - Az előkészítő képernyőn **egy gomb legyen, „Tovább" jellegű**, ne „Engedélyezem", és ne lehessen róla úgy
    kilépni, hogy a rendszer ablaka meg sem jelenik.
  - Az Egészségnél az Apple a saját engedélylapját várja, ne másoljuk le; a hozzáférést a rendszer beállításaiban
    kezeli az ember.
  - **Az app nem tudja megmondani, hogy valaki megtagadta-e az olvasást**, és az ember azt is választhatja, hogy csak
    a közelmúltat adja oda. Erre fel kell készülni: „nem látok adatot" esetén utat mutatni, nem hibát.
  - Értesítésnél az Apple azt ajánlja, hogy helyzetben kérjük (például az első beállított emlékeztető után), vagy
    „csendes próbaidővel": az első értesítések halkan érkeznek, és az ember ott dönti el, megtartja-e.

### 2.6 Az első „aha", és milyen gyorsan jön

- **Mit csinálnak:** az első percekben történik valami, ami már a termék. Duolingo: egy lecke. Rosebud (AI napló):
  egy vezetett első bejegyzés és rá egy AI-válasz, kb. két perccel az indulás után. Cal AI: „Koppints a pluszra, vedd
  fel az első étkezésed".
- **Miért működik:** az Apple és a kutatók ugyanazt mondják: az ember abból tanul, amit kipróbál, nem abból, amit
  elolvas. A lapozgatós bemutatók a mérések szerint nem javítják, hogy az ember boldogul-e.
- **Ami ránk nézve érdekes:** az Atlas egyik legnagyobb kincse, hogy az első percben 60 napnyi valódi adatot kap. Arra
  nem találtunk nyilvános példát, hogy egy app ebből azonnal „ezt már látom rólad" pillanatot csinálna. **Ez lehet az
  Atlas saját aha-ja**, és itt nem másolnánk senkit.

### 2.7 A terv vagy összegzés felfedése

- **Mit csinálnak:** a kérdések végén egy „elkészült a terved" pillanat: szám, céldátum, görbe (Noom, Cal AI,
  MacroFactor). A Cal AI terve szerkeszthető, vagyis kiindulópont, nem ítélet.
- **Miért működik:** a kérdezés tárgyat hoz létre, nem csak véget ér; az ember látja, mire volt jó a válasza.
- **Vigyázat:** a csak látszatból pörgő „építem a terved" várakoztatás megtévesztés. A valódi munka mutatása (a mi
  behúzásunk tényleg dolgozik) rendben van.

### 2.8 Haladás, kihagyás, folytatás, hossz

- Haladásjelző szinte mindenhol van a hosszabb folyamatokban; a kihagyható lépés nem bünteti az embert.
- Apple: amit valaki kihagyott, azt ne toljuk újra az arcába, de legyen később megtalálható; a beállítás, ami nem
  létfontosságú, halasztható, addig jó alapértékek éljenek.
- Ha az app megszakad, a jók ott folytatják, ahol abbamaradt.

### 2.9 Hang, karakter, mozgás

- A Finch az indulást a karakterrel közös első élménnyé teszi (kikel, nevet kap, ő kérdezi meg a te nevedet). A
  Duolingo kabalája beszédbuborékban kér értesítést. Számszerű bizonyítékot a karakter hatására nem találtunk, a
  példák minőségiek.
- Apple: a mozgás legyen kihagyható, ne az egyetlen hordozója az információnak, és **ne tűnjön el képernyő
  időzítve**, legyen rajta „Tovább" gomb.

### 2.10 Az első nap üres állapotai és a tanulási időszak

- **Mit csinálnak:** nem hagynak üres műszerfalat. A Cal AI egy mondattal megmondja az első teendőt; a Flo két
  konkrét lépést kínál. A mérésre épülő appok őszintén kiírják a tanulást: a WHOOP néhány nap után ad első
  regenerációs számot és kb. egy hónap alatt áll be, az Oura és a MacroFactor heteket mond.
- **Miért működik:** az üres vagy pontatlan szám bizalmat rombol; a „még tanulok, ennyi van hátra" bizalmat épít.

### 2.11 A 2–7. nap

- A Duolingo szerint az első hét a legtörékenyebb, erre épül a széria és az emlékeztetők. A túltolt, bűntudatkeltő
  értesítés viszont visszaüt, ezt a Duolingónál kutatás is kifogásolta.
- Kemény adatot arra, hogy melyik „első heti program" működik, nem találtunk; a józan minta: minden nap egy apró,
  új dolog, amit az app akkor mutat meg, amikor már van hozzá adat.

### 2.12 Az AI társ bemutatkozása

- **Mit csinálnak:** az Oura tanácsadója külön bekapcsolandó, megmondja, milyen adatokat olvas, hangnemet és
  jelentkezési gyakoriságot lehet választani, az „emlékei" megnézhetők és törölhetők, és kiírja, hogy nem orvosi
  eszköz. A WHOOP hasonló emlékezet-kezelést ad (ezt csak közvetve láttuk).
- **Miért működik:** egy egészségadatokkal dolgozó AI-nál a bizalom az első kérdés; aki tudja, mit lát a gép és mit
  jegyez meg, az bátrabban használja.
- Arra, hogy a teljes indulás beszélgetésként jobb lenne az űrlapnál, független bizonyítékot nem találtunk.

### 2.13 Akadálymentesség

- Apple: a szöveg legalább kétszeresére nagyítható legyen, minden vezérlőnek legyen felolvasható neve, elég legyen a
  kontraszt világosban és sötétben is, csökkentett mozgásnál áttűnés legyen csúszás helyett, a gombok legalább
  ujjnyiak. A vizsgált appokról ilyen adatot nem találtunk, ebben az Apple a mérce.

## 3. Amit gyakran rosszul csinálnak

| Hiba | Mi a baj vele |
|---|---|
| Túl hosszú kérdezés látható eredmény nélkül | Az ember dolgozik, és nem kap érte semmit; a válaszok nem változtatnak semmin |
| Engedélyfal az elején | Több engedély egyszerre, indoklás nélkül; az ember reflexből nemet mond, és iOS-en ezt nehéz visszacsinálni |
| Hideg értesítéskérés | A Rosebud előkészítés nélkül kéri; az elemzők szerint hirtelen és indokolatlan |
| Ál-személyre szabás | A Headspace ajánlója túl sokszor ugyanazt adta; az ember észreveszi, ha a kérdés csak dísz |
| Látszat-várakoztatás | „Építem a terved" pörgő kör, ami mögött nincs munka |
| Üres vagy lezárt első képernyő | A hosszú indulás után semmi nem történik, vagy rögtön zárt funkciók jönnek |
| Nagy előzmény-behúzás, ami megakad | A Bevelnél a nagy Egészség-előzmény megakasztotta az indulást; háttérben, látható haladással kell |
| Bűntudatkeltő emlékeztetők | Rövid távon visszahoz, hosszú távon elidegenít |
| Időzítve eltűnő képernyő | Aki lassabban olvas vagy felolvasót használ, lemarad róla |
| Az AI társ túl sokat ígér | Azt mondja, ismer, amikor még semmit nem tud |

## 4. A mai Atlas indulása, lépésről lépésre

A mai fő változat kódjából, nem régi leírásokból. Az alapértelmezett úton (a Rutin be van kapcsolva):

| # | Amit az új ember lát | Megjegyzés |
|---|---|---|
| 0 | **Nyitókép:** egy fénypont, szöveg nélkül | Rendben, rövid |
| 1 | **Belépés:** „boop" felirat, „Jó újra látni", „Lépj be a Boop-fiókoddal." E-mail, jelszó, alul „Van meghívókódom" | Az új embernek is „újra látni"; nincs szó arról, mi ez az app; a régi név áll rajta; nincs elfelejtett jelszó, nincs Face ID vagy jelszó nélküli belépés |
| 2 | **Regisztráció:** „Kezdjük el", négy mező egy képernyőn (meghívókód, név, e-mail, jelszó) | A rossz kód csak a küldés után derül ki |
| 3 | **„Pár adat rólad":** nem, magasság (húzható vonalzó), születési dátum | A nem kiválasztása után a képek azonnal a választott figurát mutatják, ez jó. Nincs visszalépés, nincs haladásjelző, a miért egy fél mondat |
| 4 | **„Mennyi ma?":** első mérlegelés | Nem hagyható ki; akinek nincs kéznél mérleg, tippelnie kell. Eredményt nem kap érte |
| – | *(Itt a szerver már késznek jelöli az indulást.)* | **Ha az app innentől bezárul, a következő megnyitás egyből a Ma oldalra visz**: az összekötés és a Rutin nem jön elő újra, csak a Ma oldal kártyáiról |
| 5 | **„Kössük össze":** Egészség és naptár egy képernyőn, „Engedélyezem" és „Most kihagyom" | Két engedély egy lépésben; a gomb neve az, amit az Apple kifejezetten kerülni kér; értesítésről nincs szó |
| 6 | **„Behúzom az elmúlt 60 napot":** százalékos gyűrű, számláló, a végén „Megvan: 58 éjszaka, 60 nap mozgás és 21 edzés." | **Ez a legerősebb pillanatunk**, valódi munka látszik. De darabszámot ad, nem felismerést |
| 7 | **Rutin-felépítő:** 28 oldal, ebből 22 számozott lépés, „kb. 8–10 perc" (cél, életmód, edzés, sport, program, étkezés, kiegészítők, receptek, kamra, menü, alvás, szokások, jóváhagyás) | Saját haladásjelzője, visszalépése és mentése van, a végén pipás összegzés: ez jó. **De:** az alapadatokat újra megmutatja; a végén előkészítés nélkül ugrik fel az értesítéskérés; és **beégetett mintaszámok** vannak benne (sovány tömeg 67,6 kg, testzsír 17 %, „30 napos átlagod: 8 740 lépés", „Felső–alsó, 8 hét, 32 edzés"), a sport pedig fixen röplabda, a „Másik sport" gomb csak látszat |
| 8 | **„Szia, Boop vagyok":** „Holnap reggeltől én kezdem a napod…" | Kb. három másodpercig látszik, gomb nélkül eltűnik; akkor is ezt ígéri, ha az Egészséget kihagyták; a régi név áll rajta |
| 9 | **Ma oldal:** üres tárcsák, a Rutin kártyája, és egy üzenet: „Még ismerkedem a ritmusoddal" (14 éjszakáig) vagy „Holnap reggel jön az első üzenetem" | Nincs „első lépések"; nincs haladás a tanulásról; a beszélgetés üres lapja azt mondja: „Ismerem a napjaidat", ami az első napon nem igaz; Atlas nem szól elsőként; az első check-int senki nem ajánlja fel |

**Összesen:** kb. 38 képernyő és 45–55 megadott adat vagy döntés, az Apple saját engedélylapjain felül.

**Ami ma is jó, és megtartanám:** a behúzás valódi haladással; az alapadatoknál a megszakadt indulás folytatódik; a
Rutin-felépítő mentése és záró összegzése; a karakterképek már megvannak ezekhez a lépésekhez az új kinézetben; a
hibák és a „nincs net" állapot végig kezelve van.

**Apróságok, amiket közben találtam:** a rendszer engedélykérő ablakainak indokló szövege mindenhol „A Boop…"-pal
kezdődik; az appban nincs fióktörlés és jelszócsere.

## 5. Hiánytábla: ami a profiknál megvan, nálunk nincs

A költség érzésre: **kicsi** = fél nap, **közepes** = egy-két nap, **nagy** = több nap vagy a szervert is érinti.

| # | Ami hiányzik | Mit nyersz vele | Mibe kerül |
|---|---|---|---|
| 1 | **Üdvözlő képernyő ígérettel** a belépés előtt | Az új ember az első pillanatban tudja, mit kap; ez a legnagyobb lemorzsolódási pont | Kicsi; a pár közös képe megvan hozzá |
| 2 | **Külön köszönés új és visszatérő embernek** | Nem mondjuk az újnak, hogy „újra látni" | Kicsi |
| 3 | **Egy ív, egy haladásjelző** az egész induláson, visszalépéssel | Látszik, mennyi van hátra; ma három külön folyamat három számlálóval | Közepes |
| 4 | **Minden kérdés mellett a miért, és azonnali eredmény** (például a magasság és a súly után rögtön egy rólad szóló szám) | A kérdezés nem munka, hanem csere | Kicsi–közepes |
| 5 | **Engedélyek egyenként, a haszonnal, a maguk idejében** (Egészség, naptár külön; értesítés előkészítve, nem meglepetésként) | Több igen, kevesebb reflex-nem; megfelel az Apple szabályainak | Közepes |
| 6 | **„Ezt már látom rólad" a behúzás végén:** két-három igaz felismerés a 60 napból | Az első valódi aha, öt percen belül, és csak az Atlas tudja | Közepes, ha számolt mondatok; nagy, ha Atlas maga fogalmazza (szerver, AI-költség) |
| 7 | **Rövid kötelező rész, halasztható mély beállítás** (a Rutin felajánlva, nem útban) | 38 helyett 12–14 képernyő az első értékig | Közepes; döntés kell róla, mert ma a Rutin az út része |
| 8 | **Megszakadt indulás folytatása** az összekötésnél és utána is | Aki félbehagyja, nem marad félkész appal | Kicsi–közepes |
| 9 | **Őszinte tanulási kijelző** („3 / 14 éjszaka", és mi nyílik meg mikor) | Az üres tárcsa nem hibának látszik, hanem útnak | Kicsi–közepes; a Ma oldalt is érinti |
| 10 | **Három első lépés az első napra** (első étkezés, első check-in, esti zárás) | Az első nap nem üres; a kutatások szerint a tett tanít, nem a bemutató | Közepes; a Ma oldalt is érinti |
| 11 | **Atlas bemutatkozik:** ki ő, mit lát, mire emlékszik, hol nézheted meg; gombbal, nem időzítve | Bizalom az AI iránt az első perctől; ma három másodperc jut rá | Kicsi–közepes |
| 12 | **Atlas első üzenete** a beszélgetésben, ami igaz az első napon is | Nem állítja, hogy ismer, amikor még nem | Kicsi, ha fix szöveg; nagy, ha személyre írt |
| 13 | **Első hét:** minden nap egy apró újdonság, amikor már van hozzá adat | A legtörékenyebb héten van miért visszajönni | Nagy; nagyrészt meglévő funkciók időzítése és értesítések |
| 14 | **Kényelmes belépés:** jelszókezelő, Face ID, elfelejtett jelszó | Nem ragad kint senki; az Apple a jelszó nélküli belépést ajánlja | Nagy; a szervert is érinti, az elfelejtett jelszóhoz levélküldés kell |
| 15 | **Fióktörlés az appban** | Ha az app valaha boltba kerül, kötelező; addig is tisztességes | Nagy; szerver és adattörlés, külön döntés |
| 16 | **Az új név mindenhol az induláson**, a rendszerablakok indoklásában is | Nem „Boop" köszön az Atlasban | Kicsi |
| 17 | **Kihagyható első mérlegelés** | Nem kell hasraütni, ha nincs mérleg | Kicsi |
| 18 | **A Rutin-felépítő mintaszámai és a fix röplabda** | Idegen embernek hamis számokat mutat | Külön hibajegy; a Rutin-felépítő átépítése másik sor a térképen |

**Képek:** a legtöbb lépéshez van már jelenet (köszönés, profil, mérleg, összekötés, behúzás, siker, nincs net, cél,
tervezés, naptár, beszélgetés, ébredés). Új jelenet várhatóan 2–4 kell (például értesítés, „első napod", Atlas
bemutatkozása). Egy új jelenet a férfi és a nő képével együtt kb. 6–13 cent; a 10 dolláros keretből 9,37 elment, 63
cent maradt. **Új képet csak a te külön jóváhagyásod után készítek**, a tervben pontos összeggel.

## 6. Három irány, és amit ajánlok

| Irány | Amit csinálunk | Mit kapsz | Mi az ára |
|---|---|---|---|
| **A · Rendbe tett mai** | Ugyanazok a lépések az új kinézetben, a hibák javítva: üdvözlő, külön köszönés, új név, gombos bemutatkozás, folytatható, értesítés előkészítve. A Rutin bent marad az útban | Rendezett, szép indulás, kevés kockázattal | A legolcsóbb, de marad 38 képernyő, és nincs igazi aha |
| **B · Rövid indulás, gyors első érték** | Üdvözlő → fiók → 5–6 rövid kérdés egyenként, indoklással → Egészség a haszonnal → behúzás közben „ezt már látom rólad" → Atlas bemutatkozik → Ma oldal három első lépéssel és tanulási kijelzővel. A Rutin felajánlva („10 perc, amikor ráérsz"), az értesítés ott kérve, ahol először kell | 12–14 képernyő, 3–4 perc az első valódi értékig; az első nap nem üres | Közepes–nagy munka; a Ma oldalt is érinti; a Rutin szerepe megváltozik, erről döntened kell |
| **C · Atlas beszélgetve vezet végig** | Az egész indulás egy beszélgetés Atlasszal: ő kérdez buborékban, te csempékkel válaszolsz | A legszemélyesebb, leginkább „Atlas-szerű" | A legdrágább és a legkockázatosabb: független bizonyíték nincs rá, és a beszélgetés átépítése most másik munkában folyik |

**Az ajánlásom: B**, a C-ből annyit átvéve, hogy Atlas hangja minden lépésben ott van egy-egy mondattal, de nem az
egész egy csevegés. Azért ezt, mert ez adja meg azt a hármat, ami ma hiányzik (ígéret, első érték, vezetés az első
napon), és a legerősebb meglévő pillanatunkra, a 60 nap behúzására épít.

**Amit a B-ben neked kell eldöntened** (a következő lépésben egyenként kérdezem):

1. **A Rutin helye:** maradjon az indulás része, vagy csak felajánljuk a végén.
2. **Az „Új kinézet" kapcsoló:** az új ember az indulással találkozik, mielőtt bármit kapcsolhatna. Vagy mindenki az
   új indulást kapja, vagy csak az, akinél a kapcsoló be van kapcsolva.
3. **Mennyire legyen Atlasé az első felismerés:** előre megírt, számolt mondatok, vagy Atlas saját szavai (ez
   szervermunka és AI-költség).
4. **Belépés kényelme és fióktörlés:** most, vagy külön munkában később.

## 7. Mit ellenőriztem, és mit nem

- **Saját szememmel, az eredeti oldalon olvastam:** az Apple útmutatóit (indulás, adatvédelem és engedélykérés,
  Egészség, az egészségadatok engedélyezése, értesítéskérés), a Duolingo-kísérletet, a Headspace-kísérletet, a két
  NN/g-cikket, a 28 → 19 lépéses kísérletet, az Oura tanácsadó leírását, a 986 appos felmérést és a Cal AI elemzését.
- **A kutató olvasta, én nem:** az Apple fiókokról és akadálymentességről szóló oldalai, a bolti szabályok, az
  egészség-appok 36 képernyős átlaga. Megnyitni sem tudtam: az Adapty számai (az első képernyő lemorzsolódása) és a
  MacroFactor súgóoldala.
- **Csak közvetve, több forrásból összerakva:** a WHOOP és az Oura tanulási napjai, a Finch, a Flo, a Strava és a Noom
  részletei (harmadik fél elemzései, dátum nélkül).
- **Nem találtunk róla használható forrást:** MyFitnessPal, Lose It!, Ladder, Hevy, Sleep Cycle, Rise, Gentler Streak,
  Zero, Day One, Stoic, Fabulous, Replika, a ChatGPT és a Claude első indulása. Ha valamelyik fontos neked, azt külön
  megnézem, akár úgy, hogy te mutatsz róla képernyőfotót.
- **Általános korlát:** a számok nagy része fizetésre optimalizált appoktól jön; a hatásokat ezért iránynak vedd, ne
  ígéretnek.

## 8. Források

**Apple**
- [Indulás (Onboarding)](https://developer.apple.com/design/human-interface-guidelines/onboarding)
- [Adatvédelem és engedélykérés](https://developer.apple.com/design/human-interface-guidelines/privacy)
- [Egészségadatok az appban](https://developer.apple.com/design/human-interface-guidelines/healthkit) ·
  [az engedélyezés működése](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)
- [Értesítéskérés](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications)
- [Fiókok kezelése](https://developer.apple.com/design/human-interface-guidelines/managing-accounts) ·
  [bolti szabályok](https://developer.apple.com/app-store/review/guidelines/) ·
  [akadálymentesség](https://developer.apple.com/design/human-interface-guidelines/accessibility)

**Kísérletek és kutatások**
- [Duolingo: a regisztráció hátrébb tolása](https://review.firstround.com/the-tenets-of-a-b-testing-from-duolingos-master-growth-hacker)
- [Headspace: kérdések és terv az induláskor](https://irrationallabs.com/case-studies/headspace-doubled-course-starts/)
- [NN/g: engedélykérések](https://www.nngroup.com/articles/permission-requests/) ·
  [NN/g: mobilos indulás](https://www.nngroup.com/articles/mobile-app-onboarding/)
- [28 → 19 lépés: rövidebb indulás kísérlete](https://www.revenuecat.com/blog/growth/everlove-onboarding-experiment)
- [986 app indulása képernyőről képernyőre](https://mobbin.com/blog/the-long-onboarding-a-study-of-1-460-flows)
- [Adapty: az indulás számai 2026](https://adapty.io/state-of-onboarding/report/)
- [A Duolingo megtévesztő mintáiról](https://deceptive.design/articles/teaching-or-manipulating-on-the-adoption-of-bright-and-deceptive-patterns-by-duolingo)

**Appok elemzései és saját oldalaik**
- [Cal AI](https://screensdesign.com/articles/cal-ai-onboarding-paywall-analysis/) ·
  [Flo](https://screensdesign.com/articles/flo-onboarding-paywall-analysis/) ·
  [Strava](https://screensdesign.com/articles/strava-onboarding-design/) ·
  [Finch](https://screensdesign.com/articles/finch-app-onboarding-design/) ·
  [Rosebud](https://screensdesign.com/showcase/rosebud-ai-journal-diary) ·
  [Duolingo lépései](https://screensdesign.com/apps/duolingo-language-lessons/)
- [Noom: 113 képernyő](https://www.rocketshiphq.com/noom-quiz-paywall-funnel-replication/)
- [Oura tanácsadó](https://support.ouraring.com/hc/en-us/articles/39512345699219/) ·
  [WHOOP közösség: tanulási idő](https://www.community.whoop.com/t/how-long-does-it-take-for-whoop-to-learn-your-baseline-metrics/359) ·
  [MacroFactor súgó](https://help.macrofactorapp.com/en/articles/206-what-should-i-do-if-my-initial-expenditure-or-recommended-energy-intake-seems-too-high-or-too-low)

---

*A gépnek:* a négy nyers jelentés (három webes kutató, egy kódfelmérő, kódhivatkozásokkal) a `_recon/` mappában van.
Más app képét vagy szövegét nem másoltuk be; minden összefoglalás saját szavakkal készült.
