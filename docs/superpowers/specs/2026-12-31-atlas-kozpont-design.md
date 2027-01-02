# Atlas: the fifth tab becomes Atlas, sleep lives on Ma, the body lives in Napló — design

> bd `mezo-r36n9.612` · 2026-12-31 · stage: spec, waiting for the owner's OK ① · decision numbers `#TBD` until the merge
> Driver: `/design-taste` (the six layout rules), `docs/IZLES.md`, `.claude/skills/atepites/kanon.md`, `elso-valtozat.md`.

## 1. Intent

**The owner, 2026-12-31:** „szerintem a Test oldalt át kéne nevezni és az alvást le kéne venni onnan és a mit tud
rólad atlas menüpontot átvinni oda. lényegében egy Atlas hubot csinálni, ahol meg tudod nézni miket tud rólad az app,
milyen képet alkot rólad … és tudod testreszabni és állítani mik igazak mik nem rólad - tehát a mintákat, heti
tanulásokat stb. az alvásban meglévő funkciókat … át kéne vinni a Ma oldal alvás menüpontra és az lenne a fő alvás
részleg. a testadatok, súly át kéne hogy kerüljön a Napló oldalra - tehát a napló oldalt is újra kéne tervezni
eszerint. beszélük át mit gondolsz erről, hogy oldjuk meg hogy ne vesszenek el dolgok.”
On the patterns question he chose **„Minták polca is”**: a page where every answered observation can be seen and
its answer changed at any time; new ones keep arriving weekly.

**Why.** Today's Test tab is a mix (sleep, weight, body data, the ring's measurements), sleep has two homes (a card
and a page on Test, a score page on Ma), and what Atlas knows about him is hidden behind the account sheet and the
chat settings. After this work every tab has one job:

| Tab | Its one job |
|---|---|
| **Ma** | How you are today: what the ring and the watch measure (Alvás, Terhelés, Regeneráció, Egészség), and what to do |
| **Étel** · **Edzés** | unchanged |
| **Napló** | What you record about yourself: how you feel, what you write, what you take in, your weight and body data |
| **Atlas** (was Test) | What Atlas knows and thinks about you, and what you set right in it |

**Goals**
- G1 **Nothing is lost.** Every row of §6 has a new home and is ticked one by one before the last merge.
- G2 **One home per subject.** Sleep on Ma only; weight and body data on Napló only; what Atlas knows on Atlas only.
- G3 **The hub.** One place to see the picture Atlas has of him, the facts, the observations and the weekly review,
  and to change any answer at any time.
- G4 **Napló holds the body** as a group of its own without turning into a long scroll.

**Non-goals**
- No re-skin of a page that moves whole (Súly, Testadatok, Heti tanulás, A heted, the fact page): only its door moves.
- No new AI capability and no change to how new observations arrive (weekly, at most three, #212's rhythm stays).
- Szakértők stays on Ma; the conversations stay behind „Kérdezz Atlastól”.
- Hidden areas (Évad, Pénz, Levél, Kapacitás, the pulse page), the Watch and the widgets are not touched.

**Anti-goals** (a failure even if it works)
- An inbox, or a badge on the Atlas tab (#211: „no inbox, no badge”).
- A tab root that is one long list, or a hub that only stacks today's pages under each other.
- A Test tab that ships half empty, or the same card on two tabs, as a lasting state.
- A moved page that silently loses its past-day view, its empty state or a VoiceOver-only value.

## 2. Prior art

(researcher, 2026-12-31; five sources)

| Source | What it does | Adopted / rejected |
|---|---|---|
| ChatGPT memory, <https://help.openai.com/en/articles/8590148-memory-in-chatgpt> | A summary on top, per-item control, a „source” behind an answer, „don't mention this again” apart from delete | **Adopted:** the portrait on top, „honnan tudod” on every item, three separate answers (not true · don't use now · forget). **Rejected:** layers where deleting one leaves the other |
| WHOOP „My Memory”, <https://www.whoop.com/us/en/thelocker/my-memory-whoop/> (403, search excerpts only) | Seven groups, view / add / edit / remove, „was true then” kept as context | **Adopted:** facts he told and patterns Atlas inferred are separate sections; a resting fact is kept, not deleted (already so on the fact page) |
| Apple HIG, tab bars, <https://developer.apple.com/design/human-interface-guidelines/tab-bars> | Few tabs, a label says what is there, never hide a tab | Five tabs stay. HIG is silent on a tab named after the assistant; **our call:** the label is „Atlas” and the page's lead says at once what it is (§5.1), because the chat already has its own door on every page |
| Oura redesign, <https://techcrunch.com/2025/10/20/oura-launches-redesigned-app-and-cumulative-stress-feature> | Today = daily decisions, Vitals = sleep and heart at a glance, My Health = long term | **Adopted:** one home per subject by horizon; sleep history stays reachable from the sleep page (§5.5) |
| Apple Health redesign, <https://www.apple.com/newsroom/2026/12/the-redesigned-apple-health-app-is-now-available/> | The same subject at two depths (daily summary, deep analysis) | **Adopted:** the Ma ring and card are the glance, the pushed page is the depth |

Not found: a verified precedent for weight living in a journal, and any verified user reaction to a tab move. The
move table and the redirects of §6.5 are therefore our own method (the Porcelán rebuild's parity count).

## 3. Codebase terrain

(investigator + two row inventories, 2026-12-31; paths under `ios/Boop/` unless they start with `backend/`)

- **Tabs:** `Porcelan/PorcelanShell.swift` (tabs :202-224, pushed pages :234-275, chat screen names :285-305, one
  `navigationDestination` per tab stack :110). Two tab enums: `PCTab` (5) and `VKTab` (4). Titles in
  `BoopKit/Sources/BoopDesign/Porcelan/PCChrome.swift:16,25`. **Keep the raw value `test`** (stored tab, server key).
- **Test root:** `Porcelan/Test/PTestPage.swift`, `PTestParts.swift`; state and doors in `Test/TestPage.swift`
  (`TestTab` loads vitals, suly, testadatok, hosts the wizard and the Health-connect covers), data in `Test/TestData.swift`.
- **Sleep today:** `Porcelan/Test/PAlvasPage.swift`, `PAlvasDoors.swift`, `PAlvasNightSheet.swift`, opened as a room
  (`Nap/AlvasRoom.swift`). **The new page is not on main:** `feat/atlas-alvas-oldal` (`mezo-r36n9.595`, head
  11d9a86429 when read), `Porcelan/Alvas/PAlvasEjszakaPage.swift`, `PAlvasNight.swift`, `PAlvasElotte.swift`; it
  replaces `PScoreDetailPage(.alvas)` for Ma's Alvás ring and leaves the Test sleep page in place.
- **Score-page pattern** for a page under Ma: `Porcelan/Ma/PScoreDetailPage.swift` (`PCPage(tab: .ma)`, back ·
  wordmark · info, pushed with `open(.score(k))`, zoom source on the ring, no bar, no „+”).
- **Pages that move whole:** `Porcelan/Test/PTestWeightPage.swift` (+ `PSulyHetPage`), `Porcelan/Testadatok/**`,
  `Testadatok/HetiTanulasPage.swift`, `Porcelan/Tudas/**`, `Porcelan/AHeted/**`.
- **Pointers:** §6.5.
- **Work in flight on the same files** (all in progress on 2026-12-31): `.595` sleep page (`PorcelanShell`,
  `PAlvas*`, `PMaPage`, chat prefill, backend); `.610` landscape heads (`PCLandscape*`, the leads of `PEtelPage`,
  `PNaploPage`, `PEdzesView`, `PTestPage`); `.603` „mire való” lines (`PAbout`, `PCCalm`, `PTestPage`, `PTestParts`,
  `PNaploPage`). §8 orders the slices around them.
- **Traps:** the bedtime reminder is re-scheduled only by `MaiView` (`Nap/MaiView.swift:196-200`), which lives in the
  sleep room and the Edzés tab: once the Test sleep page is gone, a changed setting would wait for the Edzés tab
  (§7.4). Ma's Egészség card is drawn only today and only with a brief or an unread day (`PMaPage.swift:511`), so it
  cannot be the only door to a page yet (§5.4). The server keeps a closed list of screens the chat may open
  (`backend/.../chataction/service/OpenScreenActionHandler.java:~19-22`, §7.3).

## 4. Approaches

**How it rolls out**

| | Approach | Trade-off |
|---|---|---|
| **A (picked)** | **Slice by slice, each a coherent state.** Whole subjects move one at a time (the shelf, the hub as a page, Egészség, Alvás); the tab swap is the last, single merge | He gets results early; no dead code. The Test tab thins out for a few days, but each in-between state still reads as one thing (§8) |
| B | Everything dark behind a switch, flipped once at the end | One visible change, but a switch to keep true across nine parallel sessions, removed again four days after the old-look switch was (#328) |
| C | One long branch, merged at the end | Certain conflicts with `.595`, `.603`, `.610` on the tab roots; nothing ships until everything does |

**How the hub is built**

| | Approach | Trade-off |
|---|---|---|
| **Y (picked)** | **A short root: the portrait as the lead, then at most four groups, each a door to its own page** | Follows „a főnézet egy-két képernyő” and „felül a mai teendő, alatta ajtók” (`docs/IZLES.md`); the approved fact page moves one level down, unchanged inside |
| X | Today's „Mit tud rólam Atlas” page becomes the root, with two more doors in it | Cheapest, keeps the approved page as is, but the root is three carousels and two trays long before the new doors are counted |

The owner hands over the how; both picks are the session's calls and are his to overrule with the spec.

## 5. The new and the changed screens — content lists

The place of every piece: **Kiemelt** (the one lead) · **Elöl** (first one or two screens) · **Ajtó mögött** (its own
page, a sheet or an icon button) · **Elhagynám** (proposed drop: only a duplicate or filler, never a control). The
visible words below are working texts; the spike fixes them. Group names are for this document: a group is told
apart by its surface, icon and space, not by a grey heading (`design-taste` rules 2 and 6).

### 5.1 Atlas — the tab root (new)

Header: wordmark · bell · gear. **No calendar:** nothing on this tab changes with the day.

| Hely | Mi | Honnan jön | Mit csinál |
|---|---|---|---|
| **Kiemelt** | „Így ismerlek”: a kép, amit Atlas rólad alkot, Atlas saját hangján, a rajzolt tájban, kártya nélkül | „Mit tud rólam Atlas” teteje | olvasható; ha még nincs kép: „A képet rólad még most rakom össze.” |
| a kép alatt (csak ha szünetel) | „Szünetel a tanulás · …” + „Újra tanulhatsz”, a vezető rész részeként | ugyanott | visszakapcsolja a tanulást |
| Elöl (csak ha van) | „Igaz még?”: „N dolgot még csak egyszer hallottam. Nézzük át?” | ugyanott | megnyitja az átnézést |
| Elöl | **A heted** kártya: a hét állapota („N gyors kérdés vár” vagy „Lezártad a hetet”) | a Napló ajtaja | megnyitja A heted oldalt |
| Elöl | **Frissen tanultam**: lapozható sor az elmúlt két hét tényeivel | „Mit tud rólam Atlas” | kártya: a tény oldala (megerősítem · javítom · most ne használd · felejtsd el) |
| Elöl | két ajtó egymás mellett, csak a címükkel: **Amit tudok rólad** · **Amit észrevettem** | új | megnyitja a tények oldalát (5.2), illetve a megfigyelések polcát (5.3) |
| Elhagynám | a témánkénti számláló-pöttyök a kép alatt | „Mit tud rólam Atlas” | szám, amire senki nem lép; a tények oldalán minden témakártyán ott van |
| Megszűnik | a „Bezárom” gomb | „Mit tud rólam Atlas” | az oldal már nem felugró lap, hanem fül |

States: loading („Töltöm, amit tudok rólad”), empty („Még keveset tudok rólad” + its explanation), unreachable („Most
nem érem el, mit tudok rólad” + „Újra”), offline („Nincs kapcsolat: ezt láttam legutóbb. Most nem tudsz rajta
változtatni.”). The lead plus four groups („Igaz még?”, A heted, Frissen tanultam, the two doors), one of them conditional
(`elso-valtozat.md` §2 allows five). A door carries its name only (owner, 2026-12-22: „az ajtókártyákon elég a
cím”); the A heted card keeps its state because he acts on it.

### 5.2 Amit tudok rólad — the facts page (today's page, one level down)

Pushed from 5.1, back button in place of „Bezárom”. Unchanged inside: **Legtöbbet használom** · one card per topic ·
**Még nem kellett** · **Korábban** · **Akikről meséltél** · the switch **„Most ne tanulj”** with its sheet · the fact
deck with every field and action · the „Elfelejtettem.” / „Visszavonom” toast. The „Igaz még?” entry is on the root
only; the review it opens is unchanged. What left
it: the portrait and „Frissen tanultam” (both on 5.1), the count chips (dropped).

### 5.3 Amit észrevettem — the observations shelf (new)

Everything Atlas has noticed about him and what it does with it now, with an answer he can give or change at any
time. New ones still arrive only in „A heted”, at most three a week; one that is still waiting there is not on the
shelf.

| Hely | Mi | Mit csinál |
|---|---|---|
| **Kiemelt** | Atlas egy egész mondata arról, mire való az oldal és mit tehet itt; szám nincs benne | – |
| Elöl | **Ezekre építek**: amit Atlas most igaznak vesz, témánként egy kártyán (a téma neve és az első néhány sor), ahogy a tények oldalán. Amire Atlas magától jutott és még nem kérdezte meg, azon halk jel van | sor: a téma megfigyelései lapozhatóan, mindegyik a saját oldalával |
| Elöl | **Ezeket figyelem**: lapozható sor | kártya: a megfigyelés oldala |
| Elöl | **Nem rólad szól**: lapozható sor azokkal, amiket ő utasított el | ugyanaz; innen visszahozható |
| Ajtó mögött | **Amit elengedtem**: amit az adatai nem igazoltak, vagy amit Atlas régóta nem látott | saját oldal, ugyanilyen kártyákkal; innen is megválaszolható |
| Ajtó mögött | a megfigyelés oldala: a mondat róla, mire alapozza Atlas, és a három válasz (Igaz · Figyeljük · Nem rólam szól), a mostani állapot kijelölve | a válasz azonnal átáll, négy másodpercig visszavonható, ahogy A heted oldalon |
| Üres állapot | a leendő polc ikonja és címe, egy mondat arról, hogy hétfőn A heted hozza az elsőket | – |

**The group follows what Atlas does with the observation now, not who decided it** (`confirmed` · `monitoring` ·
`rejected`; `refuted` and `dormant` behind the door): the nightly engine confirms on its own too
(`PatternService.applyEngineConfirm`), and those are exactly what he must be able to see and overrule. Who confirmed
is in the pattern's events (`CONFIRM_SOURCE_USER` / `_ENGINE`); the list gains that field if it lacks it.

**The shelf is not small:** production holds 47 confirmed, 10 watched and 7 rejected observations (2026-12-31; also
22 refuted and 12 dormant, 47 still unanswered). So the confirmed ones are grouped by topic, in the skeleton the
facts page already uses (#291), and never run as one row of 47. A card carries one sentence about him and one
measure (the hits ring), per #346 and rule 5. The observation page is the one `mezo-r36n9.599` builds
(`PAHetedObservationPage`); here it opens for an answered item too. A heted keeps its two read-only rows („Ezekre
építek”, „Ezeket tesztelem tovább”) and gains one permanent door to the shelf, drawn even when both rows are empty.
Fact candidates („Jól tudom?”) are not on the shelf: an accepted one is a fact on 5.2, a rejected one is forgotten
for good, as today (§10 C7).

### 5.4 Ma · Egészség — a page under Ma (new)

Opened by Ma's **Egészség** card, which becomes a permanent door: drawn every day, on a past day too (today it only
shows with a brief or an unread day, and it switches to the Test tab). Built like the score pages.

| Hely | Mi | Honnan jön |
|---|---|---|
| **Kiemelt** | Egészségfigyelő: a kör („n / m érték rendben”), az egymondatos ítélet, és láthatóan, mi tér el | Test, Egészségfigyelő (az eltérő értékek ott csak felolvasva voltak meg) |
| Elöl | **Szív és légzés**: nyugalmi vagy éjszakai pulzus, HRV, légzésszám, véroxigén | Test |
| Elöl | **Erőnlét és hőmérséklet**: csuklóhőmérséklet, VO₂max | Test |
| Elöl (csak ha kell) | „Hét nap után látom, mi nálad a szokásos.” n / 7 · „Kapcsold össze” a kétlépéses összekötéssel | Test |
| Ajtó mögött | „i”: mihez hasonlít az Egészségfigyelő | Test (ott csak felolvasva volt meg) |

A past day shows the page as of that day, as the Test root does now. The card computes „today” by itself
(`PMaEgeszsegTile`): it has to take the picked day and that day's brief. Without a brief it shows its existing gap texts.

### 5.5 Ma · Alvás — what joins the new page

The page of `mezo-r36n9.595` is the one sleep page. It gains what only the Test side has:

| Hely | Mi | Honnan jön |
|---|---|---|
| Elöl | a **„Ma este”** rész kiegészül: a lefekvés célideje és az esti levezetés ideje, „Korai lefekvés · Ma pihenj többet”, ha a regeneráció kéri, a ma esti tipp, és a **„Lefekvés emlékeztető”** kapcsoló | Test · Alvás, „Mit tehetsz” |
| Elöl (csak ha kell) | az éjszakai pulzus száma akkor is, ha nincs hozzá görbe | Test · az éjszaka lapja |
| Ajtó mögött | **Előzmények** ikon a fejlécben: hétről hétre lapozható oldal, 12 hétig (heti átlag, a hét legjobbja, hány éjszakáról van adat, éjszakánként kártya) | Test · Alvás, „Heti átlag” |
| Ajtó mögött | a „Mély alvás” csempéről nyíló lap: ma a heti átlaghoz képest, heti átlag, a hét legjobbja, hétnapos oszlopok, **„Ami hatott rá”**, „Kérdezd Atlast, mitől alszol jobban” | Test · Alvás, „Mély alvás” |
| Ajtó mögött | az éjszakai pulzus oldala a pulzus soráról (ma rejtett terület, a kapu marad) | Test · Alvás |
| Változatlan út | alvás rögzítése, ha az éjszakáról már van adat: a „+” panel | Test, „Alvás rögzítése” |
| Elhagynám | a múlt éjszaka lépései („Elalvás”, „Az éjszaka”, „Ébredés”, „Most”) | az időpontok az éjszaka időtengelyén és a „Mikor alszol” ábrán ott vannak, a „Most” az óra |
| Elhagynám | az ébredő figura | az új oldalon az alvó figura áll |
| Elhagynám | a „szokásos sáv” a Test kártya 14 éjszakáján | az új 14 éjszakás ábrán a cél vonala van, a szokásos lefekvést a „Mikor alszol” mondja |
| Megszűnik | csengő és fogaskerék az Alvás oldalon | mint minden Ma alatti oldalon: egy lépéssel vissza, a Ma fejlécén |

### 5.6 Napló — redesigned around four groups

| Hely | Mi | Változás |
|---|---|---|
| **Kiemelt** | a nap négy bejelentkezése a fő gombbal, a pótlással és az új bejelentkezéssel; a kész pillanat részletei | nincs |
| Elöl | a napló mezője és a nap sorai; múlt napon az esti zárás; a napod átlagai lapozható sorban | nincs |
| Elöl | **Tested** (új csoport), két kártya: **Súly** (trend, heti tempó, görbe, „Még X kg a célig”, „Mérés rögzítése”) · **Testadatok és célok** (napi alap kalória, cél; a kártya saját, halk gombja „Kitöltöm lépésről lépésre”, csak ha hiányzik adat; az egyszeri emlékeztető) | a Testről jön, a kártyák változatlanok |
| Ajtó mögött | **Testösszetétel** (testzsír és izomtömeg, 90 nap) | a Súly oldalon: a „Testzsír” kártya és a „Testösszetétel” lap ma is mutatja mindkettőt |
| Elhagynám | a Test oldal vezető tömbje: a figura öt értékkel (Súly, Alvás, Testzsír, Pulzus, HRV) | mind az öt érték ott van a saját kártyáján vagy oldalán; a figura a Súly oldalon áll |
| Elöl | **Amit rögzítesz**: Víz, Koffein, Alkohol, Kiegészítők, Sport | nincs |
| Elöl | **Amit a nap hozott**: Lépés, Kardió, Kaja-pontszám, Stressz | nincs |
| Elköltözik | „A heted” ajtó | az Atlas oldalra (5.1) |

The Súly, Testadatok and Heti tanulás pages open from here exactly as they do from Test. The calendar marks a day
with a weigh-in as a day with an entry. On a past day the Súly card shows that day's values (Testadatok stays
live), as on Test. Napló keeps one primary button (the check-in); every button in Tested is quiet. If the spike
shows the page past two screens, „Amit a nap hozott” is the first candidate for a door of its own; he decides at
the look.

## 6. The move list

`#` = the row in the inventories of 2026-12-31. **New home** names the screen of §5. Every row is ticked with a still
or a VoiceOver read at the last slice (§11).

### 6.1 Test root (`Porcelan/Test/PTestPage.swift`, `PTestParts.swift`, `Test/TestPage.swift`, `Test/TestData.swift`)

| # | Today | New home |
|---|---|---|
| 1, 8, 9 | wordmark, bell with count, gear | shared header of every tab, Atlas included |
| 2–6 | „Ma” return, calendar button, month sheet, day cells with a **dot on weigh-in days** | Napló's and Ma's header (same sheet); the weigh-in dot joins Napló's entry marks. Not on Atlas |
| 7 | past day: hero, Egészségfigyelő, Alvás, Súly, metric groups as of that day | Napló · Tested as of that day; Ma · Egészség as of that day; a past night from today's Alvás page (last 14 by tap, older in Előzmények): Ma's rings do not open on a past day (`PMaPage.swift:352-356`) |
| 10 | body figure (by profile sex) | Elhagynám with the hero block (§5.6); the Súly page keeps its own figure |
| 11–12 | Súly: trend with direction mark; latest scale value (VoiceOver: when measured) | Napló · Súly card (rows 31–36 carry the same values and labels) |
| 13 | Alvás: last night, status | Ma · Alvás ring and page |
| 14 | Testzsír | the Súly page: „Testzsír” card and Testösszetétel sheet |
| 15–16 | Pulzus, HRV | Ma · Egészség · Szív és légzés (rows 50–51) |
| 17–22 | Egészségfigyelő: bones, head with „Rendben” / „Van, ami eltér”, dial n/m, headline, the 7-day wait line, the VoiceOver-only sentence and off values | Ma · Egészség lead; the off values and the sentence become visible (lead and „i”) |
| 24–26 | „Kapcsold össze” and the two-page connect flow | Ma · Egészség |
| 27–29 | Alvás card: score and status, last night, 14 night bars with the usual band | retired; Ma · Alvás page (score, the night, 14 nights). The usual band: §5.5 Elhagynám |
| 30 | „Alvás rögzítése” | the „+” panel; the Alvás page's empty state |
| 31–36 | Súly card: pace, trend, sparkline, „Még X kg a célig” / „Elérted a célt”, offline note, VoiceOver goal and latest weigh-in | Napló · Tested, unchanged |
| 37 | „Mérés rögzítése” | Napló · Tested, on the card |
| 38–42 | Testadatok card: goal pill, „N kcal a napi alapod”, empty line, base spark, VoiceOver source line and footnote | Napló · Tested, unchanged |
| 43–45 | „Kitöltöm lépésről lépésre” (wizard cover), the one-time nudge with „Beállítom” and „Most nem” | Napló · Tested; Napló's root hosts the wizard cover and the nudge rule |
| 46–48 | Testösszetétel: wait and empty lines, Testzsír · 90 nap, Izomtömeg · 90 nap | the Súly page: „Testzsír” card and Testösszetétel sheet (90-day fat and muscle); the wait and empty lines move there if the sheet lacks them |
| 49–53 | Szív és légzés: empty line, Nyugalmi / Éjszakai pulzus, HRV, Légzésszám, Véroxigén | Ma · Egészség |
| 54–56 | Erőnlét és hőmérséklet: empty line, Csuklóhőmérséklet, VO₂max | Ma · Egészség |

Row 23 is not a row: the Egészségfigyelő card has no info sheet today.

### 6.2 Test-side sleep (`PAlvasPage.swift`, `PAlvasDoors.swift`, `PAlvasNightSheet.swift`) against the new page (B rows)

| # | Today | New home |
|---|---|---|
| A1–A2 | back, info | present (B1) |
| A3–A5 | bell, gear, round „+” | one step back on Ma (§5.5) |
| A6 | waking figure | Elhagynám (sleeper figure, B2) |
| A7, A13, A14 | the night: length, times, the no-stages line | present (B2–B6) |
| A8 | „Mély alvás” card coloured against the week | the Mély alvás tile (B20) opens the deep sheet, which keeps the comparison |
| A9 | „Heti átlag” card → history | Előzmények icon → the history page (H rows) |
| A10 | score dial, headline, Atlas's sentence, chat | present (B10–B13) |
| A11 | pulse row and its door (area hidden today) | pulse line of the night card (B4), door under the same gate; the bare number when there is no curve |
| A12, A15, A16 | steps „Elalvás”, „Ébredés”, „Most” | Elhagynám (B5, B19 show the times) |
| A17–A19 | „Esti levezetés”, „Lefekvés” / „Korai lefekvés” + „Ma pihenj többet”, the tonight tip | „Ma este” (B12) gains them |
| A20 | „Lefekvés emlékeztető” switch, its permission flow and messages | „Ma este”; it stays on the Emlékeztetők page too, as today |
| N1, N3, N5, N6, N8, N9 | night sheet: length, bed and wake, hypnogram, legend, Atlas note, no-data text | present (B2–B7, B11, B18) |
| N2, N7 | „Mély” against the week average; 7-day deep bars | the deep sheet (below) |
| N4 | night pulse number | night card, also without a curve |
| D1–D7 | deep sheet: today with arrow, week average, best of the week, 7-day chart, „Ami hatott rá”, „Kérdezd Atlast, mitől alszol jobban” | carried over whole, opened from the Mély alvás tile |
| H1–H7 | history page: week pager (12 weeks), week average, best night, nights with data, night cards, empty week | carried over whole, opened from Előzmények |
| – | `PSleepSheet` (length, Lefekvés, Ébredés, „Milyen volt (1–10)”, which morning, notes, „Rögzítem”) | unchanged, from „+” and the empty state (B7) |

The new page still moves on its branch; the sleep slice re-reads it after it merges and re-checks this table.

### 6.3 Napló root (`Porcelan/Naplo/PNaploPage.swift`, `PNaploParts.swift`, `PNaploPastDay.swift`)

Rows 1–27 and 29–39 stay on Napló in the groups of §5.6, every one unchanged (header with credit counter, keyboard
bar, loading, the four beads, „Check-in”, „Pótlom”, „Új bejelentkezés”, the inline detail with „még a telefonon”
and „Az órád ekkor”, the journal field, „Másik napra”, the day's lines, „Hozzáírás”, the journal sheet, the save
messages, the past-day evening close and its quote, the averages carousel, Víz with „Két deci víz”, Koffein, Alkohol,
Kiegészítők (today only), Sport, the problem line, Lépés, Kardió, Kaja-pontszám, Stressz). **Row 28, „A heted”
door, moves to Atlas (5.1)** with both of its state texts.

### 6.4 „Mit tud rólam Atlas” (`Porcelan/Tudas/**`)

| # | Today | New home |
|---|---|---|
| 1 | „Bezárom” | gone: a tab (5.1) and a pushed page with back (5.2) |
| 2–3 | lead „Így ismerlek”, the portrait note and its fallback | Atlas root, Kiemelt |
| 4 | count chips per topic and „· N ember” | Elhagynám (§5.1): the doors carry their names only, the topic cards on the facts page show the facts themselves |
| 5 | offline line | Atlas root and the facts page |
| 6 | pause strip + „Újra tanulhatsz” | Atlas root (and where it is today) |
| 7 | „Igaz még?” entry | Atlas root |
| 8 | „Frissen tanultam” | Atlas root |
| 9–13 | „Legtöbbet használom”, topic cards, „Még nem kellett”, „Korábban”, „Akikről meséltél” | facts page (5.2) |
| 14 | „Most ne tanulj” switch and the pause sheet | facts page (5.2) |
| 15–17 | empty, failed, loading | Atlas root; the facts page keeps its own |
| 18 | „Elfelejtettem.” + „Visszavonom” | wherever a fact was forgotten |
| – | review, fact deck, edit sheet (every field, label and action) | unchanged |

### 6.5 Doors and pointers

| Pointer today | After |
|---|---|
| Account sheet row „Mit tud rólam Atlas” (`Porcelan/Keret/PAccountSheet.swift:25-28`) | removed (the owner: „a menüpontot átvinni oda”) |
| Chat settings row (`Porcelan/Chat/PChatSettingsSheet.swift:17-20`) | stays, selects the Atlas tab; the `TudasScreen` cover retires |
| Ma Monday card → A heted (`Porcelan/Ma/PMaPage.swift:411`); screen name `a_heted` | unchanged |
| Napló door → A heted (`PNaploPage.swift:234`) | Atlas root card |
| Heti tanulás from Testadatok, the Ma card (`PMaPage.swift:415`) and A heted | unchanged |
| Ma · Egészség card `onTab(.test)`, hint „Megnyitja a Test oldalt” (`PMaPage.swift:523-526`) | pushes the Egészség page; the hint names it |
| Ma · Alvás ring | the new page (`.595`) |
| Tabs: `TestTab(onSleep, onWeight, onTestadatok)` (`PorcelanShell.swift:202-224`) | the fifth tab hosts the Atlas root; Napló hosts `onWeight` and `onTestadatok` |
| `shellPlace`: `.room(.alvas / .suly, over: .test)` (`Shell/HiddenAreas.swift:81`) | sleep → the Alvás page on Ma; weight → over Napló |
| Habit rooms: sleep habit → `.alvas`, weight habit → `.suly` (`Szokasok/SzokasokKit.swift:19-26`) | sleep → the Alvás page; weight unchanged |
| Évad plan rows and goal card (`Evad/EvadTerv.swift:10-11,105`; area hidden) | sleep → the Alvás page; weight unchanged |
| Notification `csengo:suly`; bell to-do „Megnyitom a súlyt” (`Csengo/CsengoModel.swift:54`); Ma first step „mérleg” (`PMaPage.swift:611`) | unchanged target, pushed over the current tab |
| Chat card art and symbol (`BoopChat/ChatActionCard.swift:131-143`, `Porcelan/Chat/PChatCards.swift:126-138`) | entries for `atlas` and `egeszseg`; `test` kept for cards already in the history |
| Server screen list `ma, naplo, edzes, sajat_edzes, test, etel, alvas, suly, testadatok, a_heted` | §7.3 |
| Debug hooks `-previewRoom alvas/suly`, `-testOpen sleep/weight`, `-ptab test` (`PorcelanShell.swift:383-412`, `Test/TestPage.swift:81-104`) | follow the new homes |
| Tests naming tabs or routes: `BoopKit/Tests/BoopDesignTests/VilagosKitTests.swift:14`, `BoopTests/HiddenAreasTests:22-24`, `PorcelanRoomRouteTests`, `EvadRoomTests:58`, `PHetiTanulasTests:11`, `BoopDestinationTests`, `TestTabTests` | updated in the slice that moves the thing |
| Widgets, URLs, the Watch | none point at these pages |

## 7. Behaviour details

1. **Past day.** The day picked in a header is app-wide. Napló · Tested and Ma · Egészség show the picked day exactly
   as the Test root does (`Test/TestData.swift:36-57`); the Testadatok card stays live. The Atlas tab ignores the day.
2. **Names and colours.** The fifth tab's label is „Atlas”, its mark the woven ring (#313); the page is neutral like
   „Mit tud rólam Atlas” (#274, #291). A moved page keeps the colours it has (Súly, Testadatok, Heti tanulás); their
   cards on Napló are clear glass with the mark in their own hue (`kanon.md` §2.3–2.4). The Egészség page's hue and
   landscape are a spike question. No visible string says „Test” for the tab any more; „Testadatok”, „Tested” stay words.
3. **Screens the chat may open.** The server offers `atlas` and `egeszseg` and stops offering `test`; `alvas` opens the
   Alvás page on Ma; the phone keeps mapping an old `test` card to Napló, where the body now lives. Contract, backend
   test and the phone's map change together (`OpenScreenActionHandler.java`, `PorcelanShell.swift:285-305`).
4. **The bedtime reminder is re-scheduled in a permanent place.** `BedtimeReminder.refresh` runs at app start and
   whenever the setting or the target changes, no longer only from `MaiView`. A test that fails first.
5. **Only „Igaz” is built on.** Changing a confirmed observation to „Nem rólam szól” or to „Figyeljük” retires the
   fact its confirmation created (`backend/.../companion/service/PatternService.java:157-171` leaves it today);
   changing it back to „Igaz” brings that fact back (`promoteIfFirst`, :272, returns early once `promotedFactId` is
   set, so today it would stay retired); rejecting a „changed” (drift) observation restores the fact it had
   superseded. Three tests that fail first: yes → no → yes, yes → watch, drift → no.
6. **VoiceOver.** The values that are only spoken today keep their labels at the new home: Test rows 12, 22, 27, 36,
   42; sleep rows A7, B4. A text dropped in §5 is dropped for VoiceOver too.
7. **Stores and covers.** Napló's root loads what `TestTab` loads (weight with the reload on a new weigh-in, vitals,
   body data) and presents the wizard cover; the Egészség page presents the Health-connect cover.
8. **Outside a cover.** The Atlas root and the facts page both open the fact deck and can forget a fact. The pending
   „forget” commits when the page disappears, the scene goes inactive or the toast ends (`PTudasPage.swift:34-60`);
   a tab switch must count as disappearing, on both. The fact deck is an in-page overlay: on a tab it must cover the
   bar, or become a cover. The „Igaz még?” review stays a full-screen cover.

## 8. Slices

Each is mergeable and leaves the app in one coherent state. Order follows what is free of other sessions' files.

| | Slice | Waits for | The app after it |
|---|---|---|---|
| S1 | **The shelf**: 5.3, one permanent door on A heted, §7.5 on the server | `.599` and `.606` merged (both edit `PAHetedPage`, the AHeted core, `companion.yml`) | answers can be changed from A heted |
| S2 | **The hub as a page**: 5.1 and 5.2, opened by today's two „Mit tud rólam Atlas” rows in place of the cover, with a back button and swipe-back until S5 gives it the tab header; the A heted card on it | S1 | the menu item opens the hub; Napló's door still there |
| S3 | **Ma · Egészség**: 5.4, the card a permanent door; the Egészségfigyelő, „Szív és légzés” and „Erőnlét és hőmérséklet” leave the Test root, Pulzus and HRV leave its hero | `.603`, `.610` merged or agreed with (`PTestPage`, `PTestParts`) | Test = sleep card, weight, body data |
| S4 | **Alvás**: 5.5, §7.4; the Test sleep card, page and room retire, Alvás leaves the hero; sleep pointers of §6.5 | `.595` merged | sleep lives on Ma only; Test = weight and body data |
| S5 | **The swap**, one merge: 5.6; the fifth tab becomes Atlas; the account row goes; A heted's door leaves Napló; §7.3; the old Test root and its hero block are deleted; docs | S2–S4 | the final map |

The look (OK ②) is one spike round for all five screens, with the plan (OK ③), before S1 is built.

## 9. Risks

- **Nine sessions are working, four of them on these files.** Slices wait as in §8; each fetches and rebases right
  before its merge (CLAUDE.md §Parallel sessions).
- **The new sleep page is not final.** §6.2 is re-checked against the merged page before S4 is built.
- **Napló grows.** Three new elements against one door leaving; the spike is judged on the iPhone 17 Pro Max (#361) at the
  largest text size first.
- **„Atlas” may read as the chat.** The lead says at once what the tab is; the chat keeps its bar on every page.
  If he reads it wrong at the spike, the label changes, nothing else.
- **A full shelf.** 47 confirmed observations today: the spike is judged with real-looking volume (about fifty,
  ten and seven), and with the empty and one-item states. How the „Atlas concluded this itself” mark reads is a
  spike question.
- **A rejected fact cannot be brought back from the app** (the server keeps a veto and no list). Out of scope here;
  filed as its own issue if he wants it.

## 10. Decisions

| | Question | State |
|---|---|---|
| O1 | The split: Test becomes the Atlas hub, sleep goes to Ma, weight and body data go to Napló | **the owner's request**, 2026-12-31 (§1) |
| O2 | How much the hub knows about observations | **„Minták polca is”** (owner, 2026-12-31) |
| C1 | The ring's measurements (Egészségfigyelő, heart and breathing, fitness and temperature) get a page under Ma | my call, named to him on 2026-12-31, not objected; his with this document |
| C2 | The tab is called „Atlas”, with the woven ring | my call |
| C3 | Szakértők and the conversations stay where they are | my call |
| C4 | The calorie „Heti tanulás” goes with the weight; „A heted” is what goes to Atlas | my call, named to him |
| C5 | A short root with doors (§4 Y), the approved fact page one level down | my call |
| C6 | Slice by slice (§4 A) | my call |
| C7 | An answer to a fact candidate stays final | my call (§9) |
| C8 | Moved pages keep their colours | my call |
| C9 | The account row goes, the chat-settings row stays as a jump | my call |
| C10 | The drops of §5 (count chips, the Test hero block, past-night steps, waking figure, usual band) | proposed; his at the look OK |
| C11 | Only „Igaz” is built on: „Figyeljük” and „Nem rólam szól” both stop Atlas using it as a fact (§7.5) | my call, named to him |
| C12 | The shelf shows what Atlas concluded by itself too, marked, because that is what he asked to see and overrule | my call, named to him |
| C13 | Testösszetétel is reached through the Súly page, not from Napló's front | my call |

**Earlier decisions this replaces:** #210 („bar unchanged”: the fifth tab is renamed) · #212 („no Minták page”: the
shelf; the weekly rhythm stays) · #215 (opens from the chat settings and the account sheet: now a tab) · #228 and
#233 (A heted's row on Napló: a card on Atlas) · #221 and #224 (the Test page and its head: retired) · #291 (one
page: now a root and a facts page, contents kept).

An independent reader checked this document before the owner saw it (2026-12-31) and found: a „yes” after a „no”
would have left the fact retired; the shelf's groups mixed up his answer with the engine's own confirmations; counts
on the door cards and a count sentence as the shelf's lead; six groups in front of the Atlas root; an overfull
Tested group with a second filled button; the forget and deck rules named for one page only; no back button for the
hub while it is still a pushed page; a shelf reachable only through rows that may be absent. All are resolved above.

**Left to the builder:** file and type names, whether the Atlas root reuses `PTudasPage` parts or wraps them, how the
shelf maps `refuted` and `dormant` into its three groups (every answered item appears exactly once), the route
case for the Egészség page, the fate of the `VKTab` enum.

## 11. Kész, ha…

- [ ] Every row of §6.1–6.5 is ticked with a still or a VoiceOver read at its new home; the count is reported per table
- [ ] No sleep, weight, body-data or „Mit tud rólam Atlas” element is left in two places; no visible „Test” tab
- [ ] The shelf lists every observation Atlas builds on, watches or was told no to exactly once, the let-go ones behind their door; changing an answer takes effect and can be undone for four seconds; §7.5 proven by its three tests that failed first
- [ ] Ma's Egészség card is drawn every day and opens the page, on a past day as of that day
- [ ] The bedtime reminder is re-scheduled after a change without opening the Edzés tab (§7.4, test first)
- [ ] The chat opens `atlas`, `egeszseg`, `alvas`, `suly`, `testadatok`, `a_heted`; an old `test` card still opens a page
- [ ] The approved spike's five screens: empty, loading, error and offline states, the iPhone 17 Pro Max (#361) at the largest text size, reduced motion, VoiceOver labels, swipe-back from every pushed page; no emoji, no „Mezo”
- [ ] `design-taste`: no súlyos problem in any cell of the matrix for the five screens
- [ ] `xcodebuild test` for BoopKit and Boop; backend focused ITs and `ArchitectureTest` with Testcontainers; `gen-codemap`; `lint-docs` 0 errors / 0 stale
- [ ] `docs/features/boop-ios.md`, the companion feature doc, the feature index, `docs/IZLES.md` („Így néz ki most az app”), the decisions log, a dated milestone entry
- [ ] Merged, deployed (backend), installed on the phone and walked through

## 12. „Így ismerlek” and the smarter experts (scope addition, 2027-01-02)

**The owner, 2027-01-02:** „volt egy olyan featurenk, hogy van több segéd AI, akik a saját domainjüket vizsgálják meg
rólad és éjszaka vitatkoznak stb. ezeket kéne valahogy felokosítani és az így ismerlek kártya oda kéne, hogy vigyen
hogy ezekről tudsz olvasni és ott tudod elolvasni a részletes így ismerlek részt, hogy mit gondol rólad az app.” Then,
to the three options: „új oldal és okosítás viszont fusson heti kétszer szerintem az izgibb. illetve azt akkor nézzük
már meg okosan, hogy a most meglévő AI featurekből és tudásból adjunk át mindent megfelelően”.

### 12.1 What is wrong today (production, 30 days, counts only; recon 2027-01-02)

- The council runs every night, but an expert is asked **only when one of its detectors fired**, and it gets only the
  fired sentences. The last ten nights were all „no journal entry”, mostly with „logging gap”; since 2026-12-14 only
  the discipline expert spoke nearly every night, the physician never wrote a claim. 20 active claims, 4 new in 45 days.
- The daily proposal reads observations, follow-ups, two stale claims and the expert's own claims. Its domain's real
  data, the standing context (goals, targets, season, block, protocol), the confirmed facts and people, recovery mode
  and skips, watch data, the pattern engine's results, its own predictions and experiments with their outcomes, and
  the reviews he already read **never reach it**. Only six proposals a night are judged, in expert order.
- The debate (`KonziliumCrossTalkRound`) is off since 2026-12-14 (`mezo-r36n9.486`, his OK): it had no reader.
- The phone reads `{claimId, expertKey, text}` only; no portrait of a dimension, no conference. The card's text is
  the facts portrait (`GET /api/companion/portrait`, 3–4 sentences from facts, no claims).
- A daily publish blanks the portrait of every changed dimension; only the weekly and monthly passes rewrite it.

### 12.2 Approaches

| | What | Cost |
|---|---|---|
| A | The page only, on today's content | none; most experts stay silent |
| **B (chosen)** | A deep review of every domain **twice a week**, fed from the one source of the day and the shared findings; a debate only on a real disagreement, readable; the page | about 12 USD a month (3 today) |
| C | Every expert every night on the best model | 30–40 USD a month; little new from one day to the next |

### 12.3 The page — content list (agreed 2027-01-02; look round 8)

| Place | What |
|---|---|
| Atlas root card „Így ismerlek” | count of opinions, one line on what is behind it, the seven experts' marks (lit = holds something), the red count of new; opens the page. No showcase sentence (round 5 rule) |
| *kiemelt* | The picture: one headline sentence, then 3–4 sentences that do not repeat the expert cards, read-only, on the page ground |
| *elöl* | „A szakértőim”: one equal card per expert, new on top, the one that holds nothing last: area name, one sentence, „n vélemény” |
| *elöl* | „Amin vitatkoztak”: the last debate on one card: the question, two voices, how it ended |
| *ajtó mögött* | An expert's page: its paragraph, then its opinions one card each with how sure it is; a card opens the opinion („Mire alapozom”, the three answers) |
| *ajtó mögött* | A debate's page: the ruling on top, who said what, earlier debates |
| stays on Szakértők | today's to-do, experiments, predictions. Its „Vélemények rólad” door now opens „Így ismerlek” (one place for opinions; the three answers live on the opinion page) |

Atlas speaks for the areas („Amit erről gondolok”, „Biztos vagyok benne”); a debate card carries its day and „Teljes
vita”; earlier debates only go back in time. The cards here are inset like the other inner pages of the hub (rounds 5–7).

**Round 9 (owner, 2027-01-02: „picit nekem gyengécske, amikor bemegyek egy szakértőhöz … valami vizuálisabb … gazdagabb
overall picture hogy mit látnak, akár ikonokkal … most igazából listák az egész. a hero része is lehetne picit
izgalmasabb, valami kép mint a főoldalon ami passzol a témához”):** existing art only, no new pictures.
- *Így ismerlek:* the lead stands in the aurora landscape with the character picture beside the title and the headline
  sentence; the picture is then told in marks: „Ami visz előre” (three raised, tinted icon tiles) and „Amire figyelek”
  (three quiet wells), two equal tiles a row, an odd last one the whole row; the paragraph is gone. Each expert's card
  carries the character picture of its area in its corner.
- *An expert's page:* its area's drawn landscape and character picture in the lead (gym, sleep, eating, yoga, measuring,
  goal, talking); its paragraph; „Mennyire ismerlek ezen a területen” as a ten-mark strip with one word (from the
  dimension's maturity); its own „Ami visz előre” / „Amire figyelek” tiles; its opinions with the dashed strip
  („9 / 10 alkalom”) instead of certainty words.
- *What this asks of the server (S6):* per expert 2–4 traits (a few words, carries / watch, an icon key from a fixed
  list the phone knows), and per claim the counts of supporting and contrary occasions it cites; the maturity is served.

**Round 10 (owner, 2027-01-02: „az ami visz előre és az amire figyelek kártyák tudnak kattinthatóak lenni és ha
rámegyünk akkor jöhetne róluk kimutatás hogy miért figyeljük, honnan jöttek adatok, mennyi jött, milyen számokban
láttunk eredményt akár pozitív akár negatív … legyen pls carousel mindkettő lapozható kártyákkal”):**
- Both groups are a row of cards to swipe (three or more; one or two fill the row; under each other at the largest
  text): icon, a few words, the dashed strip and „n / m alkalom”. On „Így ismerlek” one card from every area.
- A card opens **its breakdown**: the trait and one sentence why, in its area's landscape · „Hányszor láttam” (the
  strip, „16 alkalomból 15 ezt mutatta, 1 nem”) · „A számokban” (two numbers side by side in equal fields, each with
  its unit and what it is, never a repeat of the strip) · „Honnan tudom” (the kinds of data and how many of each, from
  the last four weeks) · „Amit ebből gondolok” (the opinions that rest on it).
- *What the app knows today:* occasions for and against and the reasoning exist for the pattern engine's
  observations; an expert's claim has evidence references but no counts, and traits do not exist. *The extension
  (inside S6, no extra AI cost):* a trait names the claims and the pattern it rests on and the fact ids it cites; the
  **server counts** the occasions for and against and the sources by kind from those ids, and takes the two numbers
  from the backing pattern or experiment (with / without averages); a trait with no such pair shows no „A számokban”.
  The model never writes a number.

Empty: „A szakértőim még nem írtak rólad” + when the next review comes; an expert with nothing says so on its card
and page; no debate → no group. Names are the areas in his words (`PSzk.area`); never „Szomnológus” in front.

### 12.4 The deep review (server)

- **When:** Wednesday and Sunday evening in the council's slot, **instead of** that day's daily council (one publisher
  at a time). These are the days the credit gate already gives PLUS accounts a council; PRO keeps the daily one on the
  other five days. Conference kind `REVIEW`.
- **Who:** all seven experts, signal or not, each on its own domain. The learning pause and the sensitive-claim rules
  hold as today.
- **What each reads — through the one source, no new context builder** (`mezo-r36n9.585`): a new `AiFeature`
  constant with a reviewer profile, rendered by `ContextSnapshotAssembler`, narrowed per expert by a new
  expert → kinds table (`ExpertDomain`; a test holds every `FactType` and `StandingType` to at least one expert or to
  a written exclusion, so a new kind of data cannot be forgotten). Three blocks:
  1. *the facts of its domain*, 28 days, with ids: the only thing a claim may cite;
  2. *what he said about himself*: confirmed facts and people of its categories (self-report, citable as such);
  3. *what we already know — background, never evidence*: confirmed, refuted and watched patterns, effects, flags, its
     own predictions and experiments with outcomes and his ratings, the day and week reviews he read, the other
     experts' active non-sensitive claims.
- **Rules in the prompt:** what he did not log is unknown, never a finding about him (`mezo-r36n9.574`); a claim's
  confidence may rise only on a cited fact newer than its last movement; at most three proposals, and „nothing new”
  is a valid answer.
- **Models:** review and debate turns on the middle model, the ruling and the picture on the most capable one, the
  dimension portraits stay on the cheap one (measured 4.53). The skeptic (measured 2.00) keeps its veto on evidence
  but **never decides whether there is a debate**.
- **Debate only on real disagreement:** after the reviews one call pairs statements of different experts that
  contradict each other or pull the same decision opposite ways, across dimensions. At most two debates a review;
  each: one turn and one reply per side, a third voice only when its domain is named, then the chair's ruling as one
  plain sentence, or „not decided yet” with a follow-up. Stored in the existing deliberation envelope plus `question`
  and `outcomeText`. The daily council's cross-talk stays off.
- **Portraits:** the review rewrites each dimension's portrait and the whole picture (headline + 3–4 sentences, from
  all active claims and the confirmed facts). A daily publish no longer blanks a portrait; it stays until rewritten.
- **Ceiling:** the review's own spend is summed per month from the call log; above 15 USD the next review is skipped
  and logged. Estimate: about 1.1 USD a review, nine a month.

### 12.5 The phone's read

`GET /api/character/ismerlek`: the picture; per shown expert its key, its one sentence, its portrait, its non-sensitive
active claims (id, text, certainty 1–3 from confidence, evidence lines, changed-at); the last ten debates (id,
question, day, turns, outcome, open or closed). „Új” is the phone's own mark per item since he last opened the page
(`NewMarkStore`). Claim feedback keeps today's endpoint.

### 12.6 Kész, ha… (this addition)

- Two reviews ran in production (one Wednesday, one Sunday): every expert was asked, each prompt holds the three
  blocks (PromptCaptureIT), a claim cites only ids of block 1 or 2, the month's spend is under the ceiling.
- A constructed disagreement produces one debate with a ruling; none produces none.
- No portrait is blank after a daily publish.
- The page, an expert's page, a debate's page and an opinion match the approved stills; empty, loading, error and
  offline states; the largest text size; VoiceOver labels; swipe-back from each; parity of the old „Vélemények
  rólad” deck (three answers, the undo).
- ArchUnit, the Testcontainers suite, CODEMAP, lint-docs; `docs/features/character.md`, `lifelog.md`, `boop-ios.md`.

