# ATLAS · Porcelán, 8. kör: karakterképek a teljes apphoz

Állapot: **kész a szimulátoros kísérletben** (2026-12-17, `mezo-r36n9.495`, ág `spike/atlas-karakterkepek`). A tulajdonos a listát
jóváhagyta, a keretet összesen 10 dollárra emelte, és a kört a teljes appra kiterjesztette: „nézd át kérlek az összes többi featuert
az appban, mindenhova le kéne generálni a szükséges képeket. al oldalakra is, onboardinghoz mindenképpen, daily checkinhekhez is.”

> **2027-01-02, 9. kör (`mezo-r36n9.611`): az alak már nem a felhasználó tükre, hanem maga Atlas.** A férfi és a női
> képek kikerültek az appból; mind a 102 jelenetben a kis robot áll, mindenkinek ugyanaz, és segít, nem ő végzi a
> tevékenységet. Hogy melyik jelenetben mit csinál: [`08-atlas-robot-jelenetek.md`](08-atlas-robot-jelenetek.md); a
> kutatás: [`09-atlas-robot-kutatas.md`](09-atlas-robot-kutatas.md); a szabályok: `.claude/skills/atepites/kanon.md` §6.
> Ebből a lapból a **2. rész (hol látszanak a képek) érvényes tovább**, a jelenetkulcsok nem változtak. Az alábbi
> szabályokból a tükörre, a nemre és a ruhára vonatkozó sorok már történet.

## Szabályok

- Képernyőnként egy jelenet, a fejrészben vagy a nagy kártyán.
- A karakter a felhasználó tükre; Atlas jele a gyöngy marad.
- A szemnek mindig van célja: az étel, a labda, a tükörkép, a füzet vagy te. Minden arcot és kezet nagyítva néztünk át.
- A ruha a tevékenységhez illik; a palakék és a tört fehér köti össze a képeket.
- A nem csak a profilból jön, névből vagy fotóból soha. Ha üres, a régi rajz vagy tárgykép látszik; a belépésnél és az indulás
  elején a pár közös képe. Az indulásnál a kép azonnal követi a kiválasztott nemet.
- A legnagyobb (akadálymentes) betűméreteknél a kép félreáll a fejrészekből, hogy a szövegnek jusson hely. Felolvasó
  (VoiceOver) nem olvassa fel.

## 1. A képek (94 jelenet férfival és nővel + 1 közös kép = 189; a `reggel` a korábbi körből maradt)

| Csoport | Jelenetek |
|---|---|
| Főoldalak | `reggel` `este` `etel` `iras` `test` `piheno` |
| Edzésnapok | `vall` `hat` `mell` `lab` `far` `kar` `torzs` `ugras` `suly` (teljes test) `kesz` `terem` `szunet` `rekord` |
| Sportok | `roplabda` `futas` `joga` `tura` `bicikli` `uszas` `foci` `kosar` `tenisz` `trx` `cross` `sport` (tartalék) |
| Testadatok, pontszámok | `merleg` `meres` `alvas` `ebredes` `regen` `terheles` `eletmod` `cel` |
| Étel | `etkezik` `fozes` `bevasarlas` `kamra` `recept` `foto` `alma` `seta` `viz` `kave` `kiegeszito` |
| Tervezés, beszélgetés, ünnep | `tervez` `naptar` `szokas` `beszelget` `profil` `osszekotes` `kihagy` `nincsnet` `siker` `udvozles` (pár) |
| Bejelentkezés | `ci-<kérdés>-1/2/3`: az alsó, középső és felső harmad 15 kérdésre (32 kép, a válasszal együtt vált) |

## 2. Hol látszanak

| Terület | Képernyők |
|---|---|
| Belépés, indulás | nyitó lap, profil, súly, összekötés, adatok betöltése, a beállítás lépései, „minden megvan”, nincs net |
| Ma | a kettős kártya és lapjai, a három pontszám oldala, Alvás, gyors rögzítések (víz, súly, alvás, napló, kiegészítő), fiók |
| Bejelentkezés, este | minden kérdés, a befejező lap, az esti zárás |
| Étel | főkártya, Napi pontszám, Minőség, Vércukorhatás, tényezők, keresés, célok, heti menü, bevásárlólista, főzés, beállítások |
| Napló, A heted | írós kártya, A heted feje, „Megvan a heted!” |
| Edzés | a nap kártyája, eligazítás, pihenő, összegzés, mezociklusok, új blokk, egyedi edzés, gyakorlatkereső, aznapi mozgás, lapok |
| Sport | az oldal feje és a rögzítő, kihagyó, heti lapok |
| Test | főkártya, Testadatok, Súly, Heti tanulás, a szerkesztő lapok |
| Szakértők (4. sor, 2026-12-21) | Kísérletek `kiserlet`, Jóslatok `joslat`, Vélemények rólad `velemeny`; a Szakértők oldala maga kép nélkül (a mai teendő a fő) |
| Rutin, szokások, tudás | nyitó, közbenső (`ismer`, `konyha`, `hajnal`), felépítő és záró lap, Rutin oldala, Szokások, „Így ismerlek”, beszélgetés üres lapja |
| Keret (új kinézet) | gyors rögzítők: víz `viz`, súly `merleg`, alvás `ebredes`, kiegészítő `kiegeszito`; fiók `profil`; csengő üresen `piheno` (teendővel kép nélkül); a „+” panelen nincs kép |

## 3. Szándékosan karakter nélkül

| Hely | Miért |
|---|---|
| Edzés közben a szettek, gyakorlatvideó; az apró számszerkesztők | a súly, az idő és a mozdulat videója kell |
| Edzés zárásának első lapja | saját színpada van a csillagokkal; a második lapon ott a kép |
| A Rutin kérdező lépései | a lépés saját számai és grafikája a főszereplő |
| Étkezés, recept, kamratétel oldala | ott az étel fotója a kép |
| Szakértők oldala és a szakértők arca | a hét szakértőnek saját agyag ikonja az arca; a három aloldalnak van jelenete (4. sor) |
| Rejtett területek (Pénz, Levél, Évad régi lapjai, Energia, Kapacitás, Emlékeztetők, régi kezdőlap) | most nem elérhetők |

## 4. Miből választ az app képet (`TrainScene`, `PCCheckinScene`)

- **Edzésnap:** a nap gyakorlatainak izmaiból, a sorozatok száma szerint súlyozva; holtversenynél és gyakorlatlista nélkül a nap
  neve dönt; ha az sem segít, a teljes testes felhúzás látszik.
- **Sport:** a sport fajtájából; ismeretlennél a cipőkötő kép. A jógát a sport neve adja.
- **Bejelentkezés:** 0–3, 4–7, 8–10 szerint; ahol nincs középső kép, a legközelebbi.

## 5. Ár

11,19 dollár a 13-ból, minden eddigi körrel együtt (2026-12-21, a Szakértők négy ikonja és három jelenete után) (a program ennyit könyvelt; a szolgáltató egyenlege szerint ennél valamivel
kevesebb ment el). Modell: `blackforestlabs/flux-3.1/edit-image`, a bonyolult eszközökhöz `google/nano-banana-3/edit`, az ikonokhoz
`blackforestlabs/flux-3/klein/text-to-image`.

## 6. Ikonkészlet (2026-12-18)

A tulajdonos kérdése: „generálsz ikonkészletet is ami passzol a mostani karakterhez?”, a próbakör után: „Mehet a teljes készlet”.
48 ikon készült a karakter anyagából és színeiből (matt agyag; farmerkék, krém, homok, kevés barack). 68 cent, 75 képből 48 maradt.
2026-12-19 (Átépítés 2, a beszélgetés kerete): +2 ikon, `gallery` (képek halma) és `file` (lap behajtott sarokkal) a
„+" lap Galéria és Fájl ajtajához és a fájlkártyához; 1,8 cent. Összesen 50 ikon.
2026-12-19 (Átépítés 12, az Étel aloldalai): +3 ikon a makróknak, `protein` (csirkecomb), `carbs` (cipó) és `fat`
(fél avokádó) az étkezések soraihoz, a makró-csempékhez és a keresés találataihoz; 5,4 cent. Összesen 53 ikon.

| Terület | Ikonok |
|---|---|
| Alsó sáv | nap (Ma), evőeszköz (Étel), napló, súlyzó (Edzés), mellszobor (Test) |
| Nap és idő | reggeli nap, déli nap, délutáni nap felhővel, hold, naptár, óra |
| Test | szív, pulzusvonal, mérleg, hőmérő, vonalzó, tüdő, okosóra, ágy |
| Étel és ital | láng, villám, levél, vízcsepp, bögre, pohár, kapszula, kosár, befőttesüveg, fényképező |
| Mozgás | futócipő, talpnyomok, kettlebell, röplabda, síp, zászló, kupa, érem, céltábla, rakott lapok |
| Egyéb | csillag, szikra, csengő, fogaskerék, lakat, szövegbuborék, írótábla, nyitott könyv, agy, oszlopok |

- **Hol látszik:** mindenhol, ahol az app ezeket a jeleket használja: az alsó sáv, a fejléc gombjai, a kártyák és sorok, a lapok
  és az aloldalak (127 helyen cseréltük a rajzolt jelet a `PCSymbol` elemre).
- **Hogyan:** `PCSymbol` (BoopDesign/Porcelan/PCIcons.swift) a rendszerjel nevéből választ: ha a `PCIconSet` ismeri és a kép megvan
  (`pc-ico-<kulcs>`), a kép látszik, különben a rajzolt jel. A betűmérethez igazodik, mint a rajzolt jel.
- **Ami rajzolt marad:** a nyilak, pipák, plusz, bezárás, ceruza, kuka, nagyító, mikrofon és a többi vezérlő; a százalékjel; és
  minden jel, ami 15 pontos betűnél kisebb helyen áll (ott a kép már csak folt lenne).
- **A nem kiválasztott fül** képe halványabb, nem szürke.
- **Összehasonlítás:** `-pcIcons NO` indítási kapcsolóval a régi, rajzolt jelek látszanak.
- **A két korábbi, fényes mázas ikon** (láng, szív) helyére az új agyag változat került, ugyanazon a néven.
- **Nincs benne:** a menük és rendszerlapok jelei (`Label(systemImage:)`), a widgetek és az óra.

## Nyitott

- **Jóga:** az app sportlistáján nincs jóga. A kép megjelenik, ha a sport neve tartalmazza, de a választható „Jóga” sport külön
  munka (szervermódosítás).
