# Atlas Gleccser — információs architektúra és áthelyezések

Kísérlet `mezo-r36n9.430`. Előtte = `origin/main ebdd02570` (Világos kinézet), utána = `spike/atlas-gleccser`.

## 1. A térkép

```
                                   ATLAS · naptár · beállítások        (egy sor, minden főoldalon)
                                   ─────────── hétsáv (közös nap) ───────────
   Ma            Étel             Napló            Edzés             Test
   mit kell      hogyan eszem     hogy vagyok,     mit edzek,        testadatok,
   ma tudnom                      mi történt       hogy fejlődöm     hosszú trendek
   │             │                │                │                 │
   ├ pontszám ─▶ ├ pontszám       ├ bejelentkezés  ├ eligazítás ─▶   ├ Alvás
   │  oldalak    ├ célok          │  (4 napszak)   │  lejátszó ─▶    ├ Súly
   ├ Atlas       ├ keresés        ├ napló-sor      │  zárás          ├ Testadatok
   │  üzenete    ├ heti menü      ├ heti átlagok   ├ mezociklus      │  és célok
   ├ tegnap      ├ bevásárlólista ├ kézi rögzítés  ├ blokképítő      ├ vezetett
   │  értékelése ├ vércukor       ├ A heted        ├ éves terv       │  beállítás
   ├ Étel ─────▶ ├ idővonal       └ napértékelés   ├ sport           └ Egészség
   ├ Mozgás ───▶ Edzés                             ├ másik nap          összekapcsolás
   └ idővonal                                      └ mi van a termemben

   ─── Kérdezd Atlastól (mikrofon) · „+” (étkezés, víz, kiegészítők, edzés, sport, súly, check-in, napló, alvás) ───
   ─── Ma · Étel · Napló · Edzés · Test ───
```

## 2. Szerepek és a három mélység

| Oldal | Pillantás (1 mp) | Felfedezés (görgetés) | Mélyfúrás (koppintás) |
|---|---|---|---|
| **Ma** | Atlas egy mondata + földgömb; a három lencse (Terhelés · Regeneráció · Alvás) | Atlas üzenete, tegnap értékelése, tanulás/szokások/rutin, a nap csempéi (Étel, Mozgás, Egészség), idővonal | pontszám-oldalak, beszélgetés, napértékelés, Étel, Edzés, Test |
| **Étel** | a nap mérlegmondata + körte; ételpontszám-lencse és az elfogyasztott energia | keresés, futó elemzések, makrók (g / %), minőség és vércukorhatás, energiamérleg, célok, a heted, vércukorgörbe, minőségi tényezők, idővonal | pontszám, célok, keresés, heti menü, bevásárlólista, étkezés részletei |
| **Napló** | a négy bejelentkezés állása + toll; a most nyitott napszak gombja | napértékelés (múlt), heti átlagok, A heted, kézi rögzítés (víz, koffein, alkohol, kiegészítők, sport), naplósor, automatikus adatok | bejelentkezés, pótlás, napértékelés, A heted |
| **Edzés** | a mai edzés neve, tényei és az egy fő gomb + kettlebell | mezociklus, szabad edzés és sport, „Mi van a termemben”, a hét kardió- és izomterhelése, sport a héten, izmok terhelése | eligazítás, lejátszó, eredmény, másik nap, mezociklus, blokképítő, sportnapló |
| **Test** | Egészségfigyelő mondata + torzó a profil szerint; „N/M normál” lencse | tegnap éjjel és a súlytrend egymás mellett, testadatok és célok, testösszetétel, szív és légzés, erőnlét és hőmérséklet | Alvás, Súly, Testadatok, vezetett beállítás, Egészség összekapcsolása |

## 3. Áthelyezések (előtte → utána)

| Funkció | Előtte | Utána | Miért |
|---|---|---|---|
| Étel / táplálkozás | a Ma oldal kártyájáról nyíló külön oldal | **önálló főoldal** a lapsávon (2.); a Ma oldalon rövid összefoglaló csempe marad, ami ide visz | a megbízás öt egyenrangú főoldalt kér; az étel napi, sokszor használt rendszer |
| Oldalcím és dátumsor | minden oldal fejében („Napló · december 13., vasárnap”) | **megszűnt** (tulajdonosi döntés 2026-12-13, egy másik munkameneten át továbbítva); a nap a hétsávon és a „Ma” chipen látszik | rövidebb fej, a tartalom feljebb kerül |
| Naptár | oldalanként más helyen | mindig a fej jobb oldalán, ugyanott | egy fej minden oldalon |
| Beállítások és fiók | a Ma oldal fejéből | minden főoldal fejéből | elérhető bárhonnan |
| Kiválasztott nap | oldalanként külön | **közös**: egy választás minden főoldalra hat | a megbízás 20. pontja |
| Hétsáv | oldalanként saját rajzolat | egy közös „jégmag”, oldalanként saját jellel (Ma: regeneráció; Napló: kitöltött bejelentkezések; Edzés: terem és sport; Test: mérlegelés; Étel: a napi ételpontszám) | egységes nyelv |
| Globális „+” | a lapsáv hatodik helye | a „Kérdezd Atlastól” sor jobb végén | iOS 27-en a hatodik hely „Továbbiak” menüvé esett össze; így a „+” összecsukott sávnál is látszik |
| Kérdezd Atlastól | kérdezősor a lapsáv fölött | ugyanott, mikrofonnal; görgetéskor a sávba ül | a megbízás szerinti viselkedés |
| Atlas üzenete | a Ma oldal tetején kártya | a pillantás-mondat felül, a teljes üzenet a lencsék alatt jégtáblán | érték előbb, részlet utána |
| Pontszámok | gyűrűk kártyákban | három lencse, a középső nagyobb (Regeneráció); koppintásra nagyítva nyílik a pontszám-oldal | egy mérőnyelv az egész alkalmazásban |
| „Mi van a termemben” | az Edzés fej jobb gombja | szakaszsor a szabad edzés alatt | a fej mindenhol ugyanaz |
| Test csoportok (szív, testösszetétel, erőnlét) | lapozható kártyák | egy táblában sorok, mindegyik saját vonallal és szokásos sávval | egyszerre látszik és összevethető |
| Napló kézi rögzítés | külön kártyák | egy tábla soronként léptetővel | kevesebb doboz, ugyanannyi koppintás |

## 4. Ami nem változott

Minden aloldal, lap és folyamat ugyanaz maradt és ugyanonnan nyílik (az új kinézet a régi adatforrásokat és
műveleteket használja, új szerverhívás nincs). A még át nem tervezett aloldalak a régi elrendezésben, de az új
színcsaláddal jelennek meg. A régi kinézet egy indítási kapcsolóval (`-look eredeti`) bármikor visszahozható.
