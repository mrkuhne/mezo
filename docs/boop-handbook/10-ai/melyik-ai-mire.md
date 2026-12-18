---
cim: Melyik AI mire
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [S3, B0, B3, B8]
osszefoglalo: 2026-12-16 óta Claude ír, gondolkodik és nézi a fotókat, az OpenAI teszi kereshetővé az emlékeket, a Google írja le a hangot — és minden feladat a hozzá illő, olcsó, okos vagy legerősebb modellt kapja.
---

## Mit csinál
| Feladat | Ki csinálja (élesben) | Szint |
|---|---|---|
| Chat, mélyebb kérdés (miért, hogyan, tanács, több nap értelmezése) | Claude Sonnet | okos |
| Chat, egyszerű kérés (rögzítés, egy dolog létrehozása, rövid kérdés a saját adatról, köszönés) és az előszűrő, amely ezt eldönti | Claude Haiku | olcsó |
| Reggeli összefoglaló szövege, egymondatos sorok, étkezés-értékelés, napzáró | Claude Haiku | olcsó |
| Étkezés felismerése szövegből, fotók (étkezés, címke, alvás-képernyőkép) | Claude Haiku | olcsó |
| Heti áttekintés, emlékkönyv, rólad szóló profil | Claude Opus | legerősebb |
| Szakértői Tanács: a javaslatok és a Szkeptikus | Claude Haiku | olcsó |
| Szakértői Tanács: a végső döntés | Claude Opus | legerősebb |
| Éjszakai összefüggés-keresés (hipotézisek) és a Szkeptikusa | Claude Sonnet | okos |
| Előrejelzés, kihívás, heti javaslat | Claude Haiku | olcsó |
| Rólad tudott tények összevonása | Claude Sonnet (a terv Haiku volt, javításra vár) | okos |
| Napi kártyák (2026-11-19 óta kikapcsolva) | Claude Sonnet lenne | okos |
| Hang leírása szöveggé | Google Gemini | hang |
| Emlékek beágyazása (keresési lenyomat) | OpenAI kis beágyazó modell | beágyazás |

## Hogyan működik
- Minden AI-hívás egy közös kapun megy át, ami tudja, melyik funkció kéri (például „reggeli összefoglaló”, „chat”).
- Egy útválasztó dönt a modellről, sorrendben: hívásfajta szerinti kivétel (hang, kép) → ha a költségkeret szűkül, olcsó
  modell → funkciónkénti kivétel → az alapértelmezett olcsó vagy okos szint.
- Modellt cserélni beállítással lehet, kódváltoztatás nélkül.
- **Chat-előszűrő (2026-12-14):** ha a felhasználó nem választott módot, egy olcsó, egyszavas döntés megmondja, egyszerű-e
  a kérés. Egyszerűnél a válasz a „Gyors” módban fut: olcsó modell, kevés gondolkodás, legfeljebb két adatlekérő kör.
  Minden kétes esetben (mélyebb kérdés, értelmetlen válasz, hiba, 3 másodpercnél lassabb döntés) marad a megszokott út,
  és fotós vagy fájlos kérdésnél sincs gyors út. A kézzel választott mód mindig nyer. A gyors válasz alá nem kerülnek
  javasolt kérdések, szakértői nézőpontok és „Erre építettem” jelölés — ahogy eddig a kézzel választott „Gyors” módban sem.
- **Gyorsítótár:** a kérés elejének állandó része (Boop utasításai) külön jelölve megy az AI-nak, így a második
  kérdéstől jóval olcsóbb.
- Minden szöveg magyarul készül; angol fiókhoz egy angol nyelvi utasítás kerül a végére.
- Az OpenAI és a Google modelljei tartalékként megmaradtak: egyetlen szerverbeállítással vissza lehet váltani.

## Miért így
A webes app 2026 őszén költözött az OpenAI-ra a minőség és ár miatt; a hangot és a képet az OpenAI modellek nem (vagy még
nem mérten) tudják, ezért azok a Google-nál maradtak. Az árak az OpenAI-nál akciósak, és csak 2026-11-21-ig garantáltak —
utána újra kell számolni.

2026-12-14: a mérés szerint (mezo-r36n9.451) egy felhasználó havi AI-költségének kétharmada háttérmunka volt az okos
modellen, egy chatkérdés pedig átlagosan 6,5 cent, akkor is, ha csak egy tojást rögzített. A tulajdonos célja
felhasználónként havi 20 dollár körül; ezért a háttérmunkák (a hipotéziseken kívül) az olcsó modellre kerültek, az
egyszerű chatkérések gyors utat kapnak. Az élő próbán 20-ból 20 egyszerű kérés ment gyors úton, 10-ből 0 mélyebb.

2026-12-14 később: egy funkciónkénti mérés (mezo-r36n9.466) négy kitalált felhasználón megmutatta, hogy az OpenAI újabb
generációja (6 Luna, 6.1 Terra, 6.2 Sol) szinte mindenhol legalább olyan jó, és olcsóbb. A tulajdonos vak párokban
mindegyik választ jónak látta, ezért minden funkció átállt (mezo-r36n9.479); a havi AI-költség kb. 40%-kal kisebb.
A napi kártyák, a heti áttekintés, az emlékkönyv és a profil az olcsó modellen gyengék voltak, ezért ezek a 6.1 Terrát
kapják; a hipotézisek a 6.2 Solt, amely futásonként még olcsóbb is, mint a régi okos modell. Az ételfotót csak
működésre próbáltuk ki, minőségre nem.

**2026-12-16: átállás Claude-ra (mezo-r36n9.488).** A tulajdonosnak 100 dollár Claude-kreditje van, amely december 30-án
lejár, ezért Boop azt használja. Ez **nem minőségi döntés** volt.

*Mit mutatott a mérés?* Öt modell ugyanazt a 92 feladatot kapta, kitalált felhasználókkal:

| | OpenAI 6 Luna | OpenAI 6.1 Terra | Claude Haiku | Claude Sonnet | Claude Opus |
|---|---|---|---|---|---|
| Használható válasz (92-ből) | 92 | 89 | 92 | 90 | 92 |
| A 92 feladat ára | 0,11 $ | 0,68 $ | 0,20 $ | 2,47 $ | 6,17 $ |
| Jellemző idő | 4,1 mp | 9,3 mp | 8,5 mp | 5,9 mp | 10,5 mp |
| Ténypontosság, chat nélkül (1–5) | 4,3 | 4,9 | 2,3 | 2,2 | 1,5 |
| Magyar nyelv, chat nélkül (1–5) | 3,9 | 4,7 | 2,9 | 3,2 | 3,5 |

A Claude hosszabban ír, és gyakrabban tesz hozzá olyat, ami az adatokból nem következik. A pontokat óvatosan kell
olvasni: egyetlen apró, nem igazolt állítás is a legrosszabb pontot adja, a pontozó maga is OpenAI-modell volt, és Boop
utasításai az OpenAI modelljeire készültek. A chat első ténypontja nem volt megbízható,
mert a pontozó nem látta, mit kért le a modell az alkalmazásból; ezért a chatet újra megmértük.

*A mély chat újramérése (2026-12-17).* Ugyanaz a 20 kérdés, kitalált szereplőkkel, már jól látó pontozóval. A kért számokat
kézzel is ellenőriztük:

| | Luna | Terra | Haiku | Sonnet | Opus |
|---|---|---|---|---|---|
| Helyes a kért szám (20-ból) | 19 | 20 | 17 | 20 | 20 |
| Talált téves mellékmegjegyzés (válasz) | 0 | 0 | 5 | 8 | 5 |
| Ténypont a pontozótól (1–5) | 4,8 | 4,8 | 2,7 | 2,6 | 2,5 |
| Jellemző válaszhossz (karakter) | 236 | 328 | 717 | 1040 | 1173 |
| Jellemző idő | 20 mp | 23 mp | 13 mp | 16 mp | 19 mp |
| Havi ár napi 7–8 mély kérdéssel | 0,6 $ | 3,6 $ | 0,9 $ | 12,3 $ | 27,2 $ |

A Sonnet tehát jól válaszol a kérdésre, de háromszor olyan hosszan ír, mint a Terra, és a hozzátett megjegyzések között
akad téves. A pontozó szigorú, és néha maga is hibázik: 36 legrosszabb pontból 2 tévesnek bizonyult, 12 túl szigorúnak.

*A Claude hangolása a mély chatre (2026-12-18).* A chat utasítását az OpenAI modelljeire írtuk; a Claude ugyanazt szó
szerint követte, ezért írt hosszan és tett hozzá téves megjegyzéseket. A Claude ezért saját szabályokat kapott, amelyek
csak akkor élnek, ha ő válaszol; az OpenAI-ág betűre ugyanaz maradt. Három dolog változott: a saját adatra vonatkozó
kérdésnél előbb a kért számot mondja, kéretlen számot és biztosnak beállított okot nem tesz hozzá; az adatlekérést
előkészítő lépést az olcsó Claude-modell végzi, és megtanulta, hogy a mai, még nem teljes nap miatt eggyel több napot
kérjen; a válasz gondolkodási szintje magas maradt, mert a kevesebb rontott a pontosságon. Ugyanazon a 20 kérdésen,
egy körben pontozva:

| | Terra | Sonnet hangolva (két futás) | Haiku hangolva | Sonnet előtte |
|---|---|---|---|---|
| Ténypont (1–5) | 4,2 | 4,2 és 4,6 | 4,4 | 2,6 |
| Hasznosság (1–5) | 4,4 | 4,6 és 4,6 | 4,5 | 3,9 |
| Magyarosság (1–5) | 4,9 | 4,2 és 4,1 | 4,4 | 3,8 |
| Súlyos tévedés (20 válaszból) | 4 | 4 és 2 | 3 | 11 |
| Jellemző válaszhossz (karakter) | 413 | 446 és 461 | 324 | 1040 |
| Jellemző idő | 20 mp | 13 mp | 13 mp | 16 mp |
| Havi ár napi 7–8 mély kérdéssel | 3,8 $ | 4,5 $ | 0,8 $ | 12,3 $ |

A hangolt Sonnet a kért számot mind a 40 válaszban eltalálta; a megmaradt hibái túl határozott értelmezések a tanácsot
kérő kérdéseknél. A Terra négy súlyos tévedése mind abból jött, hogy a „négy hét” lekérésénél az első nap kimaradt; ezt
a pontozó csak azóta látja, hogy a Claude a helyes időszakot kéri le. Ami nem sikerült: a Claude magyarsága darabosabb a
Terráénál. A pontszámok csak egy körön belül hasonlíthatók össze, 0,3 alatti különbség zaj.

*Mennyibe kerül?* Napi 15 chatkérdéssel és 4 étkezéssel a mért funkciók becslése kb. 18 dollár havonta; ebből a mély chat
kb. 12. Az első élő éjszakán az összefüggés-keresés felhasználónként 0,15 dollár volt, kb. kétszer annyi, mint
előző nap az OpenAI-jal. Az átállás utáni első 20 órában 30 hívásból egy sem hibázott; mély chat, heti áttekintés,
emlékkönyv és profil addig még nem futott Claude-dal.

*A szakértői Tanács végső döntése.* 16 korábbi, valódi Tanácsot játszottunk újra a Sonnettel és az Opusszal, a profil
módosítása nélkül:

| | Sonnet | Opus |
|---|---|---|
| Egy Tanács ára | 0,06 $ | 0,12 $ |
| Havonta, napi egy döntéssel | kb. 1,8 $ | kb. 3,6 $ |
| Jellemző idő | 22 mp | 29 mp |
| Ismétléskor ugyanaz a döntés | 34-ből 32 | 34-ből 33 |
| Érzékeny, nem igazolt állítást elfogadott | 5-ből 0 | 5-ből 0 |

A két modell 87 javaslatból 79-nél ugyanúgy döntött. Azt, hogy a maradéknál melyiknek volt igaza, senki nem értékelte. Az Opus
rendezettebben dolgozik, de három régi állításnál gyengítésről írt, miközben a törlést hagyta jóvá. Élesben ilyen nem
történt, és 2026-12-17 óta nem is elég az „igen”: a végső döntésnek ki kell mondania, hogy töröl vagy csak gyengít. Ha ez
nem egyértelmű, az állítás változatlanul marad.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.companion.llm.provider` | Ki válaszol alapból: Google, OpenAI vagy Claude | Google (élesben: Claude) |
| `mezo.companion.llm.claude.chat-model` | Az olcsó Claude-modell | claude-haiku-5-5 |
| `mezo.companion.llm.claude.smart-model` | Az okos Claude-modell | claude-sonnet-5-5 |
| `mezo.companion.llm.claude.feature-models` | Funkciónkénti (vagy egy funkció egyetlen lépésére szóló) modellcsere | Opus: heti áttekintés, emlékkönyv, profil, Tanács végső döntése; Sonnet: hipotézisek; Haiku: a chat adatlekérését előkészítő lépés, napi kártyák; Haiku: a Szakértők többi lépése, előrejelzés, kihívás, heti javaslat |
| `mezo.companion.llm.claude.reasoning-effort` | Mennyit „gondolkodjon” a modell | olcsó: közepes, okos: magas, kilenc rövid lépésnél kevés |
| `mezo.companion.llm.claude.chat-style` | A chat hangjához fűzött, csak a Claude-ra érvényes válaszszabályok | adatkérdésnél: előbb a kért szám, kéretlen szám és biztosnak mondott ok nélkül |
| `mezo.companion.llm.claude.planner-style` | Az adatlekérést előkészítő lépés csak Claude-ra érvényes szabályai | N naphoz N+1 nap lekérése; tanácshoz a súlytrend is |
| `mezo.companion.llm.openai.*` | Az OpenAI modelljei és beállításai (tartalék, ha visszaváltunk) | gpt-6-luna / gpt-6.1-terra / gpt-6.2-sol |
| `mezo.companion.llm.gemini.chat-model` / `smart-model` | A Google modellek (tartalék, hang) | gemini-2.5-flash / gemini-2.5-pro |
| `mezo.companion.llm.per-call-kind.TRANSCRIBE` | Kivétel a hangra: melyik szolgáltató írja le | Google (a kép nem kivétel, az alap szolgáltatóé) |
| `mezo.companion.conversation.fast-path.enabled` | Egyszerű chatkérés gyors úton | be |
| `mezo.companion.llm.openai.prompt-cache.enabled` | Az állandó kérés-eleje gyorsítótárba jelölve | be |
| `mezo.companion.embedding.provider` | A beágyazás szolgáltatója | Google (élesben: OpenAI) |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `llm_log_history` | Minden hívásnál a kért és a ténylegesen használt modell, idő, tokenszám, költség |

## Mi jön még
- **December 30. előtt:** döntés arról, hogy a kredit lejárta után marad-e a Claude. Magától nem vált vissza.
- Döntés: minden Tanács-döntés az Opusé maradjon, vagy az egyszerűbbeket vigye a Sonnet.
- A mély chat, a heti áttekintés és az emlékkönyv élő minőségének és árának megnézése, amint futottak Claude-dal.

## Mi marad ki
Saját gépen futó modell az appban — nem tervezett.
