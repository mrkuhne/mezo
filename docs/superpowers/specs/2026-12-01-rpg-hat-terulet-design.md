# RPG app — the first complete version (six Boop areas in a living 16-bit world)

**Issue:** `mezo-r36n9.247.2` (series `mezo-r36n9.247`) · **Date:** 2026-12-03 · **Status:** approved by the owner 2026-12-03 (decision #198)
**Inventory (parity list):** [`2026-12-01-rpg-hat-terulet-leltar/`](2026-12-01-rpg-hat-terulet-leltar/README.md) ·
**verified rows:** [`ELLENORZES.md`](2026-12-01-rpg-hat-terulet-leltar/ELLENORZES.md) ·
**look so far:** [`rpg-latvanyterv/README.md`](../../design_2.0/prototypes/rpg-latvanyterv/README.md)

Items marked **(call)** are our calls, not owner decisions; the owner may overrule any of them with the spec OK.
Items marked **(draft)** rest on inventory rows that are not verified yet (decision #176).

## 1. Why

The owner finds logging boring and wants a life game: „nem volt egy játékként kezelve, hanem akkor is egy logolós app
volt az egész” (the old points world, #159). Boop stays as it is; a second app on the same phone tries the game. Its
first complete version gives him everything he logs today (#167: „funkciókban nem szeretnék semmit kihagyni, semmi
eltérést”) inside a living 16-bit world with seven characters, so that the game layer (#197) can be built on it next.

## 2. Goals, non-goals, anti-goals

**Goals.**
- The six areas Edzés, Étel, Alvás, Súly, Sport and Energia (#171: all of it, as „Check-in”) with every sub-page and
  every function of Boop, the dynamic menu bar included; during a workout everything works 100 % as now (#167).
- A living world: a valley with one place per area, the seven characters walking in it (#169), light and time of day
  from the clock and real weather from the city he types in (#164, #166, #170).
- The clean dark interface over pixel scenes (#162); Boop's page structure stays (#167).
- Boop's current chat (#174), notifications behind a main switch that starts off (#173), and the Napló's catch-up for the
  six areas (#182).

**Non-goals (later, each with its own spec or decision).** The game layer: quests, rewards, lanterns, character sheet,
statistics (#197). The characters' own voices (#161, #174). Évad with the weekly review, Átrendezés, Forma, the evening
close (#182). Pénz, Levél, Élet. A Watch app. Home-screen widgets **(call)**. Server changes. Connecting his account
(#172, separate yes).

**Anti-goals.** Any change to Boop (#159, #184). Copying a known defect of Boop (#183). A functional difference inside
the six areas that no decision allows. Motion that moves or dims numbers on logging screens. A request to the weather
service before he has entered the city, or the city in the repository, a log or a commit. Real data in tests.

## 3. Owner decisions this spec rests on

| # | Decision |
|---|---|
| 159 | A separate app next to Boop; Boop untouched; Boop's one voice and no-levels rule still hold in Boop. |
| 160 | 16-bit, warm colours; logging works as in Boop today (the workout player's controls stay); no battle screen. |
| 161 | A cast you can talk to, each with a function (their own voices come later, #174). |
| 162 | Pixel art for the world; a clean dark interface (Sleep Cycle-like) for text, menus and navigation. |
| 164 | Weather from the city only; he types it in; no GPS or location permission. |
| 166 | The living Kantin is approved: light, time of day, weather, layered depth, walking cast. |
| 167 | Six Boop areas, complete, no functional difference, menu bar included; the original structure stays. |
| 169 | Seven characters: Boop (whole day), Béni Étel, Vilma Edzés, Mocor Sport, Szunya Alvás, Derű Check-in, Ambrus Súly. |
| 170 | Open-Meteo, straight from the phone; credit shown; no request before the city is entered. |
| 171 | „Check-in” means the whole Energia area (Ma · Check-inek · Minták). |
| 172 | His own account, later: invented data until the checks are done and he says yes separately. |
| 173 | Every notification is built, behind a main switch that starts off; the rest-end signal always works. |
| 174 | Boop's chat as it is today comes first; tapping a character opens its area. |
| 176 | Every area's whole list is verified right before that area is built. |
| 182 | From outside the six areas only the Napló's catch-up comes; other doors say the part is in Boop. |
| 183 | Boop's confirmed defects are fixed in the RPG app only (also defects found later). |
| 184 | A separate copy of the six areas at one Boop version; Boop is not touched. |
| 196 | After a swap the new exercise gets its own special last set even if the old one's was done. |
| 197 | The game layer comes after the first complete version, with its own spec. |

## 4. What the first complete version contains

### 4.1 The world

- **The valley** is the home page: the round-3 map with its places. Tapping a place opens its scene; tapping a
  character, in the valley or in a scene, opens its area (#174); tapping Boop opens the chat.
- **Places and owners (call, from round 3 and #169):** Vaskohó → Edzés (Vilma); Kantin, with the Piac → Étel (Béni);
  Homokpálya → Sport (Mocor); Otthon → Alvás (Szunya); Kert → Energia (Derű; it also holds the Napló catch-up);
  Hajnaltorony → Súly (Ambrus; in round 3 it held the Évad, which stays out); Tábortűz → Boop and the chat. The
  Csillagvizsgáló has no owner while the Szkeptikus is out (#169), so it is not on the map.
- **Living scenes:** every place is built with the approved Kantin recipe (#166): layered art in neutral light, the
  clock's hour, the weather, light that the furniture and people block, idle and walk frames, layered depth. #166
  covers only the Kantin: the valley and the six other scenes are new art and need his OK in the spike (§5.4). Real
  sunrise and sunset for his city replace the made-up 6:30 and 18:30, which also changes the approved Kantin **(call)**.
- **Weather:** a city field in the app's settings. No request before he fills it. Open-Meteo's geocoder turns the city
  into coordinates once, then the forecast is read with a cache; the credit line is shown; failures fall back to „no
  weather” without an error page.
- **Stops when not seen**, reduced motion shows one correct still picture, Low Power Mode lowers the rate (as the
  Kantin does).

### 4.2 The six areas

- **What comes:** everything in the inventory for Edzés (PLY, EDZ, BLK), Étel (ETA, ETB), Alvás (ALV), Súly (SUL),
  Sport (SPT) and Energia (CHK), plus the frame rows (KER) they need, at the copy point (§5.1) rather than at the
  inventory's pinned commit. Draft counts on 2026-12-01: 2224 row IDs, 437 verified (the workout flow).
- **How each area opens:** from its place, from its character, from „+” and from a notification. Each area keeps its
  own menu bar (`NKAreaBar`: tabs, badges, the optional Boop item). As in Boop, Edzés, Étel, Sport and Súly remember their
  tab (`@SceneStorage`), and Alvás and Energia reopen on Ma. That this bar is what he calls the dynamic menu bar is our
  reading; the spike shows it to him.
- **The workout:** the player, rest, special sets, three questions, swap, briefing, minimise, the Lock Screen card and
  its buttons, the rest-end signal, the ceremony; every start, finish and restore route of the verified flow (README
  „The workout flow”). Weight and reps keep Boop's scales; round 3's wheels were a deliberate difference that #167 no
  longer allows. Full screen is allowed (#167).
- **„+” (quick log), door by door** (Boop's `CaptureSheet`):

  | Door | In the RPG app |
  |---|---|
  | Étkezés card with Fotó, Szöveg, Vonalkód, Recept, Kamra, Ital; the text field | as in Boop |
  | Víz, Kiegészítők, Edzés indítása, Sport, Súly, Check-in, Alvás (manual night) | as in Boop |
  | Napló („egy sor, bármikor”, the one-line journal sheet) | outside the six areas: the „in Boop” line (#182) |
  | Kiadás (Pénz) | the „in Boop” line (#182) |
  | Emlékeztető | as in Boop, together with the Emlékeztetők page (§4.4) **(call)** |

### 4.3 Chat and characters

The chat is Boop's chat page as it is today (#174), reached from Boop at the Tábortűz and from the „Kérdezd meg
Boopot…” rows of the areas. A tap on any other character opens its area (#174). Round 3's character profiles and their
example questions are left for the game layer and the characters' voices (#197) **(call)**: an empty profile and a
pre-filled chat question would be new behaviour with nothing behind it yet.

### 4.4 Notifications

Built and scheduled by the RPG app, behind one main switch that starts off (#173); the rest-end signal of a running
workout always works. **(draft: the exact list comes from KER's verification in the frame step)**

| Notification | In the RPG app |
|---|---|
| The six areas' reminders (meal windows, supplements, check-in, workout, and the others `RitmusReminders` and `ReminderHub` schedule for them) | built, behind the switch |
| Alarms (AlarmKit) for those reminders | built, behind the switch |
| Rest-end signal and the workout's Lock Screen card | always on |
| Evening-close reminder, weekly-review reminder, the Ma wall's notifier | not built: their pages are outside the six areas (#182) |
| Remote push from the server | not registered **(call)**: the free team cannot receive it, and it would double Boop's pushes once the account is connected |

Every route a notification carries (Boop's `boop://…` strings, read from the notification and `.onOpenURL`) gets a
target in the RPG frame or is dropped with its notification. Because the areas depend on Boop's reminder store
(`ReminderHub`), the Emlékeztetők page comes along so that he can see and change these reminders **(call)**.

### 4.5 Outside the six areas (#182)

The Napló's catch-up comes along: Boop's Napló day list (`NapokTab`) with its catch-up actions (`NaploCatchUp`, for
example „Edzés pótlása”) for the six areas, hosted in the Kert. The day list's journal lines, the day ratings and the
evening close stay out. Every other door that leaves the six areas (Évad, Átrendezés, Forma, the evening close, the
one-line journal, Pénz) shows one line saying the part is in Boop. There is no jump to Boop: Boop registers no URL
scheme. A newly found linked part is shown to him before it is built.

### 4.6 The frame host (what replaces Boop's Ma page)

In Boop every room except Évad opens as a drill-down of the Ma page (`NapView` → `MaiView`), only when the morning
brief has loaded and Health is connected (`napScreen`, KER-077). The workout's restore path goes through the same gate.
The RPG frame replaces this:

- **One root** builds the per-user stores exactly as `RootView.updateLink` does and puts them in the environment; the
  places, characters, „+” and notifications open the rooms directly, not through `MaiView`.
- **The gate goes** (`.261` and KER-077, a defect under #183): a room opens without a brief, without Health and
  offline, with Boop's own empty, loading and offline states. A saved running workout always reopens.
- **Alvás and Energia** are Boop's generic `AreaRoom`, which needs the brief, `MorningStore`, the Ma context and the
  proposal desk: the frame keeps `MorningStore` as a data source and supplies the smallest context `AreaRoom` needs
  **(draft: the exact inputs come from ALV and CHK verification)**.
- **Stores behind the areas.** A store that a six-area page reads stays as a data source without its own page; a store
  read only by pages outside the six areas is cut. Known now: `EvadStore` stays, because Étel's earlier lists, menu
  and recipe rows and Edzés's new-block days read it; `RitmusEnvironment`, `ReminderHub`, `RitmusRouter` and
  `MorningStore` stay; `PenzStore`, `LevelStore` and the Évad pages are cut. `KapacitasStore` and the rest are settled
  in the frame step from KER **(draft)**. Nothing the six areas show may disappear because a store was cut (#167).

## 5. How it is built (#184)

### 5.1 The copy point

**(call)** The copy is taken from `origin/main` at the start of build step 1, its hash written into this spec and the
plan. **Taken 2026-12-03 at `aef5698f3`** (iOS identical to `1bb898e3e`); baseline Boop test failures: BoopKit
`SportTests.anOfflineLogIsSentOnceOnReconnect`, app `EtelStoreTests.alarmTickOnAnEarlierDayFilesItThereAndLeavesTodaysRing`. Today that would be `9bd2faa55` (2026-12-03), which already holds the meal page and its colour series (`.227`,
`.229`), per-day records (`.235`), technique videos (`.234`), the safe and festive workout close (`.240.4`, `.6`,
`.7`) and the duplicate-save guard (`.248`, `.216`). Since the inventory's pin, the area folders that changed are
Edzés, EdzesTerv and Étel (with BoopCore Train and Etel and the Napkelte kit); Nap, Suly, Sport, Ritmus, Capture,
Shell and Kezdolap have no commits. Frame files also changed: `BoopApp.swift`, `RootView.swift`,
`Connect/PreviewTransport.swift`, BoopCore `Session.swift` and `APIClient.swift`, and the OpenAPI contract.
The verified workout rows are re-checked only where their cited files changed between the pin and the copy point.
CI runs no iOS tests, so the copy point's BoopKit and Boop tests are run locally first; open test failures
(`.182`, `.52`, `.95`) are recorded, not copied as defects.

### 5.2 Where it lives (call)

`ios/Rpg/` (app), `ios/RpgKit/` (the copy of BoopKit with modules renamed `RpgAPI`, `RpgCore`, `RpgShared`, and the
design module replaced by `RpgDesign`), `ios/RpgLive/` and `ios/RpgWidgets/` (the Lock Screen card only),
`ios/RpgTests/`, `ios/Rpg.xcodeproj` with its own scheme. The OpenAPI contract file is copied with the rest; a
later contract change is carried over like any other change (§5.5). Nothing under `ios/Boop*`, `backend/` or `api/`
changes.

### 5.3 Identity

New bundle identifiers for the app, its widget extension and its tests (each needs his yes in the plan). No App Group,
no URL scheme. Display name **„Boop RPG” as a working name (call)**: „Boop” stays the character's name, never „Mezo”.

- **Keychain:** the code names no access group, so items land in the first group of the entitlements. The RPG app and
  its widget extension get their own entitlements file with their own group, so the sign-in, the device id and the Lock
  Screen snapshot are never shared with Boop. The Lock Screen card's buttons (`WorkoutActivity`, `WidgetIntents`) call
  the server through that keychain and are checked in the second app.
- **Capabilities and usage strings** (rewritten to name the RPG app): HealthKit read (no write, background delivery
  only if Health upload is ever added), calendars (Energia), camera (meal photo and barcode), microphone and speech
  recognition (where the six areas use them), local notifications, AlarmKit, Live Activities. No push entitlement (§4.4).
- **Bundle-id-bound code** to rewrite: logger subsystems, the push registrar's default id, `RestEndSignal.route`,
  `TechniqueWebPlayer`'s origin (built from the bundle id), and every visible text that names Boop as the app.
- Signing follows `ios/scripts/install-on-phone.sh` with an RPG copy of the script (see §5.7 for the build kind).

### 5.4 The look

The round-3 kit (`kor-3/App/Kit.swift`: type, icons, glass, blur wheel, scene page) and the living Kantin code
(`Living.metal`, `LivingView.swift`, `LivingWorld.swift`) become `RpgDesign` and the world. The copied area views keep
their structure and switch from the Napkelte kit to `RpgDesign`. **Before the plan, a simulator spike gets his OK
(owner gate 2):** the living valley and the six new living scenes (Vaskohó, Homokpálya, Otthon, Kert, Hajnaltorony,
Tábortűz; the Kantin is approved), Edzés Ma with its menu bar, the player's set and rest pages with Boop's scales, the
meal entry and draft, Alvás Ma, the check-in, with invented data, at the largest text size, on the smallest iPhone and
with reduced motion. The other pages follow the approved spike's rules without a separate OK; small visible differences are
listed in the final report (munkamenet §Verification).

### 5.5 Carrying Boop changes over

After the copy point Boop keeps changing. **(call)** At the start of each area's step the builder lists Boop's commits
since the copy point that touch that area. A change that alters **function** inside the six areas (a feature, a fix, a
contract change) is carried into the RPG copy in that step, unless it conflicts with #183 or #196. A change of
**look only** (for example the Étel colour series) is never carried; the RPG app has its own look. Changes after an
area is finished are collected in one carry-over issue and handled before the first complete version is called done.

### 5.6 Defects (#183, #196)

| Defect | In the RPG copy |
|---|---|
| `.251` later writes can reach another workout | fixed: a write looks up only its own workout; a refused start holds its group |
| `.249` a Health upload can blank values; sleep window deletes others' nights | **(call, a functional difference from Boop that he must hear)** the RPG app uploads no Health data in this version: Boop stays the only uploader, and the RPG app shows the sleep, pulse and other Health values Boop sent to the server. The RPG app still asks for Health read access where its pages read the phone directly. Consequence: if Boop is not opened (or does not upload in the background), Alvás and Energia in the RPG app show older data. This removes the RPG app's path to `.249`; the server-side fix of `.249` stays its own issue for Boop (#183) |
| `.248`, `.216` duplicate saves | already fixed at the copy point (PR #694); copied |
| `.250`, `.252`, `.253`, `.260`, `.261` (with the KER-077 gate), `.262`–`.266` | fixed in the copy, each with a test |
| `.255` swap and the special last set | fixed per #196; old saved workouts still open |
| two queues over one `queue.json` (not filed) | not copied: one queue owner per app |
| defects found while verifying an area | filed, and fixed in the copy in that area's step (#183) |

`.249` and `.251` must be solved before his account is connected, in any case.

### 5.7 Data and safety while building

Building and testing use invented data only (#172). Tests and the simulator never reach the production server:
the copied preview transports cover the areas, and every real client is blocked in test and demo builds: `session.client`
stays real in Boop's previews, and `HealthLink` and `BackgroundSyncHost` build their own clients from the keychain, so
this is new code. No sign-in until the account step. The weather request starts only after the city is entered and is
blocked in tests.

**On the phone before the account step (call):** Boop's invented-data mode exists only in Debug builds, while the install
script builds Release. The RPG app is installed as a Debug build with the demo mode switched on, so he can walk through it
with invented data. The chat and anything that needs the server's AI cannot be walked through before the account is
connected; they are checked on the simulator with the preview transports.

No screenshot with real data, no city and no health value is ever committed (public repository).

## 6. Order of work

Steps are mergeable units; each area step is: verify the area's whole list (#176) → copy and restyle → carry over
(§5.5) → fix its defects → tests → simulator check against every row.

0. **Spike** (§5.4), owner OK. Then the plan, owner OK.
1. **Frame:** copy at the copy point, rename, own identity, the frame host without the Ma gate (§4.6), the store and
   notification lists settled from KER, compiles and its copied tests pass, network blocked in tests and demo builds,
   the app opens on invented data. **First thing on the phone:** whether Boop, its widget extension, the RPG app
   and its extension fit the free team's limit (see §8).
2. **World:** the valley, the places, the characters, living scenes, time and weather, the city field, the chat
   entry, „+”, the notifications switch.
3. **Edzés** (workout flow already verified; the rest of EDZ and BLK verified here).
4. **Sport**, 5. **Súly**, 6. **Alvás**, 7. **Energia** — unchanged in Boop since the pin, so they move fastest.
8. **Étel** last: it changed most, `.239` is still in a branch and the meal-log ceremony of `.240` is still to come.
9. **Napló catch-up and the outside doors.**
10. **Whole app:** one full check against the Kész list, docs, merge, install on the phone. Connecting his account is
    a separate yes after `.249` and `.251` are solved.

## 7. States and quality bar (playbook §9)

Largest Dynamic Type sizes and VoiceOver labels on every control; smallest iPhone width; reduced motion; empty,
loading, error and offline states of every page as Boop has them; cached content first, fresh data behind it; no heavy
work at launch; the scenes pause when not seen and hold 30 frames a second on the heaviest page; white text readable
in every hour and weather; never emoji; never „Mezo”.

## 8. Risks

- **Late finds (#176):** only the workout flow is verified. Verifying another area can turn up rows or defects that
  change its step, its order or its size. The plan names this; a very large change goes back to him.
- **Free team limit (unchecked):** a blog says three apps per phone on the free team. Boop, its widget extension, the RPG
  app and its extension may be four. If it does not fit, he chooses before the plan OK: the paid team (`.19`, already a
  yes in #3) or no Lock Screen card in one app. On the free team the RPG app must also be reinstalled every 7 days, as
  Boop is now.
- **Drift:** two copies of about 60 000 lines; Boop's later function changes need carrying (§5.5).
- **Shared server:** both apps write to one account once it is connected: a running workout and unsent entries stay in
  the app they were made in (#172).
- **Size:** the six areas are large (Edzés and Étel alone are about 27 000 app lines); the plan is long.

## 9. Boop work in progress and the pickup rule

| Work | State on 2026-12-03 | Pickup |
|---|---|---|
| `.229` Étel colour and life | merged; phone walkthrough pending | look only, not carried |
| `.227`, `.245` meal page | merged | in the copy |
| `.239` meal from „+” shows without reload | branch `claude/plus-meal-reload-release`, not merged; it also touches `RitmusEnvironment` and `ShellView` | carried in the Étel step if merged by then (its frame part into the RPG frame), else built into the copy as a fix (#183) |
| `.235`, `.234`, `.240.4`/`.6`/`.7`, `.248`/`.216` | merged | in the copy |
| `.240` rest (`.240.5`, the meal-log ceremony) | still to come | carried by §5.5 |
| `.230` corner buttons miss taps (shared kit) | diagnosis only | the RPG kit is new; checked in the spike and every step |
| `.125`, `.113`, `.114`, `.237`, `.238`, `.242`, `.243` | planned | carried by §5.5 if they land; `.242`/`.243` readability is covered by §7 anyway |
| `.182`, `.52`, `.95` Boop test failures | open | recorded at the copy point (§5.1) |

The facts in this table come from a subagent report and `bd show`; the builder re-checks each one at the copy point.

## 10. Prior art

Shared notes `rpg-leiras-kutatas.md` (2026-12-01, mostly search snippets). Brands built from one codebase usually keep
one shared logic layer with thin app targets; we copy instead (#184), which trades drift for Boop's safety. Two apps on
one phone each ask for Health permission and schedule their own notifications, so one owner per notification
(#173) and one Health uploader (§5.6). The free team allows App Groups, HealthKit, keychain sharing and local
notifications, but not remote push, and profiles last 7 days. Animated scenes: one shared clock, pause when hidden,
still frame for reduced motion, lower rate in Low Power Mode, measure on a device. Open-Meteo: free for private use,
no key, geocoder included, credit required, logs kept 90 days.

## 11. Codebase terrain

Shared notes `rpg-leiras-kodfelderites.md` (pinned commit). BoopCore (about 29 000 lines) holds the network, models
and queues and has no UI, but the stores and rules the screens observe live in the app target (`EdzesStore`,
`EtelStore`, `MealComposerModel`, `EtelLogic`), so the copy takes the app folders too. The rooms open through
`NapView` → `MaiView`; Alvás and Energia are the generic `AreaRoom`; the check-in is a cover from `Ritmus`. The areas
need `RitmusEnvironment` (it also owns the chat and the calendar), `ReminderHub`, `RitmusRouter` and `EvadStore`; the
RPG frame keeps or cuts each by the rule in §4.6. Views use the Napkelte kit by name (`NK*`, `Hue`), with no theme layer. The
JWT and device id sit in the default keychain group, so the RPG app needs its own. `BoopLive` compiles into the app and
the widgets. Energia reads the phone's calendar (`CalendarKitReader`), so the RPG app asks for calendar access (#171).

**Tests to copy:** BoopKit's `BoopCoreTests` (Train, Etel, Sport, Suly, Ritmus, Health, Evad as a data source) and
`BoopSharedTests`; the app tests of the six areas (`ios/BoopTests` Edzés, EdzesTerv, Étel, Sport, Súly, Ritmus, the
ceremony, the reminders). `BoopDesignTests` and the tests of the Ma page, the Nap host, the ring home, Pénz, Levél and
the Évad pages are not copied; the RPG frame and kit get their own tests. The exact list is made in build step 1.

## 12. Assumptions and our calls he must hear

1. The dynamic menu bar is `NKAreaBar` (shown to him in the spike).
2. **The RPG app uploads no Health data; Boop stays the uploader** (§5.6): a functional difference, older sleep and pulse
   data in the RPG app when Boop has not uploaded.
3. **Home-screen widgets stay out** (Boop has day widgets); the workout's Lock Screen card comes.
4. **The Emlékeztetők page and „+” Emlékeztető come along** with the six areas' reminders (§4.4).
5. **Character profiles wait for the game layer**; a tap on a character opens its area (§4.3).
6. Hajnaltorony hosts Súly; the Csillagvizsgáló is left off the map; real sunrise and sunset also change the Kantin.
7. The copy point is `origin/main` at build step 1.
8. „Boop RPG” is a working name; he may rename it any time.
9. Round 3's on-purpose differences (wheels, deep sleep at the bottom, the journal tab) are dropped inside the six areas.
10. The phone gets a Debug build with invented data before the account step; chat and server AI are not walkable then.
11. No remote push in the RPG app.

## 13. What the plan will ask permission for

New bundle identifiers; installing a Debug build with invented data on his phone (the free-team limit test first); the
paid team if the limit hits; the final merge; connecting his account later, as its own yes. No production data change
and no server deploy are expected.

## 14. Kész, ha…

- [ ] Spike approved; every page follows it; small differences listed with pictures.
- [ ] Every inventory row of the six areas verified before its area was built, and checked in the RPG app on the
      simulator; every workout start, finish and restore route works.
- [ ] Every defect of §5.6 fixed with a test; old saved workouts still open.
- [ ] No request to production or the weather service from tests; the city never in the repository.
- [ ] Largest text, VoiceOver, smallest iPhone, reduced motion, offline, empty and error states on every touched page;
      scenes pause when hidden and hold 30 frames a second.
- [ ] Boop untouched (`git diff` shows nothing under `ios/Boop*`, `backend/`, `api/`).
- [ ] RpgKit and Rpg tests, doc lint and a fresh review green; docs, handbook page and one Notion sync done.
- [ ] Merged, installed on the phone and walked through with invented data; the account connected only after his yes.
