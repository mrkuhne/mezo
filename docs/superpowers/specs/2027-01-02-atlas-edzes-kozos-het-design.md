# Atlas: one shared week of gym and sport on the Edzés tab — design

Issue `mezo-r36n9.640` · branch `feat/atlas-edzes-kozos-het` · decision `#TBD` · size: large (two owner OKs).

## 1. Intent and why

The owner, 2027-01-02: „nézzünk már rá arra, hogy most hogy néz ki a Sport terv beállítása. szerintem az nagyon el lett
bénázva és nincs rendesen kidolgozva a sport szekció. valahogy össze kéne vonni az edzés füllel szerintem, hogy minden
ott legyen.” From three directions he picked: „Egy közös hét — A Sport oldal megszűnik, minden része az Edzés fülre
költözik”. This reverses #124 (sport is its own area) and #127 (its four inner tabs).

What is wrong today (seen in the code, the simulator and the live data):

- The sport week is set at the bottom of the third screen of a page that is reached by one quiet button.
- A slot is one weekday. His volleyball (four days, all at 18:00) is four forms; changing the hour is four more.
- A one-off event can be added and deleted, never changed.
- Gym and sport are shown and set in different places, although he lives one week (live: gym Mon–Fri 07:00, volleyball
  Mon, Tue, Wed, Fri 18:00, so four days hold both).
- Approving a Rutin writes one sport, one start and one length on every sport day: a second sport and every differing
  hour are lost.
- On a past or future day the sport card's check opens the log sheet for today.

## 2. Goals, non-goals, anti-goals

**Goals.** One week that shows gym and sport together, with times. One place to set it: a sport on several days at once,
with its own time per day where needed. Sport and gym in one history. Nothing of value on the Sport page is lost.

**Non-goals (each named to the owner).**
- Moving a gym **day**. The days belong to the running mezociklus; no endpoint moves them outside a Rutin. The page shows
  them, and only their start times can be changed.
- „Csak ezen a héten máskor” for one sport session. Skipping today or a past day stays as it is; another time this week
  is an added one-off event. A true one-week exception needs new data and every reader of the sport schedule (13) to
  know it: its own issue.
- Any change to how load, calories, shoulder or recovery are computed. New sports.

**Anti-goals.** The Sport page rebuilt under another name. An Edzés tab that is longer than today: the tab gains no card,
only doors on the cards it has. The same number in two places.

## 3. Constraints

- `mezo-r36n9.620` rebuilds the Edzés cards (`PCModule`, `PCRowTray`, one photo card, its spec §6.4, OK 1 given). This
  work starts its visible part **after that Edzés slice is on main** and uses its parts and rules (one measure per card,
  at most one foot button, no filled button on a card, heights from the slots). It replaces three things there: the foot
  button „A sport oldala”, the sport card's door, and the gym-only marks of the closed „A heti terv”.
- `docs/IZLES.md`: no week picker strip (#267), one hero per screen, one unit per card, no filler, no carousel in a card.
- Saving a schedule replaces the whole list, so a save needs the loaded list. Slots, events and skips need the network;
  only session logs wait offline.
- iPhone 17 Pro Max only. Backend: one added operation and optional contract fields (§7), no table change.

## 4. Approaches

| | What | Trade-off |
|---|---|---|
| **A. One shared week** (picked by the owner) | The week card shows both; one editor page; the rest of Sport moves behind the cards it belongs to | Most work; every part of four tabs needs a home |
| B. Only the setup moves | The editor on Edzés, a Sport page for log and body | Sport still lives in two places |
| C. A Kondi–Sport switch | Today's Sport page behind a switch | Fast, but the two are never seen together |

Inside A, where the editing happens: **(1) a page of its own behind the week card's foot button** (picked: my call) ·
(2) in place in the opened card, which breaks the one-button rule of the card and grows the tab · (3) drag between days,
which cannot move gym and has no spoken equivalent. Opening a session and editing the routine are kept apart, as Runna
does: a day row opens the day, the foot button opens the routine.

## 5. The content list (OK 1)

**K** kiemelt · **E** elöl · **A** ajtó mögött · **X** elhagynám. „új” marks what does not exist today.

### 5.1 Edzés tab

| # | Element | Sort | What | For the owner |
|---|---|---|---|---|
| 1 | Day card, training | K | unchanged | Marad: a mai edzésed és az Indítás. |
| 2 | Day card, sport | E | name, check, and **új** in front: „18:00 · 120 perc”. A tap opens the session's page (5.2). A skipped session stays on the deck, marked „Kihagyva”, so it can be taken back. A watch workout without a plan gets a card on its own day with „Kiegészítem” (új). The check logs the **shown** day; a coming day has no check | A sport lapja marad mellette, már az időponttal; koppintásra az alkalom részletei nyílnak. |
| 3 | A heti terv | E | The value counts both („5 / 9 alkalom kész”). Closed: seven read-only marks, each day showing gym and sport apart. Open: seven days, each with its sessions in time order (time, name, state). A session row opens that day on the deck, as today. Foot button **„Heti rend beállítása”** (új) | Egy hét van, benne a kondi és a sport időponttal; alatta egy gomb visz a beállításhoz. |
| 4 | Mezociklus block · Rutin invitation | E | unchanged | Marad. |
| 5 | A heted terhelése | E | The two dials stay. The card gets a chevron and opens **Terhelés** (5.4) | A két kör marad, koppintásra jön a hat hét. |
| 6 | Izmok terhelése | E | As in `.620`. The head gets a chevron and opens **Izmok és pihenés** (5.5) | Marad, koppintásra jön a testtérkép és a vállad. |
| 7 | Egyedi edzés · Egyedi sport | E | unchanged. The history (5.6) has **no** button here (owner at OK 2: „jó lesz, de az előzmények gomb nem kell”); „Korábbi alkalmak” at the bottom of Terhelés (5.4) opens it | Marad, ahogy van. |

Loading, offline and error stay the tab's own; while the sport week is missing, the gym part stands without a made-up zero.

### 5.2 The sport session's page (új; replaces Sport → Ma)

| Element | Sort | For the owner |
|---|---|---|
| Name, day, start, length, edzés/meccs, place; before a session the one line on starting the watch | K | Mi, mikor, mennyi ideig, hol. |
| „Megvolt, rögzítem” (the page's filled button); once logged: minutes, RPE, load, kcal, sets, shoulder, note, „az órádról” and „Módosítás” | E | Egy gomb a rögzítéshez; utána ugyanitt látod és javítod. |
| „Kihagyom” with the optional reason, and its take-back: today as now, and **új** for the coming days of this week. Skipped: the reason and whether it counts, in today's words | E | Kihagyás okkal, visszavonható; most már előre is, a hét végéig. |
| Watch workout waiting to be completed (length, time range, kcal, average pulse): „Kiegészítem” | E, only when there is one | Ha az óra mérte, innen egészíted ki. |
| Atlas's one sentence for the session, with „miért?” | E, only when there is one | Egy mondat, ha van mire figyelned (például a vállad). |
| „Heti rend beállítása” | A | Innen is elérhető. |
| Countdown, the 6–23 hour strip, the done/planned ring, the week rows, the week's headline | X | Ugyanazt mondják, amit a heti terv és az időpont. |

### 5.3 Heti rend (új; the one editor)

One scrolling page; the sheets of the Porcelán kit.

| Element | Sort | For the owner |
|---|---|---|
| **The week**: seven days, each with its gym and sport blocks in time order; updates as he edits | K | Felül egyben látod a hetedet. |
| **Sportjaid**: one card per sport („Röplabda”, „H · K · Sze · P”, „18:00 · 120 perc”; „naponként más” when they differ). Tap opens the sport sheet. „Új sport” | E | Sportonként egy kártya, nem naponként egy. |
| **Kondi**: the mezociklus's days with their start time; a tap changes the time for one day or for all. One line: „A napokat a mezociklusod adja.” | E | A kondi napjai itt is látszanak, az időpontjuk átírható. |
| **Egyszeri események**: coming ones by date; tap edits, „Új esemény”. Past ones leave the list, as today | E | Torna, meccs: most már javítani is lehet. |
| „Milyen sportot írhatsz be” list | X | A választó úgyis mutatja. |

**The sport sheet.** Sport · days (seven chips, several at once) · start · length · edzés or meccs · „Hol?” (optional) ·
a switch „Naponként más”: one row per chosen day with its own start, length, kind and place, prefilled from the common
values · the live „Ez változik” line (shoulder rest, same-time clash) · „Mentés” (one save for all days) ·
„Sport törlése” with undo.

### 5.4 Terhelés (from Sport → Hét)

K: six weeks of load, gym and sport · E: this week's two loads, the hours of gym, sport and all movement, Atlas's
sentence, and the note when a session's load is unknown · A: „miért?”. X: the two lanes of the week (they are the week card).

### 5.5 Izmok és pihenés (from Sport → Test)

K: the body map with its three views · E: the shoulder chart, the rest gaps between sessions, the hints with „miért?” ·
the note when a sport's muscle load is unknown. X: figures that only repeat the chart beside them.

### 5.6 Előzmények (új; Sport → Napló plus the gym workouts)

K: one list, newest first, grouped by week; each week's head says how many sessions and how much time · E: a filter
Minden · Kondi · Sport · a sport row: name, day, minutes, RPE, load, and the start of its note; waiting rows say „Küldésre vár” · A: a tap on a sport row
opens its session page (5.2, kcal and every field, edit, delete) · a tap on a gym row opens that day's „Aznapi mozgás”, as the calendar does.
Loads four weeks, then „Régebbiek”. X: the lead figures, the RPE mini chart and the page's two sentences (the
trend is in Terhelés, the shoulder in Izmok és pihenés).

### 5.7 Shell of the old Sport page

X: the header's own Atlas door (the „Kérdezz Atlastól” bar stands on every page) and its log button (the „Egyedi sport” row and „+”).

## 6. Rules

- **Grouping.** A sport card is all slots with the same sport key. Saving replaces only that sport's slots inside the
  loaded list; every other slot is sent back untouched. Two slots of one sport on one day are both kept and appear as two
  rows under „Naponként más”.
- **Common or per day.** The switch opens by itself when start, length, kind or place differ. Turning it off asks nothing
  but shows the common values before „Mentés”. A newly chosen day takes the common values.
- **No day chosen:** „Mentés” is disabled and says why. Deleting goes only through „Sport törlése”.
- **Overlap with gym or another sport:** a warning, never a block. One exception: two sports may not **start at the same
  minute** of a day, because a skip is stored by day and time and would hide both; the sheet says so and „Mentés” waits.
- **One card per sport.** An existing card's sport cannot be changed; „Új sport” does not offer one that has a card.
- **Scope.** A change applies from now on, every week. Past logs never change. Skips stay keyed to day and time. When a save
  moves a slot he skipped himself this week, that skip is taken back and written at the new time; when the day goes, the
  skip is taken back. A skip that came from advice is left alone.
- **Skipping ahead.** Today through Sunday, which the server already allows.
- **Count on the week card.** Planned = planned gym + planned sport + one-off events, without the skipped ones; done =
  those planned ones that are done. An unplanned session shows in its day but raises neither number. Today's server count
  is sport only and includes skips, and a lane item does not say whether it was planned: it gains a `planned` flag.
- **Gym time.** One PUT of the whole gym schedule with the days unchanged. With no gym slot for a block day the row offers
  to set one. An earlier one-day move may be settled by the server on this save; that is today's server rule.
- **Offline / failed save.** The editor opens from cache, read-only, with one sentence; a failed save keeps what he typed.
- **Rutin.** The wizard keeps every existing slot as a list. Its sport step shows the same sport cards and opens the same
  sheet on the draft, where the one extra question stays: how hard it is (one answer per sport; the food preview needs
  it). „Hányszor egy héten” goes: it is the number of chosen days. The hour step keeps only gym. Approving writes the list
  as it stands, with kind, place and intensity.
- **Old doors.** Every door to the Sport page (Ma's cards, the room route, previews) opens the session's page or, for a
  recorded one, its sheet. The „+” menu, Napló's Sport row and the detected-movement card keep the shared log sheet.

## 7. Technical direction (builder's to refine)

- Server: `PUT /api/train/sport-events/{id}` (same body and validation as create, 404 for another owner); `SportLaneItem`
  gains `planned`; `SeasonSportSlot` and the stored draft JSON gain optional `kind`, `location`, `intensityLabel`, and
  `replaceSlots` writes them, falling back to today's day + sport match when absent (old drafts, old app). Contract first;
  no migration.
- Phone: `SportPlan` (pure, `BoopCore/Sport`): groups slots to sport cards and back; `SportScheduleStore.saveSport` (bulk),
  `updateEvent`; `RutinDraft.sportSlots` replaces the flat sport fields. `WeekPlanClient.putGymSchedule` exists, unused.
  The week card's rows come from `SportOverview.days` (`gym`, `sport` with time).
- Screens: `ios/Boop/Porcelan/Edzes/` (week card, session page, `HetiRend/`, Terhelés, Izmok és pihenés, Előzmények). The sheet
  logic in `ios/Boop/Sport/` stays; `Porcelan/Sport/PSportPage.swift` and `PSportTabs.swift` go last.

**Order, each step mergeable:** 1 Rutin keeps every slot (server and phone); the check logs the shown day · 2 event edit and the `planned` flag ·
3 Heti rend with the sheets · 4 week card, sport card, session page · 5 Terhelés, Izmok és pihenés · 6 Előzmények · 7 doors
re-pointed, Sport page removed, docs. Steps 1–2 need nothing from `.620`. Until step 7 the Sport page stays reachable.

## 8. Prior art

- **Runna**: dragging in the calendar changes one occurrence, the routine changes in plan settings
  (support.runna.com/en/articles/10137793). Adopted: the day and the routine have different doors. Rejected: sport as a
  second-class entry the plan ignores (…/15899152).
- **TrainingPeaks**: „this event” or „this and following” (help.trainingpeaks.com, Recurring Workouts; read from a search
  excerpt only). Not adopted in this version (§2).
- **TrainerRoad** users object to a locked date (trainerroad.com/forum/t/…/111835; search excerpt). Adopted: a clash warns.
- **Apple, WWDC24 10074**: rows instead of columns at accessibility sizes. Adopted for the week on Heti rend. **WWDC26
  269** (`reorderable`): rejected, no drag here.
- Not found: usable evidence on WHOOP, Oura, Hevy, Fitbod; nor Apple guidance on differing times per weekday.

## 9. Codebase terrain

- Sport page: `ios/Boop/Porcelan/Sport/{PSportPage,PSportTabs,PSportSheets}.swift`, logic `ios/Boop/Sport/**`, stores
  `BoopCore/Sport/**` (cache-first, made in `RootView.swift:325`). Hosted by `Nap/NapView.swift:82`.
- Doors: `Nap/MaWall.swift:245`, `Nap/MaiPath.swift:219`, `Edzes/EdzesRoom.swift:590`, `Nap/AreaRoom.swift:53-89`, debug
  arguments; `Sport/SportPreview.swift` is also used by `RootView` and `EdzesTerv/PlanPreview`.
- Log sheet used at `Shell/ShellView.swift:105`, `PNaploPage.swift:286`, `PMaPage.swift:198`, `EdzesRoom.swift:401` (the last
  has no date input and prefills from tonight: step 1 gives the sheet a date, and the shown day's planned time and length).
- Gym history source: `GET /api/train/workouts?from&to` (`TrainClient`).
- **Traps.** Keep `SportStore.delivered()` and `.onAnyDayChange`; a slot's id changes on every save; the muscle card shows
  recovery when the server answers it, weekly load otherwise; A–B blocks: gym days come from `BlockDaysReader`, never the
  weekday alone; the schedule save recomputes the goal's calories.
- Tests that pin today's page: `PSportTextTests`, `EdzesFulBuilderTests`, `PEdzesTextTests`, `CaptureSheetTests`,
  `QuickSheetsWhenTests`, `BoopCoreTests/Sport*`.

## 10. Kész, ha…

- A sport is added on four days, and its hour changed on all four, with **one** save each; a day with its own hour keeps it.
- Two sports with different hours survive a Rutin approve unchanged (test on phone draft and server).
- A one-off event can be changed; another owner's cannot (integration test).
- The check on a past day logs that day.
- Every row of §5 is ticked against the Sport page inventory: reachable, or in the X list he agreed to.
- No door in the app leads to a missing page; swipe-back works from all five new pages.
- Empty (no sport, no gym, neither), loading, offline, failed-save and error states of each new page.
- Largest text, VoiceOver on every control (a day reads as one sentence with time and state), Reduce Motion.
- Cached week at once; smooth scroll on Előzmények with a year of rows; nothing added at launch.
- BoopKit and Boop tests, focused backend ITs + `ArchitectureTest`, codemap, docs lint; `boop-ios.md`, `train.md`, feature
  index, roadmap, decision row, `IZLES.md`.
- Merged, deployed, installed and walked through on his phone; no production data is changed by hand.

## 11. Builder check (2027-01-02)

A fresh agent read this against the code. It found twelve facts without a place, three rules that could not work (the week
count, the Rutin's kind and place, two sports at one minute) and five open questions. All are settled above, as my calls.

## 12. Left to the builder

Exact spacing, the drawing of the two marks per day, final wording within these meanings, and the session page's figure:
decided in the spike, which he sees before the build.
