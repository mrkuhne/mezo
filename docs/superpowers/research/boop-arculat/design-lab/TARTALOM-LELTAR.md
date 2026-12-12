# Content and interaction inventory of the four tabs (Ma · Napló · Edzés · Test)

> Recon report of 2026-12-12 (investigator sub-agent, read-only) for the Design Lab (mezo-r36n9.413): every block, field,
> fixture value, interaction and state of the shipped tabs in the DEBUG preview shell. All values are invented preview
> fixtures of the app, not personal data. The Lab prototypes must keep all of this content and add no metric.

## Shell
Source: `Boop/Shell/VilagosShell.swift`, `BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4-13`, `Boop/Capture/CaptureSheet.swift`, `Boop/Shell/HiddenAreas.swift`.

**Bottom bar.** It is the native iOS 26 tab bar (`TabView`, `.tabBarMinimizeBehavior(.onScrollDown)`), tinted `VK.ink`. Order and icons:

| Order | Label | SF Symbol |
|---|---|---|
| 1 | Ma | `sun.max.fill` |
| 2 | Napló | `book.closed.fill` |
| 3 | Edzés | `figure.run` |
| 4 | Test | `heart.fill` |
| 5 (separate circle on the right) | "Rögzítés" (the "+") | `plus` |

- **Folding.** Scrolling down folds the bar into one row: the active tab's icon, then "Kérdezd Boopot", then the "+". Scrolling up or tapping the icon reopens it.
- **"+" behaviour.** It is a separate tab role (`.prominent` on iOS 27, `.search` on iOS 26). Selecting it never switches tab; it opens the capture sheet.
- **Per-tab navigation stacks.** Each tab has its own stack. Rooms, score pages and the chat are pushed onto it, never presented. Pushed pages hide the bar and the accessory.
- **Bar floor.** Under the bar there is a fade to the ground colour plus a soft green→amber glow ellipse (`regen2` / `terheles2`).

**"Kérdezd Boopot" bar** (`AskBoopAccessory`):
- It is the tab bar's bottom accessory, a full-width row above the bar.
- Content: an orange `VKBoopDot` orb (26pt; 22pt when inline), the text "Kérdezd Boopot" (`.body`, ink2), a Spacer, and a `mic` icon (only when not folded).
- Accessibility: label "Kérdezd Boopot", hint "Megnyitja a beszélgetést Booppal".
- Tap pushes the Boop chat page (`BoopTabView`) onto the current tab's stack.
- It is hidden while any page is pushed on the visible tab.
- There is no text field in the bar; it is a button.

**"+" sheet** (`CaptureSheet`, opened via `openCapture`):
- It is a floating glass panel (radius 30) with no header. The meal group is labelled "Étkezés". The quick group is labelled "Gyors rögzítés".
- Both groups are 4-column grids of icon discs (50pt) with a caption.
- Étkezés chips, in order: **Fotó · Szöveg · Vonalkód · Recept · Kamra · Ital**. They open the meal composer at that entrance. Recept and Kamra are visible because `.meal` is never hidden.
- Gyors rögzítés doors, visible, in order:

| Title | Subtitle | Opens |
|---|---|---|
| Víz | "egy koppintás" | quick water sheet |
| Kiegészítők | "bevettem" | supplements sheet |
| Edzés indítása | "a mai terv szerint" | Edzés tab |
| Sport | "röpi, futás, bármi" | sport quick-log sheet |
| Súly | "mérés felvétele" | weight sheet |
| Check-in | "fél perc" | check-in cover |
| Napló | "egy sor, bármikor" | journal sheet |
| Alvás | "éjszaka kézzel" | manual sleep sheet |

- Hidden in code, so NOT shown: "Kiadás" ("készpénz") and "Emlékeztető" ("bármire"). Also hidden: the Pénz, Level, Évad, Energia, Forma and Kapacitás areas, the Emlékeztetők area and the Menü area.
- Sheet details are in `Boop/Capture/QuickSheets.swift` (not read in depth).

**Common top area per tab** (there is no shared header component; each tab builds its own `VKHeroPanel`):
- All four tabs start with a gradient hero panel (`VKHeroPanel(tone:)`) holding a `VKCalendarButton` at top-left. It is a 44pt glass circle with the `calendar` icon, accessibility label "Naptár" and hint "Nap választása". Tapping it opens `VKCalendarSheet` (medium/large detents).
- **Ma:**
  - The date title sits beside the calendar button (format "Dec. 12., Szombat", every word capitalised, `.title3` semibold).
  - A glass circle with `person.crop.circle` ("Fiók") sits at the top-right.
  - Then the three score dials.
- **Napló:**
  - Title "Napló" (`.title2` bold).
  - Date line under it, e.g. "december 12., szombat" (`.subheadline`, ink2).
  - Then the week strip.
  - No avatar button.
- **Edzés:**
  - Title "Ma" (or "Tegnap"/"Holnap"/weekday name).
  - Date line under it, e.g. "december 12., szombat".
  - A glass circle with `slider.horizontal.3` at the top-right, label "Mi van a termemben".
  - Then the week strip.
- **Test:**
  - Title "Test", date line, then the week strip.
  - No avatar button.

**Account sheet** (from Ma's avatar button):
- `VKSheetFrame(eyebrow: "Fiók", title: "A fiókod")` containing three blocks:
  - TudasEntryRow ("Mit tud rólam Boop").
  - AppearanceCard ("Kinézet": Sötét · Világos · Rendszer szerint).
  - EnAccountSection ("A fiókod", who is signed in, sign-out).
- Sign-out confirmation: "Kijelentkezel?" with buttons "Kijelentkezem" and "Mégse".

**Other shell facts:**
- Tab selection persists (`@SceneStorage("vtab")`). `-vtab ma|naplo|edzes|test` selects a tab.
- Page background is `VK.ground`.
- Dynamic Type is capped: bar accessory and hero buttons at `xxLarge`/`accessibility2`.

---
## Ma
Files: `Boop/Ma/MaPage.swift`, `MaSections.swift`, `MaScenes.swift`, `MaNapCarousel.swift`, `MaCards.swift`. Fixture source: `Boop/Connect/PreviewTransport.swift:1465-1530` (`morningBrief`).

### 1. Blocks top to bottom (today view, default preview)
Section order is decided by `maSections()`: [problem] → boop → tanulás (Heti tanulás / A heted) → A mai napod carousel → Szokások → Rutin (scene or card) → Szakértők → Idővonal.

**1. Hero panel** (`VKHeroPanel(.ma)`, `VKHeroPanel(.nodata)` when there is no brief)
- Header row: calendar button; date "Dec. 12., Szombat"; Fiók button.
- On a past day a glass capsule "Vissza a mai napra" appears under the date.
- Three score dials in a row (`MaDialScore` → `VKDialRing` 100pt), always in order Terhelés, Regeneráció, Alvás. Each has the name (`.subheadline` semibold) and a 2-line caption (`.caption`).
- Terhelés dial:
  - Value **34**; caption **"Mai cél 20–40 %"**. The target band 20–40 is drawn on the dial rim.
  - Over 100 % a bright bar appears at the dial end. Preview flag `-previewTerheles over` gives 112 with band 45–75.
  - Without a band: caption "Tanulom a célod".
- Regeneráció dial:
  - Value **74**; caption **"jó formában"** (the Forma metric's caption).
  - Learning state: the dial shows a learning look "9/14" and the caption reads "Még tanulja a szokásod".
- Alvás dial:
  - Value **78**; caption **"7 ó 12 p"** (sleep duration).
- No data: dial blank, caption "Nincs mai adat".
- Taps: each dial opens its `ScoreDetailPage` (pushed with a zoom transition). The hint reads "Megnyitja a … részleteit". Disabled on past days.

**2. Boop üzenete** (`MaBoopScene`, full-width edge-to-edge warm band, no card)
- `VKBoopFace` (64pt orange orb with face).
- Eyebrow "BOOP" (orange, tracked). Under it "ma 06:40" (the brief's generatedAt clock; on past days just the time).
- Headline in serif `.largeTitle`: **"Elég jó reggel"** (Forma headline; fallback "Boop üzenete").
- Body `.title3` (max 5 lines): **"Jó reggelt! Hét órát meghaladó alvás után nyugodt napnak nézel elébe. A nyugalmi pulzusod a megszokott alatt van. Ma vállak és hát edzés van, 17:30-kor."** (the three brief lines joined). Fallback text: "Még gyűjtöm a mai képet."
- Capsule "Beszéljük meg →" (orange).
- Quiet row beneath: **"Boop a tegnapodról"** with the subtitle (the preview) **"Jó nap volt."** and a chevron.
- Taps: the scene opens the Boop chat (push). The row opens the `NapErtekelesSheet` ("Boop a tegnapodról" sheet with the day review).
- Day-review fixture (`Boop/Napertekeles/NapErtekelesPreview.swift`):
  - Narrative 1: "Jó nap volt. Megvolt az edzés, és a tányér is rendben volt: a fehérje alig maradt el a céltól, a feldolgozatlan étel aránya a hét legjobbja."
  - Narrative 2: "Egy dolog lóg ki: két napja fél egy után fekszel, és ma reggel ezt az energiád is mutatta. Ma este ez a legjobb befektetés."
  - Chips: "Megvolt az edzés" (win), "Jó tányér" (win), "Késő lefekvés" (key).

**3. Heti tanulás** (`MaTanulasScene`, painted card radius 28, alvas→regen gradient, target icon; only when the Testadatok card exists and today)
- Eyebrow pill "HETI TANULÁS" plus a date-range pill of last week (`tdWeekRange`, e.g. "dec. 1 – dec. 7"; relative to today).
- Big figure **"−30" kcal** (`.system(54, bold, rounded)`).
- Headline **"Az alapod 30 kcal-lal csökkent"**.
- Row: struck-through **2213** → arrow → **2183 kcal**.
- Seven day dots "H K Sz Cs P Sz V", 4 lit green (usableDays = 4). Accessibility: "4 jó nap a hétből".
- Inset note with a question-mark icon: **"Kedden szokatlanul keveset írtál fel. Hiányos volt?"** (the excluded suspicious day is Tuesday, 980 kcal).
- Buttons: **"Megnézem →"** (white capsule) and **"Rendben"** (dismiss; hint "Elrejti a kártyát").
- Tap on the card or "Megnézem" opens the Heti tanulás page (`TestadatokRoot(.het)`).
- "A heted" alternative: if `AHetedStore.cardOpen` the card is `AHetedMaScene` instead (opens the "A heted" page). It is not shown by default (AMBIGUOUS: depends on the store state; `-previewAHeted card|page|reward|empty|offline|naplo` forces it).

**4. "A mai napod"** (`VKSectionTitle` + `VKSceneCarousel`, 3 slides, 300pt tall, page dots; on past days only Kaja + Sport)
- **Slide Kaja** (pink/protein sky, glossy plate image `kaja-meal-main`):
  - Pills "KAJA" and **"74 pont"** (the Kaja score).
  - Big **"0"** with "/ 2 400 kcal" (brief `kcalSoFar` 0, `kcalTarget` 2400).
  - Three macro columns: protein, carbs, fat, each `VKMacroChip` + thin bar. Preview shows **0 g / 0 g / 0 g**. Bars are fractions of protein target 150, carbs 50 % of kcal/4, fat 30 % of kcal/9.
  - NOTE: a fixture inconsistency is visible on the screenshot: score 74 pill next to 0 kcal.
  - Tap opens the Kaja page (zoom, `KajaRoot`).
- **Slide Sport** (orange; `kaja-edzes-dumbbell` image):
  - Pill "SPORT" and a time pill **"17:30"**.
  - Serif title **"Vállak és hát"**.
  - Detail "4 gyakorlat · kb. 60 perc".
  - White capsule **"Indítás"** (today, not done). If done: green "Kész" with a check.
  - Steps: **"3 240 lépés"** with a 22-tick bar `VKTickBar` (goal 10 000).
  - With no session it shows the first sport item, or "Ma pihenőnap".
  - Tap switches to the Edzés tab.
- **Slide Egészség** (green→purple; today only):
  - Pill "EGÉSZSÉG".
  - `VKDialRing` 130pt, word "normál", value text e.g. **"9/9"**.
  - Headline from `bodySummaryText` (e.g. "Minden a megszokott tartományban") and the sub **"9 mért érték, mind a szokásos sávodban"** (or "N / M érték a szokásos sávodban"). The actual headline/sub strings come from Test logic (code-derived; matches the Test summary card).
  - Gap states: "Betöltöm…" / "Az Egészség adataidat olvasom."; "Nem látom az Egészség adataidat" / "Ha az óra és az Egészség app adatot ad, itt látod."; "Az éjszakáról még nincs mérés" / "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."; "Még tanulom a szokásodat" / "N/7 nap — egy hét után látom, mi a szokásos." (N from the data; the 7 is `vitalsDaysNeeded`).
  - Tap switches to the Test tab.

**5. Szokások** (painted card; today only)
- Chip "Szokások" + chevron. Two chains side by side, each with a `SzRing` (done/total) and a streak:
  - **Reggeli lánc 3/5** (preview marks wake, water, weigh done), **12 nap** streak with week dots (one forgiven day).
  - **Esti lánc 0/3**, **4 nap**.
- A "Most jön" row below (not on the first screenshot, scrolled off) shows the next habit of the leading chain, with title, anchor copy/source line and a pill: **"Megvan"** (manual habit) or **"Rögzítem"** (derived).
- Perfect state: "Ünneplésül: …". Waiting state: "Minden megvan, amit most tehetsz" / "A többi este dől el, vagy holnap reggel az alvásodból."
- Offline mini-tag "nincs net".
- Card tap opens Szokások room. Empty state: "Építsd fel a reggeli láncod" / "3 pici lépés, egymásra fűzve. Kb. 3 perc."
- Unfinished state: "Fejezd be a láncaid" / button "Befejezem".
- Habit titles in the fixture (`Boop/Szokasok/SzokasokPreview.swift:21-45`):
  - Reggeli: "Ébredés időben", "Pohár víz", "Mérlegelés", "Fehérjés reggeli", "5 perc fény".
  - Esti: "Koffein-határ 14:00", "Képernyő le", "Lefekvés időben".
  - Streaks 12 (best 19) and 4 (best 9).

**6. Rutin scene** (`MaRutinScene`, green painted card; today, when `RutinFeature.enabled` and a season exists)
- Chips "Rutin" and **"7. hét / 12"** + chevron.
- Serif title **"Őszi fogyás"**.
- Week road: 12 capsules (6 done filled, current glowing, rest track).
- Weight block: **"84,1" "kg"** and the right-aligned label **"cél 82,0 kg"**. A spark line draws the 56-day trend solid, the projection dashed, and the target level dotted.
- Three figures with icons:
  - **"2 440"** — "kcal edzésnapon"
  - **"8 ó 6 p"** — "alvás · 22:09"
  - **"4×"** — "edzés a héten"
- Tap opens the Rutin page. (Rutin figures come from `Boop/Evad/EvadPreview.swift`: weight 84.1, target 82, `kgPerWeek` 0.4, gym days [0,2,4,5].)
- Without a running Rutin: a `RutinMaCard` (states planned/active/others) starts the Rutin wizard.

**7. Szakértők** (painted card in the leading expert's mesh sky; today only)
- Chips "Szakértők" + expert name chip "Táplálkozó" + chevron.
- Label **"A Táplálkozód szerint"**; big serif quote **"„A hét közepén rendre kevesebb fehérjét eszel.”"** (preview default state `confirm`).
- Row of 7 expert orbs (the council).
- Button **"Válaszolok"** (answer the claim). "+N további ma" link when more cards exist.
- Taps: chip/arrow opens the Szakértők page (full-screen cover). The headline or "+N további ma" opens the sheet "Ma a szakértőktől" (carousel of cards, "Kész" button).
- Preview opinions (`Boop/Szakertok/SzakertokPreview.swift`):
  - taplalkozo: "A hét közepén rendre kevesebb fehérjét eszel."
  - edzo: "A hét második felében erősebb vagy, mint hétfőn."
  - szomnologus: "Hétvégén átlag másfél órával később fekszel le."
  - pszichologus: "Edzés utáni estéken nyugodtabbnak írod magad."
  - doki: "A pulzusod a nehéz hetek után két napig magasabb marad."
  - drill: "A reggeli naplót a hét végén szoktad kihagyni."
  - antropologus: "A barátokkal töltött esték után jobb kedvvel kelsz."

**8. Idővonal** (`VKSectionTitle("Idővonal")` + `VKGlassCard` of `VKTimelineItem`s; no hour grid)
Entries in clock order, sleep first (`dayTimeline`):

| Time | Kind | Title | Detail | State |
|---|---|---|---|---|
| 23:05 | sleep | Alvás | "7 ó 12 p · ébredés 06:17" | done, score ring **78** |
| 08:00 | checkin | Reggeli check-in | "Még hátravan" | planned |
| 08:00 | meal | Zabkása gyümölccsel | "420 kcal · 22 g fehérje" | planned (not logged) |
| 12:30 | meal | Csirkés rizs | "650 kcal · 48 g fehérje" | planned |
| 13:00 | checkin | Déli check-in | "Még hátravan" | planned |
| 17:30 | workout | Vállak és hát | "60 perc · 4 gyakorlat" | planned |
| 19:30 | meal | Lazac salátával | "450 kcal · 38 g fehérje" | planned |
| 21:30 | checkin | Esti zárás | "Még hátravan" | planned |
| 22:30 | bedtime | Lefekvés | "Ma este ekkorra ágyban" | planned |

- Meal items carry macro chips (kcal + protein, `VKMacro`).
- Empty: "Ma még nem történt semmi."
- Not tappable.
- Kind tints: sleep/bedtime = alvas2, checkin = regen, meal = carbs, workout/sport = terheles.

### 2. Pickers / segmented controls
None segmented. The date picker is the calendar button (sheet, medium/large; shows the last 14 days with `latest` = today).
- Pick a past day: hero + Boop scene + "A mai napod" (Kaja, Sport only) + Idővonal for that day. The Heti tanulás, Szokások, Rutin and Szakértők blocks are hidden.
- Picking today returns to the live brief.
- Past-day failure note: "Ezt a napot most nem érem el."
- Flag: `-maCalendar YES` opens the calendar. `-maScroll mid|bottom` scrolls. Scroll ids are "scene", "mid", "szakertok", "szokasok", "heted", "rutin", "bottom".

### 3. States
- **Loading** (no brief yet): `MaPlaceholderCards`, three blank `VKCard` 96pt tall; VoiceOver "A nap betöltése folyamatban". The hero uses the `.nodata` tone with three "Nincs mai adat" dials.
- **Empty states** (`napCopy`, `Boop/Nap/NapView.swift:307-332`), shown in a card with title / sentence / optional button:
  - notConnected: "Még üres a napod" / "Kösd össze az Egészséget és a naptárat, és holnap reggeltől én viszem a napodat." [Összekötöm]
  - syncing: "Olvasom az elmúlt 60 napot" / "Pár perc, közben használhatod a telefont."
  - syncFailed: "Nem sikerült frissíteni" / "Az utolsó frissítés közben hibát kaptam. Amit eddig behúztam, megvan; próbáljuk újra." [Újra próbálom]
  - learning: "Még tanulom a ritmusod" / "N éjszakát látok, 14 kell, hogy pontos legyek. Addig is mutatom, amit már tudok, de pontszámot még nem adok."
  - noCalendar: "Már csak a naptárad hiányzik" / "Az alvásodat és a mozgásodat látom. A naptár nélkül nem tudom, mi fér bele a napodba."
  - offline: "Most nem érem el az adataidat" / "Amit ma rögzítettél, megvan. Amint visszajön a net, frissítem a reggeledet." [Újra próbálom]
  - ready: "Holnap reggel jön az első üzenetem" / "Minden adatod megvan. Reggel elmondom, hogyan aludtál és mire lesz erőd."
- **Problem card** (`wifi.exclamationmark` icon + note + "Újra" button):
  - with a brief: "Nem frissült — nincs net." or "Nem frissült."
  - without a brief: "Nincs net — amint visszajön, betöltöm a napot." or "Most nem érem Boopot."
- **Learning** (`-previewLearning YES`): the brief state is "learning" with 9 nights known. The Regeneráció dial is blank/"9/14" with caption "Még tanulja a szokásod". The Boop headline becomes "Még tanulom a ritmusod" with the text "Kilenc éjszakádat ismerem; tizennégy kell, hogy a Formádat megmondjam."
- **Evening** (`-previewEvening YES`): Forma 78 "jó formában" / headline "Szép nap volt" / "Megvolt az edzés és 9 200 lépés. Egy esti check-in és 22:30-kor ágy, hogy holnap is így ébredj." Alvás headline "Hamarosan lassíts". Meals logged, session done (62 perc), steps 9 200.
- **Recovery** (`-previewRecovery YES`): Forma 42 "kímélő" / "Ma csak pihenj" / "A pulzusod még öt ütéssel magasabb. Edzés helyett ma víz, alvás és egy rövid séta, ha jólesik." No session.
- **Terhelés variants** `-previewTerheles over|nodata|learning|absent`.
- **Other flags:** `-previewPhase reggel|napkozben|este`; `-previewEmpty YES`.
- The README says that on the current Ma page the empty / offline flags give no visible difference (01-jelenlegi-allapot §1.11).

### 4. Real product metrics on Ma
**Terhelés**, **Regeneráció**, **Alvás** (the three scores, %). **Kaja pont** (score /100), kcal eaten / target, **fehérje / szénhidrát / zsír** (grams). **Lépés** (count / goal 10 000). **Egészségfigyelő** ("normál" count of checked values). **Napi alap** (kcal) change ("Heti tanulás": −30 kcal, 2213→2183). Rutin: **súly** (kg trend), **cél** kg, kcal edzésnapon, alvás időtartam és lefekvés, edzésnapok száma. **Szokások**: lánc teljesítés (n/m), streak days. Boop brief lines. Sleep score 78 on the timeline.

---
## Napló
Files: `Boop/Naplo/NaploPage.swift`, `NaploFourScene.swift`, `NaploDayAverages.swift`, `NaploCards.swift`, `NaploRows.swift`. `DayFour` is in `BoopKit/Sources/BoopCore/Ritmus/DayFour.swift`.

### 1. Blocks top to bottom (today view)
**1. Hero** (`VKHeroPanel(.naplo)`)
- Calendar button; "Napló"; date line "december 12., szombat".
- **Week strip** (`NaploWeekStrip`), Monday-first: 7 buttons H · K · Sze · Cs · P · Szo · V with the day number. Each button holds a 30pt mark and a spacer. The selected day gets a rounded tint with a rim. A tiny gold underline marks today when it is not selected.
- Mark: an orange gradient disc with a check = the day has a check-in, close or journal line. Empty ring = none. Future days are dimmed and disabled.
- Screenshot: 7–11 checked; 12 (today) empty ring selected; 13 future.
- Gestures and accessibility:
  - Horizontal swipe changes the week; accessibility actions "Előző hét" / "Következő hét".
  - Accessibility label "A hét napjai"; each day reads "{letter} {n}. Ma. Van bejegyzés." / "Nincs bejegyzés." / "Még nem jött el."

**2. (Past day only) "Boop a napról"** (`NapErtekelesCard`, tinted card)
- Boop dot + "Boop a napról".
- Chips.
- Body text.
- "Másnapra" sub-block.

**3. "A nap négy bejelentkezése"** (`NaploFourScene`, full-width scene, check-in clipboard art)
- Eyebrow "A NAP NÉGY BEJELENTKEZÉSE".
- Huge **"0"** (72pt) with "/ 4 kész" (the count of done moments).
- Serif line when one is open: **"A délbeni bejelentkezés most nyitva"** (`open.title.lowercased()` + "i bejelentkezés most nyitva").
- Four moments in a row (2×2 at accessibility sizes), each a 70pt disc + title + sub-line. Preview at 09:41: Reggel is missed, Délben is now, Délután and Este are upcoming.

| Slot id | Title | State at the fixed time | Sub-line | Disc |
|---|---|---|---|---|
| 06:30 | Reggel | missed | "kimaradt" + white pill **"Pótlom"** | dashed grey ring |
| 10:00 | Délben | now | **"most"** in orange | glowing orange ring |
| 14:00 | Délután | upcoming | "14:30 után" | dimmed art |
| 20:00 | Este | upcoming | "18:00-tól" | dimmed art |

- A done moment shows a green check badge, the time and "energia N" (e.g. "07:12\nenergia 7"), with a filled orange disc. Tapping a done disc expands its detail card.
- Hint under the row when something is done: "Koppints egy kész bejelentkezésre a válaszaidért."
- Moment art: `kaja-ikon-morning` / `-checkin` / `-recovery` / `-evening`.
- Detail card (`VKCheckInDetail`):
  - Heading "{SLOT NAME} · {HH:mm}", e.g. "REGGEL · 07:10", with "még a telefonon" if pending.
  - Answers in 3 columns: big rounded value plus label. Labels come from the check-in question catalog (Energia, Hangulat, Feszültség/Stressz, Test, Fej, …; "pain" gives "Nem" or an intensity with regions).
  - Optional quote of the free note.
  - Divider, then "Az órád ekkor" with 4 cells: **pulzus**, **HRV** ("lejjebb" variant), **lépés**, **alvás**.
- Primary button (when a moment is open): white capsule **"Most kitöltöm · Délben"** with an arrow.
  - Tap: opens the check-in cover (`.checkin`; the 20:00 slot opens the evening close, `.este`).
  - The "Pótlom" pill opens a full-screen catch-up check-in for that date and slot (`CheckinView(catchUp:)`; the evening slot opens `EsteView`).
- When no moment is open and today: pill **"Új bejelentkezés"** (plus icon) overwrites the current one.
- Past days are read-only except "Pótlom" within 7 days.

**4. "A napod átlaga"** (`NaploAverageCarousel`; only when today has check-in values; absent in the default screenshot because there are no check-ins today)
- `VKSectionTitle("A napod átlaga")`, then a `VKSceneCarousel` 320pt tall, one slide per answered question, in the order **Energia, Hangulat, Feszültség, Test**.
- Slide content:
  - Pill with the uppercase title.
  - Big **day average** (e.g. "6,5") plus "/ 10 · napi átlag".
  - Comparison line: "magasabb a heti 5,8‑es átlagodnál" / "alacsonyabb a heti X‑es átlagodnál" / "mint a heti X‑es átlagod". Coloured green or red depending on direction. For Feszültség higher is worse.
  - Bottom row of four small `VKDialRing`s (72pt), titled **Reggel · Délben · Délután · Este**, each with the value or "–". The rings have distinct colours: sunrise orange, noon yellow, afternoon coral, evening purple.
- Slide art/colour: Energia = `kaja-ikon-load` (orange); Hangulat = `kaja-ikon-react-good` (green); Feszültség = `kaja-ikon-hrv` (red/orange); Test = `kaja-ikon-yoga` (purple).

**5. "A heted · {range}" row** (`AHetedNaploRow`, `VKGlass` row, `kaja-ikon-journal` icon)
- Title "A heted · {range}".
- Subtitle: the memoir title, or "Lezártad a hetet", or "A múlt heted egy helyen".
- A 44pt progress dial "n/m" or "kész" + chevron.
- Tap opens the "A heted" page (pushed, zoom).
- NOT visible in the default screenshot (AMBIGUOUS: depends on the AHeted store's data; `-previewAHeted card|page|…|naplo` forces it).

**6. "Kézi rögzítés"** (section title; on a past day "Kézi rögzítés · ezen a napon"). Rows are `NaploRow`: a 34pt glyph disc, title (`.body` semibold), value, accessory, with a hue wash.

| Title | Value (preview) | Accessory / action |
|---|---|---|
| **Víz** | **"500 ml / 2,5 l"** (code-derived; Étel day water consumed 500 ml of 2500 target; format `naploWater`: ml below 1000, else "x,y l") | pill **"+2 dl"** (adds 200 ml; accessibility "Két deci víz hozzáadása"). Value "most nem elérhető" when the food day fails; "–" before it loads |
| **Koffein** | **"– csésze"** | stepper − / +; "+" label "Egy csésze hozzáadása". Becomes "N csésze" |
| **Alkohol** | **"– ital"** | stepper − / +; "Egy ital hozzáadása". Becomes "N ital" |
| **Kiegészítők** (today only) | "mai adagok" | arrow → supplements quick sheet |
| **Sport rögzítése** | — | arrow → sport quick-log sheet |

- Steppers work only from 7 days back through today.
- Failure note under the rows: "Most nem sikerült elmenteni — próbáld újra."

**7. "Mai bejegyzések"** (past days: "Bejegyzések"); `NaploJournalCard` (tinted card)
- Today: a multi-line text field with placeholder **"Mi történt ma?"** (2–6 lines, accessibility "Napló sor"). Buttons **"Mentés"** (check icon; prominent when text exists; becomes "Mentés…" while saving) and **"Másik napra"** (calendar icon; opens the journal sheet).
- Past day: the single pill "Hozzáírás".
- Empty line: "Ma még nincs napló-sor." / "Erre a napra nincs napló-sor."
- Entries: newest first, each "HH:mm" + text, and a small `icloud.slash` icon "Még nincs elküldve" if pending.
- The keyboard toolbar has "Mentés" and "Kész".
- Failure: "Most nem sikerült elmenteni — próbáld újra."

**8. "Automatikus"** (read-only measures; rows as above)

| Title | Value | Accessory / tap |
|---|---|---|
| **Lépés** | **"3240 / 10 000"** (`naploGrouped` shows the first with no space) | progress ring |
| **Edzés** | **"tervezett"** (session planned today, not done) → "N perc" when done, "0 perc" with no session | arrow → switches to Edzés tab |
| **Kardió** | **"0 perc"** (sport minutes) | — |
| **Stressz** | **"nincs bejelentkezés"** (no stress answer today) → "{n} / 10 · magasabb a szokottnál / alacsonyabb a szokottnál / a szokott szinten" | — |
| **Kaja-pontszám** | **"74 / 100"** | ring. Alternatives: "még zárva" (locked), "nincs pontszám", "–" |

Value colours: Stressz uses red (worse) or green (better) when it deviates.

### 2. Pickers
Calendar button, which opens the sheet with orange entry marks on the days of the last 90 days with an entry. The week strip supports swipe. Picking a past day loads that day's ledger, brief and Kaja score. The day's "Boop a napról" card appears on past days.
- Flags: `-naploDay yyyy-MM-dd`, `-naploCalendar YES`, `-naploScroll manual|auto`, `-previewOpen naploDay` (opens yesterday with the PÓTLÁS sheet), `-previewWhen tegnap`.

### 3. States
- **Loading** (`env` not ready): `NaploPlaceholderCards` — three `VKCardBackground` boxes (140pt), redacted placeholders, VoiceOver "Betöltés"; the "A heted" row sits beneath.
- **Offline / pending**: `icloud.slash` next to unsent journal lines. Check-in detail shows "még a telefonon" for pending check-ins. `-previewOffline YES`; `-previewRefuse YES` produces "nem sikerült elküldeni · Újra" rows (check-in flow).
- **Errors:** "Most nem sikerült elmenteni — próbáld újra." (marks and journal). Water row "most nem elérhető".
- There is no dedicated "tanul" or "empty" state beyond the individual empty strings above.

### 4. Real product metrics on Napló
**Energia, Hangulat, Feszültség (Stressz), Test, Fej** (the 1–10 check-in answers; the average carousel uses Energia / Hangulat / Feszültség / Test). Víz (ml/l, target 2.5 l), Koffein (csésze), Alkohol (ital), Lépés, Edzés (perc), Kardió (perc), Stressz (x / 10), Kaja-pontszám (/100). Pulzus / HRV / lépés / alvás snapshot inside the check-in detail.

---
## Edzés
Files: `Boop/EdzesFul/EdzesFulView.swift`, `EdzesFulScenes.swift`, `EdzesFulModel.swift`, `EdzesFulBuilder.swift`, `EdzesFulLayers.swift`, `EdzesFulWeekPlan.swift`. The live model is built in `Boop/Edzes/EdzesRoom.swift:560-720` (`fulModel`).

IMPORTANT: the default `-preview shell` Edzés tab is the LIVE path (`NapView(initialRoom:.mozgas)` → `EdzesRoom` Világos face), fed by `PreviewTransport` (train ops), `Sport/SportPreview.swift`. A separate flag-gated fixture `EdzesFulFixture` (`-edzesFul active|none|running|rest|start|plan|custom|calendar`) uses DIFFERENT invented values ("Felsőtest A" etc.). I list both; the screenshots match the live path.

### 1. Blocks top to bottom (live preview, Sat 12 Dec)
**1. Hero** (`VKHeroPanel(.terheles)`)
- Calendar button; **"Ma"** / date line "december 12., szombat"; top-right circle `slider.horizontal.3` "Mi van a termemben" (opens GymSettings sheet).
- **Week strip** (H K Sze Cs P Szo V with numbers, 7–13). Per day:
  - **Gym mark** (30pt): a lit orange disc with a check = done; a ring = planned (today planned gets a faint fill); a dashed red ring = planned but missed (past day); a small grey dot = rest.
  - **Sport dot** (6pt) below it: solid blue = done; blue 45 % = planned; red 70 % = missed; clear = none.
  - The selected day gets a tinted rounded box; today gets a small underline when not selected.
- Screenshot: Mon–Sat gym all checked (Mon–Fri `DONE` and today `DONE` per `SportPreview.week`: gymDays Mon–Fri and today with `state = i <= ti ? DONE : PLANNED`). Blue dots on 7, 8, 11 (done) and 12 (planned, lighter); Sunday 13 = grey rest dot.
- Tapping a day picks it. Other days replace the today block with `otherDay` cards (see states). No swipe.

**2. Today block** — for a workout day (this preview): `EdzesPosterScene` (full-width poster, orange band, large dumbbell image):
- Eyebrow **"MAI EDZÉS"** + badge **"3. hét · 1. nap"**.
- Serif title **"Vállak és hát"** (42pt).
- Focus line **"Hát, váll, kar"** — the screenshot reads "Hát, váll, kar" (focus from exercise muscles: back, shoulder, biceps → "Hát, váll, kar").
- Three big facts: **"17:30" kezdés**, **"68 perc" kb. hossz**, **"5" gyakorlat**. (Time from the brief's session; 68 from the workout `durationEst`; count 5 from `previewDay`.)
- Primary button **"▶ Indítás"** (or "Folytatom" if a workout is running, with progress bar and "{p} % megvan"; or "Megnézem a mai eredményt" after finishing).
- Secondary glass button **"⇄ Másik nap"** (when `canPickOtherDay`).
- Links: "Aznapi mozgás", "Mégis a mai napot csinálom".
- Tap "Indítás" starts or resumes the workout (`startOrResume`) and opens the briefing "Eligazítás" (WorkoutBriefing) → player (`WorkoutPlayer`). Briefing blocks include the missions ("Mit vállalsz ma?" with "passzolni ér"), "A mai sor", a Boop note and a start button.
- "Másik nap" opens `OtherDaySheet` ("A választott nap terve indul, a mai nap a héten nyitva marad — később ugyanitt megcsinálhatod.", with rows "{nap} · kimaradt/később").
- Rest day variant (`EdzesPosterScene` in the regeneration green, `kaja-ikon-sleep`): label "ma", title **"Pihenőnap"**, line e.g. "Holnap: Láb · 17:30" (from `maNextSessionLine`).
- Other variants:
  - Sport-only day: title "Ma sport van" + line.
  - No mezocycle: title "Ma nincs edzés", line "Nincs futó mezociklusod, ami mára edzést tervezne."
  - Unreachable: "Most nem érem el" / "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz."
  - Loading: "Betöltöm…" / "Betöltöm a mai edzésedet."
  - Done: card label "megvolt", title from `doneTitle`, "Megnézem a mai eredményt".
- The poster applies only to `.rest` or primary≠none and kind workout/pótlás; otherwise a plain glass `EdzesFulTodayCard` with a label chip, optional "FUT" tag, badge, title, focus, facts tiles, tick progress bar and the same buttons.

**3. Mezociklus card** (`EdzesFulMezoCard`, glass, tap opens the mezocycle list/detail cover)
- Head: icon `chart.bar.fill`, "Mezociklus", trailing **"3. hét / 8"** + arrow.
- Title **"Hypertrófia · Ősz"**; the screenshot reads **"Hypertrophy · Ősz"**. Under it "5 napos · január 21.-ig" (split + end date text; relative to the real date).
- 8 week bars (86pt tall). Fixture heights from the phase curve MEV 0.45, MAV 0.72, MRV 1.0, Deload 0.3; curve `["MEV","MAV","MAV","MRV","Deload","MAV","MRV","MRV"]` → loads **[0.45, 0.72, 0.72, 1.0, 0.3, 0.72, 1.0, 1.0]**. Phase names: **Alap, Építés, Építés, Csúcs, Pihenőhét, Építés, Csúcs, Csúcs**.
- Bar styling: bars before the current week are orange 42 %; the current week (3) is a glowing gradient bar labelled with its phase name "Építés"; the deload week is a dashed outline; future weeks are a track grey. Labels under the other bars are just "1." "2." …
- No mezocycle: replaced by `EdzesFulBuildCard`: "MEZOCIKLUS", "Építsd fel a Rutinod" (Rutin enabled) or "Mezociklus építése / indítása", body "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben." (or the non-Rutin text "…Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül."), button "Rutin építése" / "Építés vagy indítás". (Flag `-previewEdzesState nincs` gives it.)

**4. Free cards carousel** (`EdzesFulFreeCards`, `VKSceneCarousel` 80 % width, 210pt)
- Card 1: eyebrow "Szabadon", serif **"Egyedi edzés"**, "Egy saját edzésed, a blokkon kívül.", button **"Választok →"** (orange). Opens the in-place "Egyedi edzés" page.
- Card 2: eyebrow "Szabadon", **"Egyedi sport"**, "Futás, röplabda, bármi, amit mozogtál.", button **"Rögzítem →"** (blue). Opens the `SportLogSheet`.
- "Egyedi edzés" page (`EdzesFulCustomPage`):
  - Back chevron; title "Egyedi edzés"; "A mezociklustól függetlenül, bármikor. A súlyokat és a rekordokat ugyanúgy megjegyzem."
  - Card "Új saját edzés" (plus icon): "Adj neki nevet, válaszd ki a gyakorlatokat, és már indíthatod is." + button "Összeállítom".
  - List of own workouts: name, detail ("N gyakorlat · M sorozat"), muscles, an edit button and **"Indítás"**.
  - Error/empty strings: "A saját edzéseidet most nem érem el." / "Nincs net — a saját edzéseid akkor jönnek, ha újra elérem a szervert." / "A szerver most nem adta oda a saját edzéseidet." / "Még nincs benne gyakorlat". Toasts "Elmentve" / "Törölve" / "Már fut egy edzés — előbb fejezd be, utána indíthatod ezt."
  - Fixture `-edzesFul custom`: "Gyors felsőtest" ("5 gyakorlat · kb. 40 perc", "Mell, hát, váll"), "Szállodai edzés" ("6 gyakorlat · kb. 35 perc · eszköz nélkül", "Egész test").

**5. "A heted"** (`VKSectionTitle("A heted")` + `VKSceneCarousel` 330pt, 3 slides)
- **Slide 1 — Kardió terhelés** (red→orange sky):
  - Eyebrow "KARDIÓ TERHELÉS"; serif status word **"Optimális"** (orange).
  - Dial `VKDialRing` 170pt, value **"1640"**, scale 0 – **3030**, optimal band **1380–2243** drawn on the rim.
  - Caption **"Optimális sáv: 1380–2243"**.
- **Slide 2 — Izom terhelés** (orange→purple): status **"Alacsony"**; dial value **1400**; band **1780–2893**; top **3910**; caption "Optimális sáv: 1780–2893" (code-derived; the screenshot shows only "Ala…").
- **Slide 3 — Sport a héten** (blue→green, steps image):
  - Eyebrow "SPORT A HÉTEN".
  - Big **"3"** + "/ 4 alkalom" (code-derived: volleyball Mon, Tue, Fri done and Sat planned, from `SportPreview.week`).
  - First 3 rows: check circle (done) / open circle, name ("Röplabda"), when ("hétfő 18:00", "kedd 18:00", "tegnap 18:00") — date-relative.
  - Buttons **"Részletek"** (opens the Sport room: `RoomEntry(.sport)`) and **"Rögzítés"** (opens the sport log sheet).
  - Empty: "Ezen a héten nincs tervezett sport."
- Learning variant (`status .calibrating`, fewer than 3 past weeks of data): word "Tanulom", caption "Még tanulom, kell néhány hét adat", no band.
- Status words: Tanulom / Alacsony / Optimális / Magas.
- Rule (`EdzesFulBuild.dial`): the band is 0.8×–1.3× the mean of the previous 4 weeks that had load.
- Load fixture (`SportPreview.load()`, rows = (gymLoad, sportLoad, unknown)): weeks −5…0 (gym 1900, 2050, 2200, 2300, 2350, 1400) and (sport 2100, 900, 0, 1500, 2400, 1640).
- Kardió = sportLoad (current 1640); Izom = gymLoad (current 1400).

**6. "Izmok terhelése"** (`EdzesFulMuscles`, glass card)
- Head: icon, "Izmok terhelése", legend dots "terem" (orange) and "sport" (blue).
- 2-column grid (1 column at accessibility sizes) of 8 rows. Each row: a 46pt body-map `VKMuscleMark`, the name, "{N} % terhelés", and a 10-pill segment bar (orange = gym part first, then blue = sport, then dim rest).
- Screenshot values:

| Muscle | Level | Segments |
|---|---|---|
| Mell | 70 % | 7 orange |
| Hát | 80 % | 8 orange |
| Váll | 100 % | 3 orange, 7 blue |
| Bicepsz | 50 % | 5 orange |
| Tricepsz | 45 % | ~4–5 orange |
| Comb | 100 % | 4 orange, 6 blue |
| Far | 81 % | 5 orange, 3 blue |
| Törzs | 30 % | 3 blue |

- Empty: "Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt."
- Source for the preview: `SportPreview.body()`; level = max "together" per group; the split = summed gym vs sport load.
- Not tappable.

### 2. Pickers
Calendar button (sheet; marks = days with done gym or sport or movement); week strip (7 days, no week paging here); "Másik nap" sheet.
- Picking a non-today day shows a day card from `otherDay` (kind label = weekday lowercase, title = workout name or "Pihenőnap"/"Edzés megvolt", line "Kimaradt" / "Tervezve" / "Megvolt" / "Ezen a napon nem volt edzés." / "Erre a napra nincs edzés tervezve." / "Ennek a napnak az edzéseit a Napló mutatja." / "Ezt a napot a naptárban nézheted meg." / "Ezen a napon mozogtál."). Past days with movement show the link "Aznapi mozgás" (opens `NapiMozgasPage` in place).
- Aznapi mozgás fixtures: gym + run days (yesterday and 2026-12-08), a run-only day (3 days ago); see `NapiMozgasFixtures`.

### 3. States / flags
- `-previewEdzesState nincs|hiba|offline`: no mezocycle (build card); failed load; no net.
- `-previewEdzesRest YES`: today is a rest day.
- `-previewEdzesPlain YES`: hypertrophy engine off (no per-set weights).
- `-edzesFulScroll muscles|bottom`.
- Fixture tab `-edzesFul` values: `active`, `none`/`start` (no mezo; "Ma nincs edzés"), `running` (progress 0.38 "38 % megvan"), `rest` ("Pihenőnap", "Holnap: Láb · 17:30"), `plan`, `custom`, `calendar`.
- `ageText` ("2 órája") is declared but not set by the live room (AMBIGUOUS; the 01 audit mentions a "2 órája" signal).
- `-previewSport*` flags (see `Sport/SportPreview.swift`): `-sportMoment before|recorded|done|skipped|nosport|sportonly`, `-sportState ready|empty|loading|error|offline`.
- Player, rest and ceremony flags are listed in README §Simulator review flags (`-previewEdzesPlayer YES`, `-previewEdzesCeremony`, `-previewEdzesBriefing YES`, `-previewEdzesSwap YES` …).

### 4. Real product metrics on Edzés
**Terhelés** (the day's dial lives on Ma; here the **Kardió terhelés** and **Izom terhelés** gauges, unitless load, optimal band, status Tanulom/Alacsony/Optimális/Magas), **Sport a héten** (done / planned count), **Izmok terhelése** per group (% , terem/sport split), mezocycle **hét n / m**, phase names (Alap/Építés/Csúcs/Pihenőhét), workout **kezdés / kb. hossz / gyakorlat** (start time, minutes, exercise count), **"x % megvan"** workout progress, badge "n. hét · m. nap", split ("5 napos").

---
## Test
Files: `Boop/Test/TestPage.swift`, `TestScenes.swift`, `TestScenesModel.swift`, `TestState.swift`, `TestData.swift`. Fixture sources: `Boop/Ma/PreviewVitalsReader.swift` (30/90 days of vitals), `Boop/Suly/SulyPreview.swift` (weight and body-comp), brief (night), `Boop/Connect/PreviewTransport.swift:1640-1738` (Testadatok).

IMPORTANT: the default `-preview shell` Test tab computes from live fixtures (the screenshot values: Testzsír 21,4; RHR 53; HRV 56; temp ±0,0; VO₂max 44). The spike `TestState.preview(mode)` (`-previewTest default|off|empty|nohealth`) is a SEPARATE fixture with different values (82,4 kg etc.), listed below.

### 1. Blocks top to bottom
**1. Hero** (`VKHeroPanel(state.hero.tone)`; regeneracio tone when all normal, terheles tone when some are off, nodata tone when missing)
- Calendar button; "Test"; date line "december 12., szombat".
- Week strip (same component as Napló, green hue): mark = a green gradient disc with a check on days with a weigh-in, empty ring otherwise. Accessibility words "Volt mérlegelés." / "Nem volt mérlegelés."
- Screenshot: 8 ✓, 10 ✓, 11 ✓, 12 ✓; 7 ✗, 9 ✗; 13 future. This matches the fixture rule (weigh-ins skipped for days where back%7==3 or back%11==5).

**2. Three scenes carousel** (`TestSceneCarousel`, full-bleed, 450pt, page dots; order fixed: Alvás, Súly, Testadatok)
- **Scene 1 — Alvás** (purple; moon-and-cloud art):
  - Eyebrow **"ALVÁS · TEGNAP ÉJJEL"**.
  - Big **"7 ó 12 p"** (60pt rounded).
  - Times **"23:05 – 06:17"**.
  - Status chip **"Normál tartomány"** (green check) and **"78 pont"**.
  - 14-night bar chart (`TestNightBars`, 120pt): the last night lit; your usual length band drawn faint; a missing night is a dotted stub (index 4 of 14).
  - Buttons **"→ Részletek"** (white) and **"+ Rögzítés"** (quiet).
  - Taps: the body and "Részletek" open the Alvás room (pushed, `RoomEntry(.alvas)` over Test); "Rögzítés" opens the manual sleep quick sheet.
  - No-data variants: big "Nincs éjszaka"; status "Nincs mérés" / "Még tanulom · 2/7 nap" / "Rövidebb a szokásosnál" / "Hosszabb a szokásosnál".
- **Scene 2 — Súly** (orange; weight art `kaja-ikon-weight`) (code-derived from `testWeight` + `SulyPreview`; not on a screenshot):
  - Eyebrow "SÚLY".
  - Goal line **"Cél: 82 kg · fogyás"**.
  - Big trend **"84,1" kg**.
  - Pace row **"Trend · −0,3 kg / hét"** with a down-right arrow, green (better).
  - Latest weigh-in: **"Ma mérve: 84,5 kg"** (weigh-in 84.45 stored as a rounded 84.5; AMBIGUOUS: 84,4 vs 84,5 depending on float rounding) and **"+0,4 kg a trendhez"**.
  - Flag line **"Még 2,1 kg a célig"** (or "Elérted a célt").
  - Optional footnote note: "A súlyodat most nem érem el." or "{age} adat, nincs net".
  - Buttons **"Részletek"** and **"Mérés"** (opens the weight quick sheet).
  - Tap opens the Súly room (pushed, over Test).
- **Scene 3 — Testadatok és célok** (green→purple; target art `kaja-ikon-target`) (code-derived):
  - Eyebrow "TESTADATOK ÉS CÉLOK".
  - "Napi alap" + big **"2 183" kcal**.
  - Goal pill (`TDPill` from the season goal summary; text not read, AMBIGUOUS).
  - Line **"Tanult alap · mai keret 2 049 kcal"**.
  - Sparkline (`TDSpark`) of the 12 weekly base values.
  - Footnote joined with " · ": "Még nincs célod" / "alvásigény 8 ó 10 p" / "N adat hiányzik" / data age.
  - Primary white capsule **"Megnyitom →"** (or **"Kitöltöm lépésről lépésre →"** when data is missing: starts the wizard).
  - Empty state text: "Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet."
  - Taps: opens the "Testadatok és célok" page (pushed): the head "Testadatok és célok" / eyebrow "Test", "Napi alapod" with the kcal and the line "Ennyit éget a tested egy átlagos napon, edzés nélkül. A felírt evésedből és a súlyodból tanulom.", a "Cél" card, a "Tanult alap" card (history), "Testem" (body-fat etc.), "Életmód", "Alvás" (sleep need), "Kaja beállítások", "Koffein-stop", "Napi ritmus", "Napi étkezések", "Mai keret". Wizard: `TDWizard`. Also "Heti tanulás" page.

**3. Egészségfigyelő card** (`summaryCard`, `VKGlassCard`)
- Eyebrow "EGÉSZSÉGFIGYELŐ".
- Headline `.title3` and sentence `.subheadline`:
  - default: **"Minden a megszokott tartományban"** / **"9 mért érték, mind a saját szokásos sávodban."**
  - (The headline/sentence strings above are from the spike; the live path uses `bodySummaryText`, with the same 9/9 outcome per the Test screenshot "9/9 normál".)
- Dial 96pt "9/9" with the word "normál".
- Red-dot chips for each off value (e.g. "Nyugalmi pulzus", "HRV") when any value deviates; the header tone then turns orange.
- Button **"Kapcsold össze"** when Health is not connected (opens the connect cover; hint "Megnyitja az Egészség app összekapcsolását").
- Optional `TDNudgeCard` (Testadatok nudge; `-previewTestadatok nudge`) with "Később"/start buttons.

**4. Metric groups** (each `VKSectionTitle` + `VKSceneCarousel` 82 % width of `VKTrendCard`s; tinted with the metric hue). A trend card = icon + title, big value + unit, status line (icon + text, green / red / grey), a line chart with the "your usual" band, today's point lit.
- **Testösszetétel** — 2 cards: **"Testzsír · 90 nap"** value **21,4 %** status "A szokásosnál jobb"; **"Izomtömeg · 90 nap"** **62,8 kg** status "Normál tartomány" (fresh). Empty group text: "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg."
- **Szív és légzés** — 4 cards:
  - **"Nyugalmi pulzus · 30 nap"** **53 /perc** "Normál tartomány" (orange line)
  - **"HRV · 30 nap"** **56 ms** "A szokásosnál jobb" (green)
  - **"Légzésszám · 30 nap"** **14,0 /perc** (purple)
  - **"Véroxigén · 30 nap"** **97 %** (purple; 96.8 rounds to 97)
  - Empty text: "Az órád éjszakai mérései itt jelennek meg."
- **Erőnlét és hőmérséklet** — 2 cards: **"Csuklóhőmérséklet · 30 nap"** shown as a deviation **"±0,0 °C"** "Normál tartomány"; **"VO₂max · 90 nap"** **44 ml/kg/perc** (status "A szokásosnál jobb" per the screenshot). Empty text: "A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri."
- Status strings: "Normál tartomány", "A szokásosnál jobb", "Magasabb a szokásosnál", "Alacsonyabb a szokásosnál", "Eltér a szokásostól", "Rövidebb a szokásosnál", "Ma nincs mérés", "Még tanulom · N/M nap", "N napja mérve" (stale), "Nincs mérés".
- Cards are not tappable (no destination; display only).
- When a group has nothing measured it shows a single quiet card with the empty line.

### 2. Pickers
Calendar button (sheet, hue regen) plus the week strip (swipe pages weeks; `-testDay yyyy-MM-dd`, `-testCalendar YES`). A past day uses `sulyAsOf` and the day's brief; the age words drop.

### 3. States
- **Loading** (`TestLoad.loading`): hero tone `.nodata`, headline **"Betöltöm…"**, sentence "Az Egészség adataidat olvasom."
- **Unavailable / no Health**: headline **"Nem látom az Egészség adataidat"**, sentence "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve.", button "Kapcsold össze". Flag `-previewVitals none` (denied) or `-previewTest nohealth`.
- **Learning**: headline **"Még tanulom a szokásodat"**, sentence "Egy hét mérés után látom, mi a szokásos neked."; cards show "Még tanulom · n/7 nap". Flag `-previewVitals calibrating` (4 days) or `-previewTest empty`.
- **No fresh measurement**: "Ma még nincs friss mérés" / "Ha az óra szinkronizált, itt látod, a szokásos sávodban vagy-e."
- **Off day** (`-previewTest off`): hero "Nyugalmi pulzus magasabb, HRV alacsonyabb a szokásosnál" / "Ez gyakran fáradtság, kevés alvás vagy készülő betegség jele. Pihenj többet, és figyeld a következő napokat." Dial 7/9, chips "Nyugalmi pulzus" "HRV", sleep "5 ó 38 p" "00:52 – 06:30" 58 pont "Rövidebb a szokásosnál", RHR 63, HRV 38.
- **Offline / error**: Súly note "A súlyodat most nem érem el." or "{age} adat, nincs net". Stale items "N napja mérve". Súly flags `-previewHome suly -sulyState full|noseason|empty|offline|error`.
- Testadatok flags: `-previewTestadatok page|wizard|het|macard|empty|nudge`.
- Spike `-previewTest default` literal values: hero 9/9; sleep "7 ó 12 p", "23:10 – 06:22", 86 pont; weight "82,4 kg", "−0,4 kg / hét", "Cél: 78 kg · fogyás"; Testzsír 21,8 % (band 22,2…23,4; "A szokásosnál jobb"); Izomtömeg 61,2 kg ("9 napja mérve"); RHR 54; HRV 55; légzés 14,3; Véroxigén 97; csukló +0,1 °C; VO₂max 44 ("24 napja mérve").

### 4. Real product metrics on Test
**Alvás** (hossz, ágy–ébredés idők, **pont**/100, normál sáv), **Súly** (trend kg, kg/hét, cél kg, mért kg, delta a trendhez, "x kg a célig"), **Testadatok**: **napi alap** kcal, **mai keret** kcal, alvásigény, **Egészségfigyelő** (normál/ellenőrzött), **Testzsír %**, **Izomtömeg kg**, **Nyugalmi pulzus /perc**, **HRV ms**, **Légzésszám /perc**, **Véroxigén %**, **Csuklóhőmérséklet °C** (eltérés), **VO₂max ml/kg/perc**.

---
## Fixture data dump

### Ma — brief (`PreviewTransport.swift:1465-1530`, default)
- `state` "okay", nightsKnown 12 (learning: state "learning", nights 9).
- Metrics:
  - forma: score 74, display "74", caption "jó formában", headline "Elég jó reggel", sentence "Az alvásod és a pulzusod rendben, az edzésnapot bírni fogod."
  - alvas: score 78, display "7ó 12p", caption "mély 1ó 28p", headline "Nyugodt éjszaka", sentence "A mély alvásod a heti átlag fölött volt."
  - mozgas: score 52, display "3 240", caption "lépés eddig", headline "Lassan indul a nap", sentence "Délutánra a séta behozza a célt."
  - fuel: score null, display "–", headline "Még nincs étkezés", sentence "Az első étkezés után látszik majd."
  - pulzus: score 66, display "57", caption "nyugalmi", headline "Nyugodt szív", sentence "Két ütéssel a heti átlag alatt."
- brief lines:
  - "Jó reggelt! Hét órát meghaladó alvás után nyugodt napnak nézel elébe." (link sleep)
  - "A nyugalmi pulzusod a megszokott alatt van." (heart)
  - "Ma vállak és hát edzés van, 17:30-kor." (day)
- `terheles`: score 34, targetMin 20, targetMax 40, state "in".
- energy hourly: `[0.35,0.5,0.68,0.82,0.9,0.86,0.74,0.6,0.52,0.44,0.5,0.62,0.7,0.66,0.55,0.45,0.36,0.28,0.2]`, dipHour 15.
- tonightTip: "Ma 22:30 körül érdemes lefeküdni, hogy a holnapi edzés előtt kipihent legyél."
- nextMealTip: "Ebédre tegyél be egy jó adag fehérjét."
- conflict: "A 16:00-s megbeszélés 17:00-ig tart, alig fél órával az edzés előtt." (suggestedTime "18:30").
- day.sleep:
  - bedtime "23:05", wakeup "06:17", totalMin 432, deepMin 88, remMin 96, lightMin 238, awakeMin 30.
  - hypnogram (stage:minutes): 2:40, 3:50, 2:60, 1:45, 0:10, 2:90, 3:38, 1:51, 2:48.
- bedtimeTarget "22:30".
- deepSleepWeek `[72,64,null,80,70,76,88]`; restingHrWeek `[59,58,60,null,58,59,57]`.
- hrToday: min 54, avg 66, max 92. steps 3240 (evening 9200), stepsGoal 10000, activeKcal 210.
- session: title "Vállak és hát", time "17:30", plannedTime "17:30", minutes 60; exercises: Húzódzkodás 4, Evezés rúddal 4, Vállnyomás 3, Oldalemelés 3. Evening: done, doneMinutes 62, avgHr 128, time 18:30.
- meals (logged false):
  - 08:00 "Zabkása gyümölccsel" 420 kcal 22 g
  - 12:30 "Csirkés rizs" 650 kcal 48 g
  - 19:30 "Lazac salátával" 450 kcal 38 g
- kcalSoFar 0, kcalTarget 2400, proteinG 0 (evening 152), proteinTarget 150, carbsG 0, fatG 0.
- checkins: morning 08:00, midday 13:00, evening 21:30 (all done false; evening variant has summaries "energia 8 · hangulat 8" and "fókusz 7").
- intention: creed "Egyenletesen, nem erőből.", foci "Nyugodt tempó", "Vizet inni".
- observations (3 with strength): "Úgy látszik, ha későn eszel, **kevesebb mély alvásod** van másnap."; "Az edzésnapokon **délután 3-kor mélyebb a hullámvölgyed**, ha ebédre kevés a fehérje."; "Hétfőnként **a feszültséged átlagosan 2-vel magasabb** a hét többi napjánál."
- calendar: count 2, busySlots (72 booleans; slots 16–19 and 40–43 true).
- weight: kg 78.4, trendKg 78.1. (This does NOT match the Test and Súly fixtures, 84,1; AMBIGUOUS which view uses which.)
- Optional `-previewDaySport both|done|sportonly`: volleyball 19:00, 90 min (done 95 min, avgHr 131).
- Optional `-previewCapacity szoros|tulSok|laza|rendben|nocal`: capacity block.
  - demand: "Négy megbeszélés egymás után", "1:1 Petrával", "Vállak és hát", "Vacsora a családdal".
  - factors: Alvás "6 ó 05 p · kevesebb a szokásosnál"; Pihenő pulzus "58 · kicsit magasabb a szokásosnál"; Tegnapi edzés "pihenőnap volt"; Tegnapi evés "a keretben, elég fehérje"; Reggeli bejelentkezés "energia 6 / 10 · fejtisztaság 5 / 10".

### Ma — Heti tanulás (`PreviewTransport.swift:1715-1720`, `testadatokReply`)
- weekStart = last Monday (the latest reviewed week), weekEnd +6.
- status "updated", confidence "high", appliedBaseKcal 2183, posteriorSdKcal 90, stepKcal −30, usableDays 4, weighInDays 3, minUsableDays 4, minWeighInDays 2.
- excludedDays: Tuesday (weekStart+1) 980 kcal "suspicious".
- Profile: sex M, 178 cm, born 1990-03-14, bodyFat 18.0, activity MIXED. Sleep goal 490 min, anchor WAKE 06:30.
- Energy (`testadatokEnergy`): baseKcal 2183, plannedMovementKcal 320, extraMovementKcal 0, balanceKcal −454, targetKcal 2049, baseSource "learned", formulaBaseKcal 2371, baseSdKcal 90, baseConfidence "high".
- 12-week history: bases `[2371,2371,2340,2318,2318,2290,2262,2262,2240,2213,2213,2183]`; statuses `[learning, learning, updated, updated, holding, updated, updated, stable, updated, updated, holding, updated]`; usable `[3,2,5,4,2,5,6,5,4,5,3,4]`; weigh-ins `[1,2,3,2,1,3,3,4,2,3,2,3]`; SD `[220,210,180,160,160,140,130,120,110,100,100,90]`.
- Intake story for the latest week (Mon…Sun): 2140 usable; 980 suspicious; 2260 usable; null unlogged; 2050 usable; 2410 usable; 1300 marked_incomplete.

### Ma — Kaja score / day (`getKajaDay`, `PreviewTransport.swift:427-465`)
- score 74, quality {word "jó", fraction 0.76}, glucose {word "egy kiugrás", spikes 1}.
- energy: eatenKcal 1820, activeKcal 640, netKcal 1180.
- macros: p 118, c 196, f 58 (targets 150 / 260 / 70).
- goals (value / target): kcal 1820/2400, protein 118/150, carbs 196/260, fat 58/70, fiber 29/35, water 1750/2500, creatine 5/20, sugar 41/60, salt 5.6/5, satfat 17/26.
- Meals: 07:40 "Zabkása áfonyával" (breakfast, 520 kcal, p28 c74 f12, score 82, glucose low), 12:50 "Csirkés bulgursaláta" (lunch, 740 kcal, p52 c78 f22, score 76, glucose mid), 19:10 "Tonhalas tészta" (dinner; values truncated in my read).
- NOTE: Ma's slide reads the brief (`kcalSoFar` 0), not these values; the Napló "Kaja-pontszám" reads the score 74.
- Fuel day (water source for Napló): targets kcal 2400, p 150, c 260, f 70, water 2500; consumed kcal 420, p 22, c 62, f 9, water 500 (`foodWater` starts at 500).

### Ma — Rutin (Évad preview, `Boop/Evad/EvadPreview.swift:50-62`)
- Season "Őszi fogyás" (trajectory cut, 12 weeks, started 45 days ago, gymDays [0,2,4,5] at 07:00).
- Sport: Tue + Thu 19:00 volleyball, 90 min. Sleep anchor WAKE 06:30.
- targetWeightKg 82.0, kgPerWeek 0.4, weight 84.1, tdee 2590.
- Derived on screenshot: 2 440 kcal edzésnapon, 8 ó 6 p, bedtime 22:09, 4× edzés. Current week 7 of 12.
- Weight series: `SulyPreview.trend()` 56 daily points `86.9 − (55−back)·0.051`, latestTrendKg 84.1, weeklyRate −0.35, last4w −0.336.

### Napló — check-in / journal fixtures
- Past check-ins (`pastCheckInDays`, `PreviewTransport.swift:1436-1444`; day offset: (slot, clock hour, energy)):
  - −1: (06:30, 7, 7), (10:00, 12, 6), (14:00, 16, 5)
  - −2: (06:30, 8, 5), (14:00, 15, 4)
  - −3: (06:30, 7, 6), (10:00, 11, 7)
  - −4: (06:30, 7, 4), (10:00, 12, 3), (14:00, 16, 4)
  - −5: (06:30, 7, 8), (10:00, 12, 8)
  - −9: (10:00, 12, 5)
  - Each is saved at hh:10, state "done", only the `energy` value set (so past-day averages show only the Energia slide).
- Past day closes (`pastCloses`, `PreviewTransport.swift:1405-1415`; each has `planGoals` [{"150 g fehérje", "152 g", met true}]):
  - −1: rating 4, eveningEnergy 4, goal "Ügyfélprezentáció 14:00" done, journal "Jól ment a prezentáció, a röpi után kellemesen elfáradtam."
  - −2: rating nil, energy nil, goal "Meal prep a hétre" partial, journal "Fáradt voltam, a főzés fele kimaradt.\nHolnap folytatom." (source "web")
  - −4: rating 2, energy 3, goal "Vállak és hát edzés" no, no journal.
  - −5: rating 5, energy 8, no goal, journal "Hosszú séta, jó nap."
  - −9: rating 3, energy 5, goal "Beadandó vázlata" done, no journal.
- Day-close line (`generateDayCloseLine`): "Jó nap volt: a prezentáció sikerült, a fehérje és az edzés is megvolt. Délután leeresztettél, de estére összeszedted magad."
- Today (no ledger entries): 0/4, Reggel missed, Délben now, Délután "14:30 után", Este "18:00-tól"; journal empty ("Ma még nincs napló-sor."); Koffein "– csésze", Alkohol "– ital".
- Day marks (caffeine/alcohol counts) come from the ledger / `DayMarks` (not read; empty in the screenshot).
- Moment table (`DayFour`): 06:30 Reggel (always open), 10:00 Délben (opens 10:00), 14:00 Délután (opens 14:31, label "14:30 után"), 20:00 Este (opens 18:00).

### Edzés — workout, block, sport (`PreviewTransport.swift:1024-1140`, `Sport/SportPreview.swift`)
- Block: id c1c2c3d4-0004…, title "Hypertrophy · Ősz", shortTitle "Ősz", goal "Izomtömeg", split "5 napos", style hypertrophy, weeks 8, currentWeek 3, start −16 d, end +40 d, status active. Phase curve `["MEV","MAV","MAV","MRV","Deload","MAV","MRV","MRV"]`.
- Block days (day label, type, muscle, exerciseCount):
  - ("Hét", "Vállak és hát", "váll · hát", 5; current)
  - ("Ke", "Láb", "comb · far", 6)
  - ("Sze", "Pihenő", "regeneráció", 0)
  - ("Csü", "Mell és kar", "mell · tricepsz", 5)
  - ("Pé", "Hát és bicepsz", "hát · bicepsz", 5)
  - ("Szo", "Röplabda", "egész test", 0)
  - ("Vas", "Pihenő", "regeneráció", 0)
- Today's workout (`getTodayWorkout`): title "Vállak és hát", dayLabel from the weekday, durationEst 68, weekDoneDates [2 days ago], overloadSummary {weightUp 2, weightDown 0, repUp 1, hold 2}. Exercises (warm-ups / working sets, rep range, last → target weight, lever, rationale):
  1. Weighted Pull-Up (back-wide): 2 warm-up + 4 working, 6–10 reps, last 10 kg × 8 → target 12.5 kg × 8, lever weight, "Múlt héten 10 kg × 8 ment a tartomány tetején (RIR 2) → +2,5 kg." Note: "Lassú leengedés, a lapockát előbb húzd le."
  2. Barbell Row (back-mid): 1 + 3, 8–12, last 72.5 × 10 → 75 × 10, weight, "Három hete emelkedik a legnehezebb szett → +2,5 kg."
  3. Cable Rear-Delt Fly (shoulder-rear): 0 + 3, 12–15, last 12.5 × 12 → 10 × 12, lever deload, "A jobb vállad két hete jelez → ma könnyítve megy."; warning "A jobb vállad két hete érzékeny: ma könnyítve, és ha fáj, hagyd ki."
  4. Incline DB Curl (biceps-long): 0 + 3, 10–14, last 16 × 12 → 16 × 13, lever rep, "A súly stabil, a tartomány alja megvan → +1 ismétlés."
  5. Lateral Raise (shoulder-side): 0 + 3, 12–15, last 10 × 14 → 10 × 14, lever hold, "Tartjuk a súlyt, a technika még épül."
- Muscle volume landmarks (`previewMuscles`: key, MEV, MAV, MRV, current sets):
  - chest 8/14/20 (16)
  - back 10/16/22 (18)
  - shoulder 6/12/18 (13)
  - biceps 6/10/16 (9)
  - triceps 6/10/16 (10)
  - quad 8/14/20 (15)
  - ham 6/10/16 (11)
  - glute 6/12/18 (12)
  - calf 8/12/18 (8)
  - core 6/10/14 (7)
- Sport week (`SportPreview.week()`, `moment` "before"):
  - gym Mon–Fri + today: names ["Hát", "Láb + kar", "Mell + bicepsz", "Bicepsz fókusz", "Tricepsz + core"], 07:00, 70 min, DONE for days up to today.
  - sport: volleyball on Mon / Tue / Fri plus today, 18:00, 120 min; load 819 for today, [780, 840, 600] for earlier.
  - tonight: "Sportcsarnok", practice, BEFORE, startsInMinutes 380.
  - hints: SPORT_LOAD_DECLINE (INFO), GAP_SHORT, SPORT_BEFORE_LEG_MORNING.
  - slots: Mon/Tue/Wed 18:00 training 120 min; Fri 19:30 match 90 min "Budaörs".
  - event: +15 days 09:00 match 360 min "Budaörs".
- Body heat (`SportPreview.body()`, muscle: gym, sport): chest-mid .7, 0; back-wide .8, 0; shoulder-front .5, .7; shoulder-side .6, .8; shoulder-rear 0, .6; biceps-long .5, 0; triceps-long .45, 0; quad .75, .7; ham .55, 0; glute .6, .35; calf 0, .95; core 0, .5. sharedMuscles 4, shoulderAverage 5.8.
- Shoulder strain weekly `[5.2, 5.5, nil, 6.1, 7.2, 6.0]`.
- Gym week bars (mezo): see above.
- Journal sport records: five weeks of volleyball (RPE e.g. 6,7,5,7,8…, shoulder strain 5,6,4,7,8…, 117 min or 90 min; "sok ütés a hálónál") plus one run (35 min, RPE 5, 330 kcal est.). Not shown on the Edzés tab itself (Sport room).
- `-edzesFul` fixture (separate): week Mon 7–Sun 13 (gym `[done, rest, done, planned, rest, planned, rest]`; sport `[rest, done, rest, planned, rest, rest, rest]`; today index 3); today "Felsőtest A", badge "3. hét · 2. nap", focus "Mell, hát, váll, kar", facts 17:30 kezdés, "62 perc" kb. hossz, 6 gyakorlat; mezo "Erő és tömeg" split "Felső / alsó" 3 / 6 weeks loads `[0.45,0.6,0.72,0.85,1.0,0.3]` phases `["Alap","Alap","Építés","Építés","Csúcs","Pihenőhét"]` "nov. 23 – jan. 3"; loads Kardió 342 (280–410, top 600, optimal), Izom 518 (300–460, top 640, high); muscles Mell .62 (100/0), Hát .48 (70/30), Váll .81 (55/45), Bicepsz .35 (85/15), Tricepsz .22 (100/0), Comb .15 (40/60), Far .10 (30/70), Törzs .40 (50/50); sport rows "Röplabda" "kedd 19:00" done "90 perc · RPE 7", "Futás" "csütörtök 7:00" "tervezett, 30 perc"; done 1 / planned 2.

### Test — fixture generators
- `PreviewVitalsReader.dayTotals` (`Boop/Ma/PreviewVitalsReader.swift:31-52`): 90 days, i = 0…89 (oldest first), `w(i) = sin(0.9·i) + 0.6·sin(0.37·i)`:
  - restingHr = round(54 + 2.2·w) (today with `-previewVitals off`: +9)
  - hrvMs = 52 + 5·w (+6 today)
  - respRate = 14.2 + 0.4·w
  - spo2Pct = 97 + 0.5·w
  - wristTempC = 36.1 + 0.12·w
  - steps = 6240 today, else 8200 + 2400·w
  - activeKcal = 310 today, else 520 + 160·w
  - vo2max = 43.5 + 0.5·w on days with back % 9 == 3
- Computed 30-day series (oldest → newest; today is the last):
  - RHR: 52, 51, 51, 53, 55, 55, 54, 52, 52, 53, 55, 57, 57, 56, 54, 52, 53, 54, 55, 55, 53, 51, 51, 52, 54, 56, 57, 55, 54, **53**
  - HRV: 49, 45, 46, 50, 53, 54, 51, 48, 47, 50, 55, 59, 60, 56, 51, 49, 49, 52, 55, 54, 50, 46, 44, 47, 52, 57, 58, 55, 52, **56**
  - Resp: 13.9, 13.7, 13.7, 14.0, 14.3, 14.4, 14.2, 13.9, 13.8, 14.0, 14.4, 14.8, 14.8, 14.5, 14.2, 13.9, 14.0, 14.2, 14.4, 14.4, 14.1, 13.7, 13.6, 13.8, 14.2, 14.6, 14.7, 14.5, 14.2, **14.0**
  - SpO2: 96.7, 96.3, 96.4, 96.8, 97.1, 97.2, 96.9, 96.6, 96.5, 96.8, 97.3, 97.7, 97.8, 97.4, 96.9, 96.7, 96.7, 97.0, 97.3, 97.2, 96.8, 96.4, 96.2, 96.5, 97.0, 97.5, 97.6, 97.3, 97.0, **96.8**
  - Wrist °C (absolute): 36.02, 35.94, 35.96, 36.05, 36.13, 36.15, 36.09, 36.01, 35.98, 36.05, 36.17, 36.27, 36.28, 36.2, 36.09, 36.02, 36.03, 36.11, 36.17, 36.15, 36.06, 35.96, 35.92, 35.98, 36.1, 36.21, 36.24, 36.18, 36.09, **36.05**. The card shows the deviation from your typical value (baseline), so the headline is "±0,0 °C".
- Sleep nights (`sleepSamples`): 30 nights, `minutes = 420 + Int(25·sin(1.3·back))`, back = 9 missing (back = days before today; the wake time is 06:24). The 14 bars oldest → newest (back 13…0): 397, 422, 444, 430, **nil**, 400, 427, 444, 425, 398, 403, 432, 444, 420. The last bar is replaced by the brief's 432 min (7 ó 12 p) via `serverLastNight`. Band shown ≈ the usual range around 410–440 (not computed here).
- Súly (`Boop/Suly/SulyPreview.swift:40-66`): 56 days; logs `kg = 86.9 − (55−back)·0.05 + (back%3==0 ? 0.3 : back%2==0 ? −0.2 : 0.1)`, rounded to 0.1, skipped when back%7==3 or back%11==5; trend `86.9 − (55−back)·0.051`, latestTrendKg 84.1, weeklyRate −0.35 (last 4 weeks −0.336).
- Body comp (`PreviewHealthReader.readSamples`, 12 values, 8 days apart, oldest → newest):
  - fat %: 23.9, 23.6, 23.4, 23.1, 22.9, 22.6, 22.4, 22.1, 21.9, 21.7, 21.5, 21.4
  - lean kg: 63.1, 63.0, 63.1, 62.9, 63.0, 62.9, 62.8, 62.9, 62.8, 62.7, 62.8, 62.8
  - The Testzsír card shows 21,4 %; the Izomtömeg card shows 62,8 kg. (Screenshot confirms the former; the latter is cut off but starts "62,8".)
- Testadatok tile: base 2 183, target 2 049, series = the 12 weekly bases above. Sleep need 490 min = 8 ó 10 p.

---
## Colours/semantics that carry meaning today
Source: `BoopKit/Sources/BoopDesign/Vilagos/VKTokens.swift`. Dark / light variants exist for ground, ink and the light ("2") tints.

- **Terheles / load = orange.** `VK.terheles` #FA8521 and `terheles2` #FFC74D. Used for: the Terhelés dial and its band; the gym on Edzés (gym orange; `EdzesFulHue.gym`); the Boop message band and the "BOOP" eyebrow; workout / sport timeline items; the Kardió/Izom gauges; Napló's check-in scene and week marks; stress colour in Edzés.
- **Regeneráció / recovery / health = green.** `VK.regen` #21B880, `regen2` #8CE6A8 / #4FD399. Used for: the Regeneráció dial; Egészségfigyelő dial; the Test hero when all values are normal; Test body/vitals cards; rest-day poster; check-in timeline items; the "cél" label on Rutin; the Rutin week road.
- **Alvás / sleep = purple.** `VK.alvas` #6E5CF2, `alvas2` #B39EFF / #9485FF. Used for: the Alvás dial; the Test sleep scene and its night bars; the sleep/bedtime timeline items; the Test légzés/oxigén cards; the Napló journal card tint and the "Este" ring; the Izom gauge's second tone.
- **Food = pink / yellow / blue macros + a lime kaja hue.** Protein `VK.protein` #F26185 (pink), carbs `VK.carbs` #FAB833 (yellow), fat `VK.fat` #669EFA (blue). `VKHue.kaja` is a lime green. Kaja slide: lime→pink sky. Meal timeline items use carbs yellow. Napló "Kaja-pontszám" row hue = carbs, "Víz" = fat blue.
- **Sport layer (Edzés only) = blue** (`EdzesFulHue.sport`: strong ~#4D8CF7, light ~#9EC7FF). Gym vs sport are distinguished ONLY by colour (orange vs blue) on the muscle map, segment bars and strip dots (the audit flags this as a colour-only signal).
- **Status:** `VK.better` #21A86B green = better/normal/done (checks, "A szokásosnál jobb", "Normál tartomány"); `VK.worse` #ED5C45 red = off/missed/high (dashed missed ring, "Magasabb a szokásosnál", "Magas" load, stress deviation); grey `ink3` = learning / stale / no data.
- **Per-tab hero tone:** Ma = `.ma` (warm orange wash); Napló = `.naplo`; Edzés = `.terheles` (orange); Test = `.regeneracio` (green), or `.terheles` when some value is off, or `.nodata` (grey) when missing.
- **Neutral ink scale:** `ink` (primary), `ink2` (secondary 64 %), `ink3` (tertiary 36 %), `fg`, `track` (8 % tint), `hairline`, `onHue` (#202125, text on a filled hue), `curveBase` (blue-grey for chart lines and out-of-band nights).
- **Layout tokens:** `gap` 14, `cardRadius` 24; painted cards use radius 28.
- **Expert colours:** each Szakértő has its own sky, orb colour and glossy art (nutritionist green, etc.).

---
## Traps / notes for the prototype work
- **Real vs. spike fixtures.** The default `-preview shell` Edzés and Test tabs run on live fixtures. Separate spike fixtures (`-edzesFul …`, `-previewTest …`) exist with different numbers. Use the live ones (screenshots) as the baseline.
- **Fixture oddities** (so you do not "fix" them by accident): Ma's Kaja slide shows "0 / 2 400 kcal, 0 g macros" next to a "74 pont" pill; the brief's weight is 78.4 kg while Test/Rutin show 84.1; the brief's pulzus 57 vs Test RHR 53; steps 3 240 (brief, Ma + Napló) vs 6 240 (vitals).
- **Date-relative fixtures.** Week strips, "tegnap/ma" labels, the mezocycle end date ("január 21.-ig"), the Heti tanulás date range and past check-ins are all computed from the real today.
- **Not exhaustively read:** the Alvás room, Súly room, Kaja page, Score detail pages, Rutin/Szokások/Szakértők pages, the meal composer, the check-in and evening flows, quick sheets, the workout player internals, Testadatok sub-pages. I listed only their entry point and title.

---
## Staleness flags
- `VilagosShell.swift` doc comment (lines 8-9) says "Napló, Edzés and Test are placeholders until S3–S5". Stale: all three are full tabs now (`NaploPage`, `EdzesFulView` via `EdzesRoom`, `TestTab`).
- `Boop/Capture/CaptureSheet.swift` doc comment and `ios/README.md` row for `-previewOpen capture` say "nine quick-log doors". The sheet shows 8 doors plus 6 meal chips (Kiadás and Emlékeztető are hidden by `HiddenAreas`).
- `docs/superpowers/research/boop-arculat/01-jelenlegi-allapot.md` §1.2 describes Test's "Súly (kg, változás, 'még x kg a célig')" and Napló's "A heted" row as default content. A "A heted" row is not on the default Napló screenshot; its presence depends on the AHeted store.
- `ios/README.md` §Simulator review flags documents no flags for `-vtab`, `-edzesFul`, `-previewTest`, `-maScroll`, `-naploScroll`, `-testScroll`, `-previewTerheles`, `-previewVitals`, `-sportMoment` (they exist only in code comments).
- `docs/CODEMAP.md` and `docs/features/boop-ios.md` were located (boop-ios.md updated 2026-12-11, in-progress) but I did not read their bodies; the code and fixtures were used as the source of truth.
- An old `ios/Rpg/` directory (git-tracked) duplicates `Boop/` (older code, includes its own `PreviewTransport.swift` at `ios/Rpg/Connect/PreviewTransport.swift`). Use `ios/Boop/`, not `ios/Rpg/`, for the current fixtures.