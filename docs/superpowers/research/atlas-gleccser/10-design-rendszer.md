# Atlas Gleccser — tervezési rendszer

Kísérlet: `mezo-r36n9.430`, ág `spike/atlas-gleccser`, kiinduló pont `origin/main ebdd02570`.
Kód: `ios/BoopKit/Sources/BoopDesign/Gleccser/` (kit) és `ios/Boop/Gleccser/` (oldalak). A koncepció alapja a
`00-kreativ-irany.md`; ez a dokumentum azt írja le, ami ténylegesen elkészült.

## 1. Az elv egy mondatban

**Tiszta mélység:** egyetlen hideg színcsalád, és a mélység az információ mélységét jelenti — ami magasabban „lebeg”
(fejléc, gombok, lencse), az világosabb és tömörebb; ami háttér, az halkabb. Valódi rendszerüveget (iOS 26 Liquid
Glass) csak a lebegő kezelők kapnak; a tartalom matt jégen ül. Oldalanként egy porcelán tárgy a „pillantás” mellett.
Az egyetlen meleg szín a borostyán: figyelmeztetés, semmi más.

## 2. Színek

Minden szín két értékű (sötét · világos), a `Color.vk(dark, light:)` alapján.

| Szerep | Token | Sötét | Világos | Mire |
|---|---|---|---|---|
| Ég teteje / közepe / alja | `skyTop/Mid/Low` | 0D2743 / 091C31 / 061321 | D3E6F6 / E4F0FA / F2F7FC | az oldal háttere (`GLAtmosphere`) |
| Talaj | `ground` | 081A2D | EAF2FA | sima hátterek |
| Tinta 1–3 | `ink/ink2/ink3` | EAF4FF / B3C8DD / 7F9BB8 | 0F2944 / 3B5B7B / 527091 | szöveg három fokozatban |
| Azúr, cián | `azure`, `cyan` | 4FB3FF, 62E0F5 | 1273D4, 2FC3E6 | elsődleges művelet, linkek |
| Kitöltés | `fillA → fillB` | 1A78E0 → 1E9CE4 | 1273D4 → 1894DB | a fő gomb színátmenete |
| Borostyán | `amber`, `amberText` | FFBE5C | E8962E / szöveg 9C5B00 | **egyetlen** meleg jel: figyelem |
| Rendben / rosszabb | `done`, `worse` | 4FD6A0, FF8A75 | 1E9E6A, D9503C | állapotjelzés, soha díszítés |
| Jég (matt) | `frost / frostHigh / frostLow` | fehér 7 / 12 / 4 % | fehér 64 / 86 / 38 % | kártyák, sávok |
| Perem, árnyék | `rimTop`, `rimLow`, `shadow` | | | a jégtábla éle és mélysége |

**Oldalak árnyalata** (`GLTint`, egy családból): Ma azúr 4FB3FF · Étel türkiz 45D9C8 · Napló kékes-ibolya 93A4FF ·
Edzés cián 4FD4F7 · Test ibolya B49CFF. Ez festi az eget, a hétsávot, a lencséket és a tárgy fényét; tartalomra nem kerül.

**A régi elemek is átszíneződnek:** amíg a kapcsoló be van kapcsolva, a még át nem tervezett aloldalak a régi
készletből rajzolnak, de annak színei (semleges tónusok, a terület-árnyalatok, makrók, állapotszínek, a festett
fejek és párnák) a fenti családra képződnek le. Így egy mélyebb oldal sem esik ki a képből.

## 3. Betűk

Kijelző: **Outfit** (számok, címek, gombok) · szöveg: **Manrope**. Mind dinamikus betűméretre skáláz.

| Token | Méret / súly | Mire |
|---|---|---|
| `page` | 36 félkövér | a mai edzés neve, nagy állítás |
| `reading` | 25 közepes | a „pillantás” mondata az oldal tetején |
| `title` | 20 félkövér | szakaszcímek kártyán belül |
| `numberXL / L / M` | 46 / 30 / 21 | lencse- és értékszámok (`monospacedDigit`) |
| `body`, `callout`, `strong` | 16, 15, 15 vastag | olvasnivaló |
| `caption`, `label` | 13, 11,5 nagybetűs ritkított | magyarázat, címke |

## 4. Térköz, sugár, ritmus

Lépcső 4-es alapon (`s1…`): 4 · 8 · 12 · 16 · 20 · 24 · 32. Oldalmargó 20. Sarok: chip 12, csempe 18, tábla 28.
Az oldal alján 150 pont szabad hely a kérdezősávnak és a lapsávnak. Szakaszok között 24 pont.

## 5. Felületek és elemek

| Elem | Mi ez | Szabály |
|---|---|---|
| `GLAtmosphere` | az oldal ege, az oldal árnyalatával | egy fényfolt felül, nincs zaj, nincs véletlen gradiens |
| `GLFrost` / `GLPane` | matt jégtábla perem- és mélységfénnyel | soha nincs tábla a táblában |
| `GLBead` | kis porcelán gyöngy ikonnal | sorok, csempék, a „+” panel gombjai |
| `GLSection` | ritkított nagybetűs szakaszcím, opcionális link | szakaszfej mindig a tábla fölött, nem benne |
| `GLRow`, `GLDivider` | sor gyönggyel, megjegyzéssel, nyíllal | listás részekhez |
| `GLButton` | elsődleges (kitöltött) · jég · csendes | egy oldalon egy elsődleges |
| `GLIconButton` | 44 pontos üveg kör ikon | csak lebegő kezelőkön van valódi üveg |
| `GLChip`, `GLSegments`, `GLStatus` | választók, állapotcímke | állapot = jelentés, nem dísz |
| `GLLens` | körív-mérő számmal, opcionális célsávval és „100 % fölött” jellel | a pontszámok és terhelések egy nyelve |
| `GLSparkline`, `GLBars`, `GLLevel`, `GLTrendLine` | mini-grafikák | rés = rés, soha nem nulla; a saját szokásos sáv halványan |
| `GLCore` | a hét „jégmagja”: 7 nap, napi telítettség és pont | minden oldalon ugyanaz, oldalanként más jelentésű jellel |
| `GLObject` | oldalanként egy porcelán tárgy, lassú „lélegzés” | díszítés, soha nem funkcionális (nem izomtérkép) |
| `GLBone`, `GLEmpty`, `GLProblem`, `GLStaleLine` | betöltés, üres, hiba, régi adat | minden oldalon ugyanazzal a nyelvvel |

## 6. Fejléc és navigáció

- **Fejléc (tulajdonosi döntés, 2026-12-13):** egyetlen 52 pontos sor — ATLAS szóvédjegy, naptár, beállítások. Nincs
  oldalcím és nincs dátumsor, görgetéskor sem. Ha nem a mai nap van kiválasztva, megjelenik egy „Ma” visszalépő chip.
  A szóvédjegy koppintásra az oldal tetejére görget. A sor alatt rögtön a hétsáv vagy a tartalom jön; görgetéskor a
  tartalom a rendszer saját elmosásával tűnik el a sor alatt.
- **Mélyebb oldal fejléce:** vissza · az oldal neve · egy művelet (például „Mit jelent ez a pontszám?”).
- **Lapsáv:** öt egyenrangú fül (Ma · Étel · Napló · Edzés · Test). Fölötte a „Kérdezd Atlastól” sor: Atlas gömbje,
  mikrofon, és mellette a globális „+”. Görgetéskor a fülek az aktív fül ikonjává húzódnak össze, a kérdezősor a
  sávba ül hosszú mezőként; a mikrofon és a „+” ott is megmarad.
- **Közös nap:** egy kiválasztott nap minden főoldalon; ami jövőt nem ismer (Ma, Étel, Napló, Test), a mai napot mutatja.

## 7. Mozgás

| Token | Érték | Mire |
|---|---|---|
| `micro` | rugós, 0,16 s | gombnyomás, kapcsoló |
| `component` | rugó 0,34 / 0,84 | kártya, választó, lencse |
| `navigation` | rugó 0,44 / 0,88 | oldalváltás, görgetés a tetejére |
| `fade` | 0,2 s | a csökkentett mozgás helyettesítője |
| `stagger` | 0,045 s | szakaszok egymás utáni beúszása (`glReveal`) |

Megvalósult mozgások: szakaszok lépcsőzetes beúszása; nyomásra összehúzódó gombok; a lencse a Ma oldalról nagyítva
nyílik a pontszám-oldalba (közös elem átmenet); a lapsáv összecsukódása és a kérdezősor beülése görgetéskor; a
porcelán tárgy lassú lélegzése; a hétsáv napváltása; a „+” panel a sarokból emelkedik. **Csökkentett mozgásnál** minden
áttűnéssé egyszerűsödik, a lélegzés leáll.

## 8. Saját grafika

Hat porcelán tárgy, egy családban: földgömb (Ma), körte (Étel), toll (Napló), kettlebell (Edzés), férfi és női
torzó (Test, a profil neme szerint; ha nincs megadva, a férfi). Készítés, ár, utasítások: `13-assetek.md`.
Ha egy kép hiányzik, rajzolt porcelán gyöngy áll a helyén ugyanabban a méretben.

## 9. Kerülendők (és hogyan kerültük el)

- Egyforma kártya mindenhol → a pillantás kártya nélkül ül az égen; az értékek csempék; a sorok listák; a mérők lencsék.
- Véletlen gradiensek → csak az ég és a fő gomb kap színátmenetet.
- Túl sok üveg → üveg csak a lebegő kezelőkön; a tartalom matt jég.
- Értelmetlen ragyogás → fény csak a lencse ívén és a tárgy alatt.
- Készlet-ikonok tömege → a pillantásnál saját tárgy; ikon csak gyöngyben, egy színcsaládban.
- Kártya a kártyában → a részletező tartalom szakaszcím alatti táblában, sosem egymásba ágyazva.
