# ATLAS · Fényasztal — saját képek: jegyzék és költség

> Készült: 2026-12-13 · munka: `mezo-r36n9.434` · a tulajdonos kerete: **legfeljebb 1,00 USD** új költés.
> **Elköltve összesen: 0.447 USD** (52 kép). Első kör: 0.279 USD (31 kép; kor-1-mintak 0.036 · kor-2-vegleges 0.198 ·
> kor-3-javitas 0.045). Második kör (a tulajdonos új kerete: „1 dollárért csinálhatsz képeket”): **0.168 USD**
> (kor-4-ikonok, 21 kép). A két kör együtt is az eredeti 1,00 USD-s plafon alatt marad, így bármelyik olvasat szerint
> belefér.

## Hogyan készültek

- Eszköz: `scripts/fal.mjs` (a korábbi kísérlet költségkapus futtatójának másolata, saját főkönyvvel és 1,00 USD
  plafonnal). A kulcs csak a környezetből jön, sehová nem íródik ki. Minden kép előtt keretellenőrzés, minden kör előtt
  és után egyenlegolvasás.
- Modell: `blackforestlabs/flux-3/klein/text-to-image` (a szolgáltató jegyzékében kereskedelmi használatra jelölt).
- A kérésekben **nincs** terméknév, személynév, projektnév, személyes vagy egészségadat — csak a kép leírása.
- Két képcsalád, mindkettő egy-egy közös stílusmondattal (`prompts/*.batch.json`):
  - **HOLO** — fénydrótvázas „hologram” tiszta fekete háttéren. Az app nem képként, hanem **fénymaszkként** használja
    (`FAHolo`): a fekete átlátszó lesz, a vonalak a téma fényszínét kapják — ezért ugyanaz a kép sötét módban világító
    hologram, világos módban tusrajz a fényasztalon.
  - **TILE** — sötét, kékeszöld tónusú tárgyfotó az „ajtó” csempékre; az alsó harmad sötét, oda kerül a felirat.
- Emberalak: **férfi, női és semleges** változat is készült (`fa-holo-figure-m/-f/-n`); arctalan, ruha és anatómiai
  részlet nélkül. Az izomterhelést **nem** ez a kép mutatja, hanem az app meglévő, ellenőrzött izomjelei.
- Öt képet újra kellett venni (négy csempén ember jelent meg a tiltás ellenére, a semleges alak férfinak hatott);
  az első változatok is megmaradtak, az app nem használja őket.
- A teljes méretű eredetik (JPEG) a `raw/` mappában vannak a gépen (nincsenek a tárolóban, mert 14 MB); a tárolóba
  az `archive/` mappa kerül: ugyanazok a képek teljes méretben, tömörebb HEIC-ben. Seed és leírás alapján bármelyik
  újra legyártható.

## Jegyzék (`manifest/ledger.json`, `manifest/assets.json`, `manifest/app-assets.json`)

| Kép | Mire való | Méret | Seed | USD | Az appban |
|---|---|---|---|---|---|
| `s1-holo-figure-m` | Test page stage hologram (male); style sample | 768×1152 | 4101 | 0.009 | `fa-holo-figure-m` |
| `s1-holo-bowl` | Étel page stage hologram; style sample | 1024×1024 | 4102 | 0.009 | `fa-holo-bowl` |
| `s1-holo-kettlebell` | Edzés page stage hologram; style sample | 1024×1024 | 4103 | 0.009 | `fa-holo-kettlebell` |
| `s1-tile-rutin` | Door tile: Rutin; style sample | 768×896 | 4104 | 0.009 | `fa-tile-rutin` |
| `s2-holo-figure-f` | Test page stage hologram (female) | 768×1152 | 4201 | 0.009 | `fa-holo-figure-f` |
| `s2-holo-figure-n` | Test page stage hologram (neutral fallback) | 768×1152 | 4202 | 0.009 | nem használt (első változat) |
| `s2-holo-journal` | Napló page stage hologram | 1024×1024 | 4203 | 0.009 | `fa-holo-journal` |
| `s2-tile-szokasok` | Door tile: Szokások | 768×896 | 4300 | 0.009 | `fa-tile-szokasok` |
| `s2-tile-szakertok` | Door tile: Szakértők | 768×896 | 4301 | 0.009 | nem használt (első változat) |
| `s2-tile-heted` | Door tile: A heted | 768×896 | 4302 | 0.009 | `fa-tile-heted` |
| `s2-tile-receptek` | Door tile: Receptek | 768×896 | 4303 | 0.009 | `fa-tile-receptek` |
| `s2-tile-kamra` | Door tile: Kamra | 768×896 | 4304 | 0.009 | `fa-tile-kamra` |
| `s2-tile-italok` | Door tile: Italok | 768×896 | 4305 | 0.009 | `fa-tile-italok` |
| `s2-tile-menu` | Door tile: Heti menü | 768×896 | 4306 | 0.009 | `fa-tile-menu` |
| `s2-tile-lista` | Door tile: Bevásárlólista | 768×896 | 4307 | 0.009 | `fa-tile-lista` |
| `s2-tile-checkin` | Door tile: Bejelentkezés | 768×896 | 4308 | 0.009 | nem használt (első változat) |
| `s2-tile-este` | Door tile: Esti zárás | 768×896 | 4309 | 0.009 | `fa-tile-este` |
| `s2-tile-iras` | Door tile: Naplóírás | 768×896 | 4310 | 0.009 | `fa-tile-iras` |
| `s2-tile-mezo` | Door tile: Mezociklus | 768×896 | 4311 | 0.009 | nem használt (első változat) |
| `s2-tile-egyedi` | Door tile: Egyedi edzés | 768×896 | 4312 | 0.009 | `fa-tile-egyedi` |
| `s2-tile-sport` | Door tile: Sport | 768×896 | 4313 | 0.009 | `fa-tile-sport` |
| `s2-tile-alvas` | Door tile: Alvás | 768×896 | 4314 | 0.009 | `fa-tile-alvas` |
| `s2-tile-suly` | Door tile: Súly | 768×896 | 4315 | 0.009 | `fa-tile-suly` |
| `s2-tile-testadatok` | Door tile: Testadatok és célok | 768×896 | 4316 | 0.009 | `fa-tile-testadatok` |
| `s2-tile-viz` | Door tile: Víz | 768×896 | 4317 | 0.009 | `fa-tile-viz` |
| `s2-tile-kiegeszitok` | Door tile: Kiegészítők | 768×896 | 4318 | 0.009 | nem használt (első változat) |
| `s3-tile-checkin` | Door tile: Bejelentkezés (second take: the first one showed a person) | 768×896 | 4401 | 0.009 | `fa-tile-checkin` |
| `s3-tile-mezo` | Door tile: Mezociklus (second take: the first one showed a person) | 768×896 | 4402 | 0.009 | `fa-tile-mezo` |
| `s3-tile-szakertok` | Door tile: Szakértők (second take: the first one showed a person) | 768×896 | 4403 | 0.009 | `fa-tile-szakertok` |
| `s3-tile-kiegeszitok` | Door tile: Kiegészítők (second take: the first one showed a person) | 768×896 | 4404 | 0.009 | `fa-tile-kiegeszitok` |
| `s3-holo-figure-n` | Test page stage hologram (neutral fallback) (second take: the first one read as male) | 768×1152 | 4405 | 0.009 | `fa-holo-figure-n` |

Az appba kerülő változatok kicsinyítve vannak (hologram 600–640 px, csempe 384 px széles JPEG, összesen
605 kB): `ios/Boop/Fenyasztal/Fenyasztal.xcassets`.

## Második kör — hologram ikonok a modulokra (2026-12-13)

A fényképes ajtócsempék a második körben kimentek (a fénykép a referenciakép okosotthon-világából jött, az egészség
funkcióihoz nem illett). Helyettük minden ajtó egy kis **hologram tárgy** lett, ugyanabban a HOLO stílusban, mint a
színpad képei, fénymaszkként (`FAHolo`) használva. A régi csempeképek megmaradtak a katalógusban és az archívumban.
Kör díja a számlán: 0.168 USD (21 kép, átlagosan 0,008 USD).

| Kép | Mire való | Méret | Seed | USD | Az appban |
|---|---|---|---|---|---|
| `s4-ico-szokasok` | Module icon (hologram): Szokások | 768×768 | 4501 | 0.008 | `fa-ico-szokasok` |
| `s4-ico-rutin` | Module icon (hologram): Rutin | 768×768 | 4502 | 0.008 | `fa-ico-rutin` |
| `s4-ico-szakertok` | Module icon (hologram): Szakértők | 768×768 | 4503 | 0.008 | `fa-ico-szakertok` |
| `s4-ico-heted` | Module icon (hologram): A heted | 768×768 | 4504 | 0.008 | `fa-ico-heted` |
| `s4-ico-checkin` | Module icon (hologram): Bejelentkezés | 768×768 | 4505 | 0.008 | `fa-ico-checkin` |
| `s4-ico-este` | Module icon (hologram): Esti zárás | 768×768 | 4506 | 0.008 | `fa-ico-este` |
| `s4-ico-iras` | Module icon (hologram): Naplóírás | 768×768 | 4507 | 0.008 | `fa-ico-iras` |
| `s4-ico-mezo` | Module icon (hologram): Mezociklus | 768×768 | 4508 | 0.008 | `fa-ico-mezo` |
| `s4-ico-egyedi` | Module icon (hologram): Egyedi edzés | 768×768 | 4509 | 0.008 | `fa-ico-egyedi` |
| `s4-ico-sport` | Module icon (hologram): Egyedi sport | 768×768 | 4510 | 0.008 | `fa-ico-sport` |
| `s4-ico-kereses` | Module icon (hologram): Keresés | 768×768 | 4511 | 0.008 | `fa-ico-kereses` |
| `s4-ico-menu` | Module icon (hologram): Heti menü | 768×768 | 4512 | 0.008 | `fa-ico-menu` |
| `s4-ico-lista` | Module icon (hologram): Bevásárlólista | 768×768 | 4513 | 0.008 | `fa-ico-lista` |
| `s4-ico-receptek` | Module icon (hologram): Receptek | 768×768 | 4514 | 0.008 | `fa-ico-receptek` |
| `s4-ico-kamra` | Module icon (hologram): Kamra | 768×768 | 4515 | 0.008 | `fa-ico-kamra` |
| `s4-ico-italok` | Module icon (hologram): Italok | 768×768 | 4516 | 0.008 | `fa-ico-italok` |
| `s4-ico-viz` | Module icon (hologram): Víz | 768×768 | 4517 | 0.008 | `fa-ico-viz` |
| `s4-ico-kiegeszitok` | Module icon (hologram): Kiegészítők | 768×768 | 4518 | 0.008 | `fa-ico-kiegeszitok` |
| `s4-ico-alvas` | Module icon (hologram): Alvás | 768×768 | 4519 | 0.008 | `fa-ico-alvas` |
| `s4-ico-suly` | Module icon (hologram): Súly | 768×768 | 4520 | 0.008 | `fa-ico-suly` |
| `s4-ico-testadatok` | Module icon (hologram): Testadatok | 768×768 | 4521 | 0.008 | `fa-ico-testadatok` |
