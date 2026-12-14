---
cim: Melyik AI mire
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [S3, B0, B3, B8]
osszefoglalo: Az app két szolgáltatót használ — az OpenAI ír és gondolkodik, a Google Gemini hallja a hangot és látja a fotókat — és minden feladat a hozzá illő, olcsó vagy okos modellt kapja.
---

## Mit csinál
| Feladat | Ki csinálja (élesben) | Szint |
|---|---|---|
| Chat, mélyebb kérdés (miért, hogyan, tanács, több nap értelmezése): a „mit kell elővenni?” gondolkodás és a válasz | OpenAI, okos modell (6.1 Terra) | okos |
| Chat, egyszerű kérés (rögzítés, egy dolog létrehozása, rövid kérdés a saját adatról, köszönés) | OpenAI, olcsó modell (6 Luna), kevés gondolkodással | olcsó |
| A chat előszűrője: egyszerű vagy mélyebb a kérés? | OpenAI, olcsó modell | olcsó |
| Reggeli összefoglaló szövege, egymondatos sorok, étkezés-értékelés, napi üzenetek (a Ma oldal értékelései, az ételtipp és a napzáró 2026-12-14 óta kevés gondolkodással: kb. háromszor hamarabb kész) | OpenAI, olcsó modell | olcsó |
| Háttérmunkák, írás-igényesek: napi kártyák, heti áttekintés, emlékkönyv, rólad szóló profil | OpenAI, okos modell (6.1 Terra) | okos |
| Háttérmunkák, rövidek: előrejelzés, kihívás, Boop karakterének frissítése, tények összefésülése (ez kevés gondolkodással) | OpenAI, olcsó modell (6 Luna) | olcsó |
| Hipotézisek és a Szkeptikus | OpenAI, erős modell (6.2 Sol) | erős |
| Hang leírása szöveggé (hangnapló, chat-mikrofon szerver oldali tartaléka) | Google Gemini | hang |
| Fotók (étkezésfotó, címkefotó, alvás-képernyőkép) | OpenAI, olcsó modell (6 Luna) | kép |
| Emlékek beágyazása (keresési lenyomat) | OpenAI kis beágyazó modell (B0 óta) | beágyazás |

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
- **Gyorsítótár (2026-12-14):** a kérés elejének állandó része (Boop utasításai) külön jelölve megy az OpenAI-nak, így
  a második kérdéstől a tizedébe kerül.
- Minden szöveg magyarul készül; angol fiókhoz egy angol nyelvi utasítás kerül a végére.
- A Google-modell tartalékként is megmaradt a chathez.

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

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.companion.llm.provider` | Ki válaszol alapból: Google vagy OpenAI | Google (élesben: OpenAI) |
| `mezo.companion.llm.openai.chat-model` | Az olcsó OpenAI modell | gpt-6-luna |
| `mezo.companion.llm.openai.smart-model` | Az okos OpenAI modell | gpt-6.1-terra |
| `mezo.companion.llm.openai.reasoning-effort.smart` | Mennyit „gondolkodjon” az okos modell | magas |
| `mezo.companion.llm.openai.reasoning-effort.features` | Funkciónként (vagy egy funkció egyetlen lépésére) kevesebb gondolkodás | kevés: étkezésfotó-felismerés (semmi), chat-előszűrő, tények összefésülése, Ma értékelések, ételtipp, napzáró, Szakértők javaslatai és havi összegzése, chat továbbkérdezés és tanácskozás-jelölés |
| `mezo.companion.llm.gemini.chat-model` / `smart-model` | A Google modellek (tartalék, hang, kép) | gemini-2.5-flash / gemini-2.5-pro |
| `mezo.companion.llm.per-call-kind.TRANSCRIBE` / `VISION` | Hang és kép kivétel: melyik szolgáltató | Google / Google |
| `mezo.companion.llm.openai.feature-models` | Funkciónkénti modellcsere | 4 írás-igényes háttérmunka → 6.1 Terra, 6 rövid → 6 Luna, hipotézisek → 6.2 Sol |
| `mezo.companion.conversation.fast-path.enabled` | Egyszerű chatkérés gyors úton | be |
| `mezo.companion.llm.openai.prompt-cache.enabled` | Az állandó kérés-eleje gyorsítótárba jelölve | be |
| `mezo.companion.embedding.provider` | A beágyazás szolgáltatója | Google (élesben: OpenAI) |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `llm_log_history` | Minden hívásnál a kért és a ténylegesen használt modell, idő, tokenszám, költség |

## Mi jön még
Az árak újraszámolása 2026-11-21 után (akciós árak vége). A háromnapos élő mérés a gyorsítás után (célok: mélyebb kérdés
legfeljebb 4,5 cent, gyors kérés legfeljebb 1 cent, háttérmunka legfeljebb 0,20 dollár naponta).

## Mi marad ki
Saját gépen futó modell az appban — nem tervezett.
