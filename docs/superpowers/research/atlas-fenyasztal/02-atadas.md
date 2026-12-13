# ATLAS · Fényasztal — átadás

> Önálló designkísérlet (`mezo-r36n9.434`) · ág: `design/atlas-fenyasztal` · alap: `ebdd02570` (main, 2026-12-13)
> · **nincs main-be olvasztva, nincs kiadva** · a megbízás: [`00-megbizas.md`](00-megbizas.md) · a munkakánon (angol,
> technikai): [`01-kreativ-irany-es-terv.md`](01-kreativ-irany-es-terv.md).

## 1. Hogyan nézd meg

1. Szimulátor: **„Atlas · Fényasztal”** (iPhone 17 Pro Max). Az app ott van telepítve; ha nem fut, a kezdőképernyőn
   a Boop ikon indítja.
2. Újraépítés és indítás ebből a munkapéldányból:
   ```bash
   cd ios && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project Boop.xcodeproj \
     -scheme Boop -destination "platform=iOS Simulator,name=Atlas · Fényasztal" -derivedDataPath build/app
   xcrun simctl install "Atlas · Fényasztal" build/app/Build/Products/Debug-iphonesimulator/Boop.app
   xcrun simctl launch "Atlas · Fényasztal" io.mrkuhne.boop -preview shell -appearance dark
   ```
3. Kapcsolók az indításhoz: `-appearance dark|light` · `-fatab ma|etel|naplo|edzes|test` (melyik oldal nyíljon) ·
   `-faScroll <rész>` (az oldal egy részéhez görget) · `-faFolded YES` (összecsukott alsó sáv) · `-look eredeti`
   (a régi kinézet, összehasonlításhoz). A `-preview shell` kitalált, de valódinak látszó mintaadatot mutat; a
   szimulátorból a gép tűzfala miatt nincs élő szerver.

## 2. A koncepció

**Fényasztal.** A referencia egy sötét szobában világító műszerfal: középen egy talapzaton álló gyűrű, ami
hologramot vetít, körülötte keretezett, egymáshoz illesztett műszerpanelek. Ebből három dolgot vettem át, és
semmi mást: **(1) a színpadot** — minden főoldal egy talapzatos fénygyűrűvel nyílik, ami az oldal tárgyát vetíti
(Ma: forgó földgömb, Étel: tál, Napló: nyitott jegyzetfüzet, Edzés: kettlebell, Test: emberalak); **(2) a
műszerfalat** — az adatok nem kártyák egymás alatt, hanem sűrű, egymáshoz illesztett, vékony fénykeretes panelek,
párban, ahol a tartalom rövid; **(3) az egyetlen fényszínt** — egy hideg ciánkék fény minden, ami „élő”; más szín
csak jelzés (meleg = figyelj, zöld = rendben, piros = hiba), és a makrók saját színe.

A világos mód nem a sötét megfordítása: **ugyanaz az asztal felkapcsolt alsó világítással** — világos rajzlap, a
fény tusvonallá válik, a hologramokból tusrajz lesz (ugyanaz a kép, fénymaszkként használva).

Ami a referenciából **nem** jött át: az okosotthon-tartalom, az orosz szöveg, a fényképes eszközkártyák szerepe
(nálunk a csempék „ajtók” a szobákba), a sűrű kis ikonok tömege a fejlécben.

## 3. A közös keret

- **Fejléc — egyetlen rövid sor** (a te kérésed, a Horizont kísérletből továbbítva): ATLAS jel és név · naptár ikon
  · beállítások ikon. Nincs oldalcím, nincs dátumsor, görgetéskor sem. Ha nem a mai napot nézed, a naptár ikon
  kivilágosodik és kap egy meleg pöttyöt; a felolvasó (VoiceOver) kimondja az oldal nevét és a kiválasztott napot.
- **Napválasztó** közvetlenül alatta: a hét hét napja hétfőtől, a kiválasztott világít, a mai alá van húzva, a
  napokon az oldal saját jelei (pl. edzésnap, kitöltött nap). Oldalra húzva hetet lép; jövőbeli nap csak ott
  választható, ahol eddig is.
- **Színpad**: balra egy sín az oldal részeihez (koppintásra odaugrik), középen a hologram, jobbra három mutató.
- **Ajtók**: fényképes csempék a szobákhoz, amiket az oldal birtokol.
- **Műszerfal**: a nap adatai panelekben.
- **Alsó sáv**: felül a hosszú „Kérdezd Atlastól” mező mikrofonnal és mellette a kerek „+”, alatta az öt fül
  (Ma · Étel · Napló · Edzés · Test). Lefelé görgetve az öt fül balra összecsúszik az aktív fül ikonjává, és a sor
  `[ikon] [Kérdezd Atlastól … mikrofon] [+]` lesz; felfelé görgetve, a tetejére érve vagy az ikonra koppintva
  visszanyílik. Egy rugós mozgás, közben is megszakítható. Ha egy oldal ráborul (részletoldal), a sáv eltűnik.

## 4. Designrendszer (röviden — a teljes táblák a kánon §3-ban)

| Réteg | Sötét | Világos |
|---|---|---|
| Alap | majdnem fekete kék (#02070D) finom rácsvonalakkal | hideg rajzlap (#EDF3F6) ugyanazzal a ráccsal |
| Panel | mélykék üveg, 1 pt fénykeret, sarokjelek | fehér lap, tuskeret |
| Fény | cián #3FE0FF (kiemelt #A6F4FF) | mély cián tus #00708F |
| Jelzés | meleg #FFB547 · rendben #4ADE9B · hiba #FF6B6B | ugyanezek tompítva |
| Szöveg | fehér 100 / 72 / 48 % | majdnem fekete 100 / 70 / 50 % |

- **Betűk**: számok, címek, apró feliratok Outfit (vékony, nagy számok — ahogy a referencián); folyó szöveg a
  rendszerbetű, hogy a még át nem épített aloldalak ugyanúgy olvassanak.
- **Forma**: panel 14 pt sarok, cella 12, címke 8; 10 pt hézag, 14 pt margó; mélység = fény, nem árnyék.
- **Elemek** (`BoopDesign/Fenyasztal`): panel és panelfej, pár, csempe, címke · ívmérő, gyűrű, glória, oszlopok,
  vonaldiagram sávval, szint, adat, nagy kijelző, állapotsor, pöttysor · gombok (fő, keretes, szöveg), kerek
  ikongomb, választó, léptető · színpad, talapzat, gyűrűkapu, földgömb, hologram, sín, mutatócella · fejléc,
  napválasztó, alsó sáv · váz, üres és hiba állapot.
- **Az egész app egyszerre öltözik át**: a régi elemkészlet színei és kártyaüvege a Fényasztal palettájával és
  panelkeretével válaszol, ha az új kinézet be van kapcsolva — ezért a még át nem épített aloldalak és lapok is az
  új világban jelennek meg. A régi kinézet egy kapcsolóval (`-look eredeti`) érintetlenül visszahozható.

## 5. Mozgás

<!-- filled in after the motion pass -->

## 6. Saját képek

Részletek és költség: [`assets/README.md`](assets/README.md). Röviden: 31 kép készült **0,279 USD**-ért (keret:
1,00 USD), 26 került az appba: hat hologram (tál, kettlebell, jegyzetfüzet, férfi / női / semleges alak) és húsz
ajtócsempe. A kérésekben nem szerepelt név, termék vagy személyes adat. Az emberalak csak illusztráció, az
izomterhelést továbbra is az app ellenőrzött izomjelei mutatják.

<!-- sections 7– (IA map, function map, checked states, self-critique, score) are filled in after the pages -->
