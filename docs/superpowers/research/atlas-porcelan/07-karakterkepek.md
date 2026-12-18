# ATLAS · Porcelán, 8. kör: karakterképek a teljes apphoz

Állapot: **kész a szimulátoros kísérletben** (2026-12-17, `mezo-r36n9.495`, ág `spike/atlas-karakterkepek`). A tulajdonos a listát
jóváhagyta, a keretet összesen 10 dollárra emelte, és a kört a teljes appra kiterjesztette: „nézd át kérlek az összes többi featuert
az appban, mindenhova le kéne generálni a szükséges képeket. al oldalakra is, onboardinghoz mindenképpen, daily checkinhekhez is.”

## Szabályok

- Képernyőnként egy jelenet, a fejrészben vagy a nagy kártyán.
- A karakter a felhasználó tükre; Atlas jele a gyöngy marad.
- A szemnek mindig van célja: az étel, a labda, a tükörkép, a füzet vagy te. Minden arcot és kezet nagyítva néztünk át.
- A ruha a tevékenységhez illik; a palakék és a tört fehér köti össze a képeket.
- A nem csak a profilból jön, névből vagy fotóból soha. Ha üres, a régi rajz vagy tárgykép látszik; a belépésnél és az indulás
  elején a pár közös képe. Az indulásnál a kép azonnal követi a kiválasztott nemet.
- A legnagyobb (akadálymentes) betűméreteknél a kép félreáll a fejrészekből, hogy a szövegnek jusson hely. Felolvasó
  (VoiceOver) nem olvassa fel.

## 1. A képek (91 jelenet férfival és nővel + 1 közös kép = 183; a `reggel` a korábbi körből maradt)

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
| Rutin, szokások, tudás | nyitó, közbenső, felépítő és záró lap, Rutin oldala, Szokások, „Így ismerlek”, beszélgetés üres lapja |

## 3. Szándékosan karakter nélkül

| Hely | Miért |
|---|---|
| Edzés közben a szettek, gyakorlatvideó; az apró számszerkesztők | a súly, az idő és a mozdulat videója kell |
| Edzés zárásának első lapja | saját színpada van a csillagokkal; a második lapon ott a kép |
| A Rutin kérdező lépései | a lépés saját számai és grafikája a főszereplő |
| Étkezés, recept, kamratétel oldala | ott az étel fotója a kép |
| Szakértők | a hét szakértőnek saját portréja van |
| Rejtett területek (Pénz, Levél, Évad régi lapjai, Energia, Kapacitás, Emlékeztetők, régi kezdőlap) | most nem elérhetők |

## 4. Miből választ az app képet (`TrainScene`, `PCCheckinScene`)

- **Edzésnap:** a nap gyakorlatainak izmaiból, a sorozatok száma szerint súlyozva; holtversenynél és gyakorlatlista nélkül a nap
  neve dönt; ha az sem segít, a teljes testes felhúzás látszik.
- **Sport:** a sport fajtájából; ismeretlennél a cipőkötő kép. A jógát a sport neve adja.
- **Bejelentkezés:** 0–3, 4–7, 8–10 szerint; ahol nincs középső kép, a legközelebbi.

## 5. Ár

8,98 dollár a 10-ből, minden eddigi körrel együtt (a program ennyit könyvelt; a szolgáltató egyenlege szerint ennél valamivel
kevesebb ment el). Modell: `blackforestlabs/flux-3.1/edit-image`, a bonyolult eszközökhöz `google/nano-banana-3/edit`, az ikonokhoz
`blackforestlabs/flux-3/klein/text-to-image`.

## 6. Ikonkészlet — próbakör (2026-12-18)

A tulajdonos kérdése: „generálsz ikonkészletet is ami passzol a mostani karakterhez?” Tizenkét ikon készült a karakter anyagából és
színeiből (matt agyag; farmerkék, krém, homok, kevés barack): nap, evőeszköz, napló, súlyzó, mellszobor (Test), hold, vízcsepp,
mérleg, naptár, óra, kupa, oszlopok. 29 cent, 32 képből 12 maradt.

- **Hol látszik:** az alsó sáv öt ikonja, a naptár gomb, a Test kártya és a Testadatok sorai, az Edzés sorai, a Ma idővonala, és
  minden kerek ikonhely (`PCGlyphSeat`), ahol a jelnek van képe.
- **Hogyan:** `PCSymbol` (BoopDesign/Porcelan) a rendszerjel nevéből választ: ha a `PCIconSet` ismeri és a kép megvan
  (`pc-ico-<kulcs>`), a kép látszik, különben a rajzolt jel. A nyilak, pipák, plusz, bezárás és a többi vezérlő szándékosan
  rajzolt marad. A nem kiválasztott fül képe halványabb, nem szürke.
- **Összehasonlítás:** `-pcIcons NO` indítási kapcsolóval a régi, rajzolt jelek látszanak.
- **Nincs kész:** a teljes készlet (kb. 45 további tárgy: szív, láng, futó, pohár, csengő, fogaskerék és társaik). A két korábbi,
  fényes mázas ikon (`pc-ico-flame`, `pc-ico-heart`) még a régi anyagból van; a teljes körben ezek is újra készülnének.

## Nyitott

- **Jóga:** az app sportlistáján nincs jóga. A kép megjelenik, ha a sport neve tartalmazza, de a választható „Jóga” sport külön
  munka (szervermódosítás).
