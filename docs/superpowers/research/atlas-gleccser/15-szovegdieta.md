# 15 — Szövegdiéta az öt főoldalon (tulajdonos, 2026-12-14)

> A tulajdonos 16 „egy pillantás” szabályt adott, majd pontosított: **filozófiaként** kell alkalmazni az öt
> főoldalon, finom kézzel — a fölösleges, magától értetődő szöveg tűnjön el; az érték irányát és mércéjét
> mérőóra, kitöltés és szín mondja el; szöveges gomb helyett egyértelmű ikon (pipa = mentés). A tartalom (Atlas
> üzenete) olvasható marad, új megerősítő lépés nem kerül be. Minden kivett szöveg a képernyőolvasó címkéjébe
> vagy tippjébe került.

## Közös elemek (`ios/BoopKit/Sources/BoopDesign/Gleccser/`)

| Elem | Mit tud |
|---|---|
| `GLLens` — most **nyitott mérőóra** (alul rés) | szám a gyűrűben; a jó tartomány halvány ív; `aim` színezés |
| `GLAim` (`.reach`, `.limit`, `.band`, `.none`) | cél felé zöldül, korlát felé pirosodik, jó sávban zöld, fölötte piros; az irány mindig az adatból jön |
| `GLLevel(aim:)` | sáv ugyanazzal a színezéssel, a jó tartomány halványan a sávon |
| `GLSlices` | szeletelt sáv: ahány hét / alkalom / cél, annyi szelet |
| `GLIconValue` | ikon + érték fix szélességű ikonoszlopban (óra = kezdés, időzítő = hossz, lábnyom = lépés) |
| `GLMacro` | fehérje = hal, szénhidrát = répa, zsír = csepp — mindenhol ugyanaz |
| `GLTopicMark` | témajel (szív, hold, tüdő…); borostyán csak ha figyelmet kér |
| `GLIconButton` | kerek ikon-gomb, inaktívan halvány |

## Oldalanként

| Oldal | Ami lement | Ami grafika / ikon lett |
|---|---|---|
| **Ma** | „Elég jó reggel”; a mérők alcímei („Mai cél 20–40 %”, „jó formában”, „7 ó 12 p”); „Atlas üzenete” felirat + időpont + „Beszéljük meg →”; „A mai napod”, „Idővonal” cím; „Étel” / „Mozgás” / „Egészség” felirat; „/ 2 400 kcal”; makrónevek; gyakorlatszám, percek; „Indítás” szöveges gomb; „Minden a megszokott tartományban”; „terv” | nyitott mérők: Terhelés jó sávja halvány ív (benne zöld, fölötte piros), Regeneráció / Alvás cél felé zöldül; földgömb az üzenet fejében, mellette óra (tegnap) és beszélgetés ikon-gomb; Étel: szám + sáv a cél halvány sávjával, ételpontszám kis mérőn, makrók ikonnal; Mozgás: edzés neve, óra + kezdés, kerek lejátszás jel, lábnyom + lépés sáv; Egészség: nagy rendben/mért mérő + témajelek; idővonal: villám + kcal, hal + fehérje; szokás-kártya: „Most jön” és nyíl ki, „Megvan” = pipa, „Rögzítem” = + |
| **Étel** | a pontszám napi szava; „Evett energia”, „/ cél kcal”, „Még … fér bele”; a kereső alcíme és nyila; „Makrók” cím, „cél N g”; Minőség / Vércukor ítélet-mondata és alsora; „Nettó energia”, „Égetett”, „Evett” felirat; a −1500…+1500 skálafeliratok; „Célok” cím, „N / M teljesült”, „Érd el”, „Ne lépd túl”, nyíl; „A heted” cím, sornyilak; vércukor-jelmagyarázat; „Idővonal” cím és üres mondat | pontszám cél felé zöldülő mérőn; kcal sáv halvány jó sávval; makró mérők alatt ikon; Minőség / Vércukor: sáv + ikon-szám (hüvelykujj = pozitív tényező, nyíl = kiugrás); láng + égetett, villa-kés + evett; célok: szeletelt sáv a teljesültekről, cél sor zöld felé, korlát sor piros felé |
| **Napló** | „A reggeli bejelentkezés most nyitva” és címke; „Koppints…” tipp; idő és „energia” a kész köröknél; „kimaradt”, „Pótlom”; „Most kitöltöm” gomb; „Kézi rögzítés”, „Mai bejegyzések”, „Automatikus” cím; „/ cél” értékek, „mai adagok”, sornyilak; stressz szava; „Mentés”, „Másik napra” szöveges gomb; „Ma még nincs napló-sor.” | a nyitott kör koppintásra indítja a kitöltést; + ikon-gomb az új / pótló bejelentkezéshez; víz: sáv a cél felé + kerek +; lépés, étel-pontszám: rövid sáv a cél felé; stressz: korlát-sáv és jelentést hordozó nyíl (fel = piros, le = zöld); napló: pipa = mentés (halvány, amíg üres), naptár = másik nap |
| **Edzés** | tények feliratai; „% megvan”; „Indítás”, „Másik nap”, „Mégis a mai…”, „Aznapi mozgás” szöveges gomb; „Mezociklus” felirat, „x. hét / y”, nyíl, felosztás-sor, „Most: …”; „Szabadon” cím, csempe-alsorok, „Választok →”; „A heted”; terhelés szava és „Optimális sáv: …”; „Sport a héten”, „/ N alkalom”, „Részletek”, „Rögzítés”; izom %; jelmagyarázat szavai | óra / időzítő / lista ikon + érték; nagy kerek lejátszás + egy sor kerek ikon-gomb (érem, naptár, visszanyíl, mozgás); hetek szeletelt sávja; terhelés mérő a jó sáv halvány ívével; sport: szeletelt sáv + kerek +; jelmagyarázat ikonnal (súlyzó = terem, futó = sport) |
| **Test** | „Minden a megszokott tartományban” és „Egészségfigyelő” címke; „normál”; „Alvás · tegnap éjjel”, időpontok, állapot-szöveg, „N pont”; „Súly”, „Trend ·”, cél-szöveg, legutóbbi mérés sora; „Részletek →”; „Testadatok és célok” cím, lábjegyzet, a nem-varázsló gomb; állapot-szövegek a sorokban | rendben/mért mérő a test-figura mellett; hold + éjszaka hossza + állapot-ikon + kis pontszám-mérő; mérleg + kg + iránynyíl (színe a cél irányát követi); kártya-koppintás = részletek, kerek + = rögzítés; sorokban állapot = színes ikon |

### Második kör: a Ma két régi kártyája (tulajdonos: „Igen, azokat is”)

| Kártya | Ami lement | Ami grafika / ikon lett |
|---|---|---|
| **Rutin** (nagy kártya) | „x. hét / y” címke és nyíl; „cél N kg”; „kcal edzésnapon”, „alvás · …”, „edzés a héten” | a hetek útja egyedül mondja a hetet; cél-ikon + kg; a rajzolt ikonok alatt csak „kcal”, a lefekvés ideje, „hetente” |
| **Rutin** (kis kártya, építés közben) | „Rutin · x. hét / y”, „(5 / 20)”; a magyarázó alsorok („Kb. 10 perc…”, „Ott folytatod…”, „Az előzőből kitöltöm…”); nyíl | a gyűrű mutatja a hetet / lépést; óra + 10 perc; súlyzó + edzésnapi kcal, hold + pihenőnapi kcal; kerek + (új Rutin) vagy lejátszás (folytatás) a nyíl helyén |
| **Heti tanulás** | dátum-címke; „Megnézem →” (a kártya koppintása ugyanaz); „Rendben” szöveges gomb | pipa = rendben, elrejtem |
| **A heted** (hétfői kártya) | dátum-címke; „N gyors kérdés vár” és a „minta · dolog rólad · kb. N perc” sor; „Kezdjük →” / „Folytatom →” sáv | kérdés, minta, ember és óra ikon számmal; kerek lejátszás a koppintás jeleként |

A kivett szövegek a képernyőolvasóban maradtak. Kép: `media/15-szovegdieta-rutin-tanulas.jpg`.

## Funkció-paritás

Egy funkció sem tűnt el: minden szöveges gomb ikon-gomb lett vagy a kártya koppintásába költözött (Részletek →
kártya, Most kitöltöm → a nyitott kör, Indítás → kerek lejátszás). A régi kinézet (`-look eredeti`) változatlan:
a megosztott kártyákon (szokások, napló-mező) a változás csak az új kinézetben él.

## Ami maradt (következő kör)

- A Ma **Szakértők** kártyáján a „A Táplálkozód szerint” sor ugyanazt mondja, mint a „Táplálkozó” címke (nem volt a kérésben).
- A mélyebb oldalak (pontszám-oldal, aloldalak) nem voltak ennek a körnek a részei.
- Képek: `media/15-szovegdieta-*.jpg` (az első kör), `media/15-szovegdieta-javitasok.jpg` (a javított Ma, napló-mező, Test).
