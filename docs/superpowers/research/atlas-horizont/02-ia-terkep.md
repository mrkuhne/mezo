# ATLAS · Horizont — információs térkép (előtte → utána)

Ág: `spike/atlas-horizont` · alap: `ebdd02570` (origin/main, 2026-12-13) · jegy: `mezo-r36n9.440`.
A kapcsoló: az új arc az alapértelmezett ezen az ágon; `-atlasLook eredeti` indítási kapcsolóval (vagy az
`atlas.look = eredeti` beállítással) a régi Világos keret jön vissza, változatlanul.

## 1. A keret

| Előtte (Világos, main) | Utána (Horizont) | Miért |
|---|---|---|
| Natív alsó fülsor: Ma · Edzés · Napló · Test, + külön Boop-mező és „+” a fülsor fölött | Saját alsó sáv: **Ma · Étel · Napló · Edzés · Test**, mellette a csillag (Atlas) és a „+” | A megbízás öt egyenrangú oldalt kér; az Étel saját fület kap |
| Lefelé görgetésre a natív fülsor összehúzódik, a Boop-mező megmarad | Lefelé görgetésre a fülek az aktív fül ikonjába húzódnak (balra), a csillag hosszú „Kérdezd Atlastól” mezővé nyílik mikrofonnal, a „+” marad; visszagörgetésre vagy az ikonra koppintva visszanyílik | A meglévő viselkedés megmarad, a referencia ritmusában |
| Minden oldalnak saját fejléce (naptárgomb balra, cím, dátum, egyes oldalakon hétsáv) | **Egy közös, egysoros fejléc** mind az öt oldalon: ATLAS márkajel, naptár és beállítások (Edzésen még a „Termem”); oldalcím és dátumsor nincs, közvetlenül alatta a hétsáv vagy a tartalom; görgetéskor vékony sáv marad a márkajellel és a naptárral | A tulaj kérése (2026-12-13): a fejléc legyen nagyon rövid, egy sor |
| A kiválasztott nap oldalanként külön él | **Közös kiválasztott nap**: ha az egyik oldalon másik napot választasz, a többi is arra áll, ahol ennek értelme van (Ma, Napló, Test: csak múlt; Edzés: csak a blokk hetén belül) | A megbízás szinkron napot kér |
| Fiók: a Ma fejlécében | Beállítások és fiók: a közös fejléc fogaskerék gombja minden oldalon | Mindenhonnan elérhető |
| Atlas csevegés: a Boop-mezőből | Atlas csevegés: a csillagból; a mikrofon egyenesen hangfelvétellel nyitja | Az AI külön belépési pont, nem fül |

## 2. Oldalanként

| Funkció | Előtte | Utána | Réteg |
|---|---|---|---|
| **Ma** — Atlas reggeli üzenete | „Boop üzenete” jelenet a lista első elemeként | A festett Kristályváros-hős címsora és szövege, „Mire figyeljek ma?” gombbal a csevegésbe | Áttekintés |
| Ma — Terhelés / Regeneráció / Alvás | Három számlap a hős panelben | „Állapotod ma” éjszakai műszerpanel három gyűrűvel; koppintásra a részletoldal nyílik (a gyűrűből nagyít) | Áttekintés → Mélység |
| Ma — „Boop a tegnapodról” | Sor az üzenet alatt | Idézetkártya „Atlas a tegnapodról”, „Elolvasom” | Felfedezés |
| Ma — A mai napod (Kaja · Sport · Egészség lapozó) | Lapozó három kártyával | Rács: Étel-gyűrű (→ **Étel fül**), Edzés-csempe (→ Edzés fül), Egészségfigyelő sáv (→ Test fül) | Felfedezés |
| Ma — Idővonal | Lista | „Mai menetrend” éjszakai panel, időpontokkal és pipákkal (a referencia „TODAY’S SCHEDULE” mintájára) | Felfedezés |
| Ma — Heti tanulás / A heted, Szokások, Rutin, Szakértők | Saját kártyák | Ugyanazok a kártyák, ugyanabban a sorrendben, a Horizont színeivel | Felfedezés |
| Ma — Múltbeli nap | Naptárgomb | Közös hétsáv + naptár; „Ma” visszaváltó | — |
| **Étel** (új fül; előtte Kaja szoba a Ma-ról) | Ma → Kaja szoba | Saját fül; a Ma összefoglalója ide vált | — |
| Étel — pontszám | Számlap kés-villa között | Kertkupola-hős a pontszámmal és egy mondattal; koppintásra a pontszám-oldal | Áttekintés |
| Étel — makrók, nettó energia | Két külön kártya | Egy éjszakai „Energia és makrók” műszer: szegmentált fánk (zsír/szénhidrát/fehérje), sávok a célhoz, gramm/% kapcsoló, nettó energia skála | Felfedezés |
| Étel — keresés | Kereső sor | Ugyanaz, Horizont kártyán | Felfedezés |
| Étel — étkezések óránként, „+” minden órán | Idővonal a lap alján | „Mai étkezések” feljebb került, közvetlenül a keresés alá | Felfedezés |
| Étel — vércukorhatás, minőség, célok, tényezők, heti menü, bevásárlólista | Kártyák | Ugyanazok; vércukor éjszakai panelen, minőség két csempe, célok egy panel | Felfedezés |
| **Napló** — a nap négy pillanata | „A nap négy bejelentkezése” jelenet | Csillagvizsgáló-hős: hány pillanat van meg, négy kis bolygó (kész / most / kimaradt / később), „Most: …” gomb a bejelentkezésre; alatta a meglévő jelenet a részletekkel és pótlással | Áttekintés |
| Napló — átlagok, A heted, kézi sorok, bejegyzések | Kártyák és sorok | Ugyanazok | Felfedezés |
| Napló — automatikus sorok (lépés, edzés, kardió, stressz, kaja-pontszám) | Öt sor | „A nap számai” éjszakai panel: lépés- és kaja-gyűrű, edzés (→ Edzés fül), kardió, stressz | Felfedezés |
| **Edzés** — mai edzés | Plakát-jelenet vagy kártya | Gerinc-hős: cím, fókusz, három tény, nagy lejátszás gomb („Indítás” / „Folytatom”), „Másik nap”, „Aznapi mozgás”, „Mégis a mai napot csinálom” | Áttekintés |
| Edzés — mezociklus | Kártya oszlopokkal | Éjszakai panel emelkedő hetekkel (az aktuális kiemelve) → blokk oldal | Felfedezés |
| Edzés — egyedi edzés / sport | Két kártya | Két csempe | Felfedezés |
| Edzés — heti terhelés + sport | Lapozó | Egy éjszakai panel: Kardió és Izom gyűrű az optimális sávval, a hét sportjai pipákkal, „Részletek” / „Rögzítés” | Felfedezés |
| Edzés — izmok | Lista | Lista sávokkal | Felfedezés |
| Edzés — „Mi van a termemben” | Csúszka ikon | „Termem” gomb a közös fejlécben | — |
| **Test** — Egészségfigyelő | Kártya az alvás alatt | Köd-hős: címsor, mondat, eltérő értékek, normál/mért gyűrű, „Kapcsold össze”; a profil neme szerint választott alak (ha van kép) | Áttekintés |
| Test — alvás, súly | Lapozó jelenetek | Ugyanazok | Felfedezés |
| Test — testértékek csoportjai | Csoportonként lapozó | Csoportonként egy panel, minden érték saját trendvonallal | Felfedezés |

## 3. Mi nem mozdult

Minden mélyebb oldal (pontszám-oldalak, szobák, Kaja aloldalak, étel- és receptoldal, edzéslejátszó, blokkszerkesztő,
Testadatok, A heted, Rutin, csevegés, rögzítő „+” menü, bejelentkezés és esti zárás) változatlan útvonalon nyílik;
csak a színeket veszik át az új rendszerből. Ezek újratervezése a következő szakasz.
