# 3. Öt kreatív irány (a megbízás 16. fejezete)

> Állapot: 2026-12-12. Jegy: `mezo-r36n9.406`. Előzmény: [felmérés](01-jelenlegi-allapot.md) ·
> [kritika](02-kritika.md). Folytatás: [grafikaigények és a 9 dolláros keret](04-asset-igenyek.md).
>
> Ezek **leírások, nem tervek**: a próbaváltozatok később a telefon-szimulátorban készülnek. A számok a
> példákban kitaláltak („például”). Egyik irány sem talál ki új mutatót vagy funkciót — mind ugyanazt a
> tartalmat öltözteti, amit a felmérés 1.2 pontja felsorol.

## Ami mind az ötben közös

- Ugyanaz a négy hely, a „+” és a „Kérdezd Boopot”; ugyanaz a tartalmi sorrend.
- A kritika hét alapszabálya (papír és tinta, szín = terület, két szín csak Boop jelénél, vékony betű csak
  nagyban, grafika adatból, vezetett szem kártya nélkül, az iPhone saját betűi).
- **Boop jele:** egy tintakorong, ahol a kék és a zöld réteg fedi egymást.
- **Éjszakai pár:** mindegyik irány megfordítható (világos jel sötét alapon).

## Az öt irány egy pillantásra

| | A · Carbon Ledger | B · Graphite Atelier | C · Kinetic Line | D · Bioform Atlas | E · Daily Print |
|---|---|---|---|---|---|
| Magyarul | Szén-főkönyv | Grafitműhely | Mozgásvonal | Élő térkép | Napi lenyomat |
| Egy szóban | Mérőlap | Galéria | Plakát | Atlasz | Újság |
| Kompozíció | Sorok és vonalak, balra zárva, sűrű | Felül nagy grafikai tábla, alatta szellős katalógus | Teljes szélességű sávok, levágott óriásszámok | Egy központi ábra, körülötte jegyzetek | Újságoldal: fejléc, vezércikk, hasábok |
| Betű | SF Pro, közepes vastagság | Avenir Next ultravékony számok + New York talpas | Avenir Next Condensed, vaskos, döntött | IBM Plex Sans + írógépbetűs címkék | New York címek + SF Pro táblázatok |
| Grafika | Szinte semmi | Grafitpor a főszereplő | Mozgásnyom a számok mögött | Szintvonal és pálya = maga az ábra | Nyomdai raszter, metszet, felülnyomás |
| Mi vezeti a szemet | Vastag vonal + szám | A tábla, aztán az óriásszám | Méret és fekete–fehér váltás | Az ábra és a mutatóvonalak | A címsor, mint az újságban |
| Szín jelenléte | ~3 % | ~2 % | ~10 % (a kék vezet) | ~8 % (a zöld vezet) | ~8 % (két tinta) |
| Mozgás | Szinte semmi | A por egyszer leülepszik | Lendületes, irányított | Vonalak kirajzolódnak | A lap „kinyomódik” |
| Érzelmi karakter | Hűvös, megbízható | Csendes, tapintható, személyes | Erős, fegyelmezett | Kíváncsi, nyugodt | Meleg, kulturált, emberi |
| Legerősebb fül | Napló | Ma | Edzés | Test | Ma |
| Leggyengébb fül | Ma (érzelem nélkül) | Edzés (teremben gyenge) | Test, Napló (túl hangos) | Edzés (nincs ereje) | Edzés (kevésbé „műszer”) |
| fal.ai-igény | Minimális | A legnagyobb | Közepes | Kicsi | Kicsi |
| Építési költség | A legkisebb | Közepes | Közepes | A legnagyobb | Közepes |

---

## A · Carbon Ledger — Szén-főkönyv

![A irány színei](szinek/a-carbon-ledger.svg)

**Egy mondat.** A nap egy pontos mérőlap: minden szám a helyén, egyetlen fölösleges vonal nélkül.

**Hangulat.** Laborfüzet, svájci menetrend, német műszer. Nem akar tetszeni — megbízható akar lenni.

**Elrendezés.** Nincs kártya. Minden tartalom **sor**: balra a nagybetűs címke, mellette a szám, jobbra egy
keskeny ábra. A szakaszokat 2 pontos fekete vonal indítja, a sorokat hajszálvonal választja el. Minden balra
zárt, egy rácson ül. Sűrű: a Ma első képernyőjén elfér a három pontszám, Boop mondata és a mai edzés.

**Betű.** SF Pro (a rendszer betűje): szám és szöveg közepes vastagságban, egyforma szélességű számjegyekkel;
címkék 11 pontos félkövér nagybetűvel. **Vékony betű sehol.** Legnagyobb méret 34 pont.

**Szín.** Papír `#F7F7F4`, fehér csak a felugró lapokon, tinta `#111111`, grafit `#565A5E`. Kobalt
`#1F45D6` és malachit `#0B7A5C` kizárólag az ábrák jeleiben és egy 6 pontos négyzetben a címke előtt.

**Grafika.** A négy családból szinte semmi nem jelenik meg a működő oldalakon. Egyetlen kézjegy: a
**napvonalzó** — egy 24 órás beosztású vékony skála a Ma tetején, rajta a nap eseményeinek jelei (alvás,
bejelentkezés, étkezés, edzés). Grafitpor csak az üres állapotokban és az indítóképen.

**Ikonok.** 1,25 pontos vonal, szögletes vonalvég, szigorú geometria. Olyan, mint egy műszer jelölése.

**Adatábrák.** Vízszintes **sávos mérce** (a megszokott vagy célsáv halványan, rajta a mai érték jele) a
tárcsák helyett; 7 napos mini oszlopsor; **meredekségvonal** a „régi → új” értékekhez (például a napi alap
2213 → 2183 kcal); a terem/sport megkülönböztetés tömör és sraffozott kitöltéssel.

**Mozgás.** A szám 0,2 másodperc alatt a helyére pörög, a mérce kinő. Semmi nem ismétlődik.

**A négy képernyő.**
- **Ma:** dátumsor és napvonalzó → három sor (Terhelés 34 % a 20–40-es célsávval · Regeneráció 74 % ·
  Alvás 78 %, 7 ó 12 p) → Boop mondata bekezdésként → Kaja, Mozgás, Egészség három kis táblázatként →
  idővonal menetrendként.
- **Napló:** itt van otthon. A négy bejelentkezés egy 4 × 4-es számtábla (napszak × energia, hangulat,
  feszültség, test), a kézi rögzítés léptetős sorok, az automatikus adatok egyszerű sorok.
- **Edzés:** a hét hét oszlop; a mai edzés adatlap (kezdés, hossz, gyakorlatszám) teljes szélességű fekete
  „Indítás” gombbal; kardió és izom terhelés sávos mércén az optimális sávval; izmok nyolc vízszintes sávban.
- **Test:** alvás, súly, testadatok három sorban, mindegyik mellett vékony trendvonal; a mutatók kétoszlopos
  kis ábrarácsban (testzsír, izomtömeg, nyugalmi pulzus, HRV, légzésszám, véroxigén, csuklóhőmérséklet,
  VO2max), mindegyiken a megszokott sáv.

**Kockázatok.** Ez áll legközelebb ahhoz, amit kétszer „puritánnak” neveztél. A hierarchiát csak a
számméret és a vonalvastagság hordozza; ha ez nem elég, az oldal táblázatkezelőnek hat. Boop szinte
eltűnik. A legkevésbé eredeti, a leghasználhatóbb.

**Asset brief (EN).** Near-zero generative need. Two empty-state plates: *sparse graphite dust drifting in
from one edge on white paper, 85 % negative space, no shapes, no text*. Everything else is code-drawn:
tick rulers, range bars, hatch fills, hairline icons.

---

## B · Graphite Atelier — Grafitműhely

![B irány színei](szinek/b-graphite-atelier.svg)

**Egy mondat.** Minden nap egy számozott grafitlap: felül a mű, alatta a katalógus a napodról.

**Hangulat.** Kortárs galéria katalógusa, rajzműhely. Csendes, tapintható, személyes — a legközelebb az
eredeti elképzelésedhez.

**Elrendezés.** Minden fül egy **táblával** indul: a képernyő felső harmadát kitöltő grafitgrafika papíron,
bal alsó sarkában múzeumi felirat („TÁBLA 346 · 2026. DEC. 12.”). Alatta széles margók, egyetlen hasáb; a
címkék a bal margóra „lógnak ki”, a tartalom jobbra tolva ül. A szakaszokat levegő és egy hajszálvonal
választja el. Aszimmetrikus, de nyugodt.

**Betű.** Itt él a „vékony, kifinomult” kézjegy: a nagy számok **Avenir Next ultravékonyban**, 64–96
ponton. A folyó szöveg Avenir Next normál, a címkék félkövér nagybetű. Boop mondata **New York talpas
betűvel**, mint egy szerkesztői jegyzet.

**Szín.** Meleg papír `#F2F0EA`, a tábla papírja `#F8F7F3`, lágy tinta `#1A1A18`, grafit `#5A5B58`.
Ultramarin `#2438B8` és mély viridián `#2F6B58` csak 1 pontos aláhúzásként és 5 pontos jelként. A felület
97 %-a színtelen.

**Grafika.**
- *Graphite Dispersion* — a főszereplő. A Ma napi lapját a nap rajzolja: a por mennyisége a terhelést, az
  elrendezés nyugalma a regenerációt követi; a dátum teszi egyedivé.
- *Orbital Fields* — a Test táblája: finom, egymást metsző pályák.
- *Kinetic Residue* — az Edzés kisebb táblája: irányított szénhúzás.
- *Topographic Flow* — csak egy 16 pontos csík a Napló tetején. A Napló szinte dísztelen.

**Ikonok.** 1 pontos hajszálvonal, lekerekített vég, és **minden ikonban egy szándékos megszakítás** —
mint amikor a ceruza felemelkedik. Ez a készlet saját kézjegye.

**Adatábrák.** Hajszálvékony trendvonalak, **pontfelhők** (a grafitszemcse mint adatpont), vékony
skálavonal egy jelölővel; a jegyzetek kézzel elhelyezett feliratként. Tárcsa nincs.

**Mozgás.** A nap első megnyitásakor a por 0,8 másodperc alatt „leülepszik” — naponta egyszer. Görgetéskor
a tábla alig érezhetően lassabban mozdul. Mozgáscsökkentésnél áll.

**A négy képernyő.**
- **Ma:** napi grafitlap felirattal → három ultravékony óriásszám egy sorban (például 34 · 74 · 78),
  alattuk apró címke → Boop talpas betűs jegyzete („Elég jó reggel”) → Kaja, Mozgás, Egészség katalógus-
  tételként → idővonal egy vékony függőleges vonalon.
- **Napló:** tábla nélkül, csak a csík. A négy bejelentkezés négy számozott tétel; gyors léptetős sorok.
- **Edzés:** kisebb mozgásnyom-tábla; a mai edzés „kiállítási kártya”: talpas cím (például Vállak és hát),
  három ultravékony szám (17:30 · 68 perc · 5), fekete „Indítás”; a terhelés vékony skálán.
- **Test:** pálya-tábla; alvás, súly, testadatok három lapozható táblaként (a mai három jelenet szerkezete
  megmarad); a mutatók hajszálvonalas tételek a megszokott sávval.

**Kockázatok.** A tábla elviszi az első képernyő harmadát — több görgetés. Az ultravékony szám napfényben
és teremben gyengén olvasható, ezért az Edzésnek kivételszabály kell, ami gyengíti az egységet. A legtöbb
generált képet igényli, a képek súlya nő. Ha a lap nem az adatból születik, egy hét után tapéta.

**Asset brief (EN).** The asset-heavy direction. Master plates: *crushed graphite powder dispersed on
warm white cotton paper, fine charcoal dust, asymmetrical, 70–85 % empty paper, soft tooth of the paper
visible, no objects, no text, studio flat-lay, monochrome* — in four behaviours (sparse drift, dense burst,
edge fall, thin horizontal band). Plus a sprite sheet of single graphite specks and a set of charcoal
strokes for the procedural particle field. One 5-second "dust settling" clip as motion reference.

---

## C · Kinetic Line — Mozgásvonal

![C irány színei](szinek/c-kinetic-line.svg)

**Egy mondat.** A teljesítmény plakátja: hatalmas, sűrített számok, mögöttük ott marad a mozdulat nyoma.

**Hangulat.** Rajtszám, pályakijelző, atlétikai plakát. Erő és fegyelem; a legsportosabb, a leghangosabb.

**Elrendezés.** Margó nélküli, **teljes szélességű sávok**, mindegyik egy állítás. Az óriásszámok kilógnak
a sáv szélén (levágva is olvashatók). **Fekete és papírszínű sávok váltakoznak** — ez adja a ritmust. A
címkék 8 fokban döntöttek. A fő gomb mindig egy teljes szélességű fekete sáv a hüvelykujj alatt.

**Betű.** **Avenir Next Condensed** (az iPhone része): vaskos, nagybetűs, sűrített számok és címek 72–120
ponton; döntött félkövér címkék; a folyó szöveg sima Avenir Next. A sűrített betű a hosszú magyar
szavaknak is kedvez.

**Szín.** Papír `#F7F7F4` és szénfekete `#111111` tömbök (a felület negyede lehet fekete — ettől még
színtelen). Itt a **kék vezet**: `#285BE7` az élő állapot színe (folyó sorozat, mai nap, haladás); fekete
alapon világosabb változata `#6C8CFF`. A zöld `#0B7A5C` kizárólag a pihenőé.

**Grafika.**
- *Kinetic Residue* — a főszereplő: irányított szénhúzás a számok mögött, a lapozás irányát követve.
- *Graphite Dispersion* — „becsapódás” a rekordnál, a befejezésnél.
- *Orbital Fields* — az ismétlések mint egymásra rajzolt hurkok az edzés összegzőjén.
- *Topographic Flow* — nem használja.

**Ikonok.** 2 pontos vonal, 8 fokban döntve, egy vonás mindig túlfut („lendületcsík”). A legvaskosabb
készlet.

**Adatábrák.** Vastag oszlopok és sávok, tömbökre szedett haladás (egy tömb = egy sorozat), nagy
különbségszámok nyíllal, a hét hét tömbként.

**Mozgás.** A számok rugózva csúsznak be, a húzásnyom a lapozás irányába törlődik. **Az aktív és a pihenő
állapot megfordítja az oldalt:** munka = fekete alap, kék jel; pihenő = papír alap, zöld jel. Ezt kéri a
megbízás, és itt a legtisztább.

**A négy képernyő.**
- **Ma:** három sáv, három óriásszám (például 34 · 74 · 78); Boop mondata edzői odaszólásként, félkövéren;
  alul fekete sáv: „VÁLLAK ÉS HÁT · 68 PERC · INDÍTÁS →”.
- **Napló:** visszafogott változat: a sávok vékony sorokká szelídülnek; a négy bejelentkezés négy tömb
  (kitöltött = megvan); a leggyorsabb rögzítés, nagy léptetőkkel.
- **Edzés:** a hazai pálya. A hét hét tömb; a mai edzés plakát; kardió és izom terhelés óriásszámmal
  (például 1640) és vastag mércével, rajta az optimális sáv; az izmok vaskos sávok.
- **Test:** a leggyengébb. A súly egy nagy szám nyíllal (például 84,1 kg ▼), a mutatók eredményjelző-rács.

**Kockázatok.** A Testhez, a Naplóhoz és az esti használathoz túl hangos — pont a „nyugodt magabiztosság”
sérül. Könnyen egy ismert sportmárka alkalmazására emlékeztet. A nagybetűs, szoros sorközű magyar
szövegben az ékezetek összeérhetnek. A kék itt 10 % körül jár, a „85–95 % színtelen” határán.

**Asset brief (EN).** Directional charcoal marks: *a single fast horizontal charcoal smear across white
paper, dry-brush streaks, fine particles trailing in the direction of motion, strong left-to-right
velocity, 60 % empty paper, no figure, no text, monochrome* — three gestures (horizontal drag, arcing
swing, impact burst with spray). One 5-second "smear wipe" clip as motion reference. The streak itself is
better done as a shader along a path.

---

## D · Bioform Atlas — Élő térkép

![D irány színei](szinek/d-bioform-atlas.svg)

**Egy mondat.** A tested mint térkép: szintvonalak és pályák, amelyeket a saját adataid rajzolnak.

**Hangulat.** Tudományos atlasz, terepnapló. Kíváncsi, nyugodt, „csendesen jövőbeli”. Nem kórház —
inkább természetbúvár-füzet.

**Elrendezés.** **Ábra-központú:** minden oldalon egy központi ábra áll, belőle vékony mutatóvonalak
vezetnek a körülötte ülő feliratokhoz és számokhoz, mint egy anatómiai táblán. Minden ábrának sorszáma és
képaláírása van („1. ábra — Regeneráció, 30 nap”). A margón apró mértékegységek, dátumok. Alatta
„jegyzetek”.

**Betű.** IBM Plex Sans (vékony a ≥ 28 pontos címekben, normál a szövegben) és **IBM Plex Mono
írógépbetű** a címkékben, mértékegységekben, képaláírásokban — ettől lesz „mérési jegyzőkönyv”. Ingyenes,
de be kell építeni; ha nem akarjuk, ugyanez megoldható a rendszer saját betűjével és írógépváltozatával.

**Szín.** Hűvös papír `#F5F6F4`, tinta `#14171A`. Itt a **zöld vezet**: malachit `#0B7A5C`, halvány
változata `#DCEAE4` a megszokott sávok kitöltéséhez. A terhelés porosz kék `#1B3A6B` (a tervrajzok kékje),
halványa `#DDE3EC`.

**Grafika.** Itt a grafika **nem dísz, hanem maga az ábra:**
- *Topographic Flow* — az izmok terhelése szintvonalként a testforma fölött (sűrűbb vonal = nagyobb
  terhelés); a súly alakulása gerincvonalként.
- *Orbital Fields* — „az emberi rendszer”: minden meglévő mutató egy pálya, a pálya szabályossága azt
  mutatja, mennyire maradt a megszokott sávjában 30 nap alatt.
- *Graphite Dispersion* — a 30 nap pontfelhőként: minden szemcse egy nap értéke.
- *Kinetic Residue* — nem használja.
Minden ábra mellett ott a szám és egy mondat; az ábra soha nem az egyetlen hordozó.

**Ikonok.** 1 pontos vonal, a vonalvégeken apró **csomópontokkal** — diagramnyelv.

**Adatábrák.** Szintvonal, gerincvonal, pályák, pontfelhő a megszokott sávval, jegyzetelt idősor.

**Mozgás.** Megjelenéskor a vonalak 0,6 másodperc alatt kirajzolódnak; értékváltozáskor 0,4 másodperc
alatt átalakulnak. Folyamatos mozgás nincs.

**A négy képernyő.**
- **Ma:** „Mai ábra”: három nyitott, koncentrikus pálya (terhelés, regeneráció, alvás), a számok
  mutatóvonalon; Boop megfigyelése képaláírásként; alatta jegyzetek.
- **Napló:** terepnapló: függőleges időtengely beosztással, a bejegyzések jobbra-balra jegyzetként; a négy
  bejelentkezés négy kis jelábra.
- **Edzés:** az izomterhelés szintvonal-térképe a központi ábra; a hét gerincvonal; az edzés adatlapja
  egyszerű.
- **Test:** a hazai pálya. „Az emberi rendszer” ábra; a mutatócsoportok kis ábrarácsban, megszokott sávval.

**Kockázatok.** Az új ábrafajtákat meg kell tanulni — lassabban olvashatók, mint egy oszlop; ezért mindig
kell melléjük a szám. A pályák a Ma oldalon „gyűrű más néven” — épp attól távolodnánk. Ez a leginkább
klinikai irány; a papír melegsége és Boop hangja nélkül lelet. A legtöbb programozói munka (az ábrákat
kódból kell rajzolni), az Edzésnek nincs ereje.

**Asset brief (EN).** Almost entirely procedural (contours, orbits, dot clouds drawn from data). Optional
reference plates only: *precise thin-line orbital diagram, intersecting ellipses, hairline black on white,
scientific plate, lots of white, no labels* and *fine contour-line field like a topographic map of a soft
organic form, even hairlines, no labels* — as vector, for studying line rhythm, not for shipping.

---

## E · Daily Print — Napi lenyomat (a szabad lapom)

![E irány színei](szinek/e-daily-print.svg)

**Egy mondat.** A Boop minden reggel kinyomtat rólad egy lapszámot: kéttintás nyomat meleg papíron,
szerkesztői hangon.

**Mit kérdőjelez meg az elképzelésedből.**
1. *Fehér és fekete* helyett **meleg újságpapír és mély tinta** — a papír színe lesz a márka.
2. *Színátmenet* helyett **két tinta felülnyomása**, enyhe illesztési csúszással.
3. *Grafitpor* helyett **nyomdai nyomok:** raszterpont, szemcse, metszett vonalháló — kódból rajzolhatók,
   élesek, olcsók, és nehezebben hatnak „generáltnak”.
4. *Vékony betű* helyett **magabiztos, közepes vastagságú** szerkesztőségi szedés.
5. *Klinikai pontosság* helyett **emberi hang:** Boop a szerkesztő, a nap a vezércikk.

**Hangulat.** Almanach, tudományos melléklet, hétvégi gazdasági lap. Meleg, kulturált, komoly — a
sterilitás ellenszere.

**Elrendezés.** **Újságoldal.** Fejléc („BOOP · 346. szám · szombat, dec. 12.”), alatta a **vezércikk**
(Boop mondata címként és bevezetőként), majd rovatok két hasábban, függőleges hasábvonalakkal; a három
pontszám egy háromoszlopos „tőzsdei tábla”. Az újság a legismertebb sűrű, mégis jól olvasható forma.

**Betű.** New York talpas betű a címekben, közepes–félkövér vastagságban, 24–30 ponton; SF Pro a szövegben
és a táblázatokban, egyforma szélességű számjegyekkel; a rovatcímek kiskapitálisok. Minden az iPhone része.

**Szín.** Csontszínű papír `#EFEBE2`, tinta `#15140F`, meleg grafit `#5E5A52`. Két nyomdai tinta: kék
`#0D4FBF` és zöld `#0B6E52`; ahol fedik egymást, mélytinta `#01223D` születik.

**Grafika — a négy család nyomdai nyelven.**
- *Graphite Dispersion* → **raszter**, amely ritkulva elfogy.
- *Orbital Fields* → **metszett vonalháló**, mint az értékpapírok és bankjegyek biztonsági rajza:
  matematikai, precíz, utánozhatatlan.
- *Kinetic Residue* → **festékhenger-húzás**.
- *Topographic Flow* → **atlasz-tábla** szintvonalakkal.

**Ikonok.** 1,5 pontos vonal, ikononként **egy tömör tintafolt** — bélyegzőhatás.

**Adatábrák.** Időjárástábla-szerű sorok, **sraffozott oszlopok** (a sraffozás a második kategória),
közvetlenül feliratozott vonalak, két tinta két adatsorra, felülnyomás ott, ahol találkoznak.

**Mozgás.** A lap „kinyomódik”: a tömbök olvasási sorrendben, 0,12 másodperces tintafelszívódással jelennek
meg; a két tintaréteg 1 képpontot csúszva áll illesztésbe. Semmi nem ismétlődik.

**A négy képernyő.**
- **Ma:** címlap. Fejléc → vezércikk („Elég jó reggel” + három sor) → tőzsdei tábla a három pontszámmal →
  rovatok: Kaja, Mozgás, Egészség → „A nap rendje” (idővonal) menetrendként.
- **Napló:** anyakönyv, hajónapló: táblázatos, dátumozott, a négy bejelentkezés négy oszlop.
- **Edzés:** sportrovat: eredménytábla, a mai edzés mint kiemelt hír, a terhelés sraffozott mércén.
- **Test:** tudományos rovat: ábrák képaláírással, a mutatók kis táblázatokban a megszokott sávval.

**Kockázatok.** Könnyen nosztalgikusnak hat „jövőbeli” helyett, és a divatos kéttintás-nyomat utánérzésévé
válhat. A talpas számjegy kevésbé „műszer”. A meleg papír elszínezi a fotókat. A sötét párja a
legnehezebb (megfordított újság nem természetes). Az Edzésben a legkevésbé meggyőző.

**Asset brief (EN).** Mostly procedural (halftone screens, guilloche line work, overprint blending). A
few organic textures to buy: *black ink rolled with a brayer on warm uncoated paper, uneven ink coverage,
dry edges, visible paper fibre, top-down, no text* and *coarse stochastic halftone grain fading to white,
warm paper*. No video needed.

---

## Hogyan illenek a fülekhez

| Fül | Legjobban áll | Jól áll | Nehezen áll |
|---|---|---|---|
| Ma | B, E | A, D | C |
| Napló | A | E, B | C, D |
| Edzés | C | A | B, D, E |
| Test | D | B, A | C |

## Első megérzésem — nem választás

A végső, súlyozott értékelés a prototípusok után jön (a megbízás 19. fejezete). Addig ennyit mondanék:

- **B** áll legközelebb ahhoz, amit megálmodtál; ez teszteli becsületesen a grafit-ötletet.
- **A** a kontroll: megmutatja, kell-e egyáltalán a művészet a komolysághoz.
- **E** a kihívó: ha a fekete-fehér túl ridegnek bizonyul, ez a melegebb válasz.
- **C** és **D** egy-egy fülön verhetetlen (Edzés, Test), egész alkalmazásnak kockázatosabb.

A legvalószínűbb jó végeredmény egy **fegyelmezett keverék:** az A váza a Naplóban és az adatsoroknál, a B
táblája a Ma oldalon és az üres állapotokban, a C vaskos számai kizárólag az edzéslejátszóban, a D elve
(„a grafika adatból születik”) mindenhol, és az E felülnyomása a színátmenet helyett. Hogy ez valóban egy
arculat marad-e, azt csak a szimulátor dönti el.
