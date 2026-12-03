# RPG app — first complete version: implementation plan

> **For agentic workers:** executed inline with superpowers:executing-plans in the session that wrote it (munkamenet:
> one piece of work, one session). Sonnet subagents only for bulky reading (row verification, long logs). Steps use
> checkbox (`- [ ]`) syntax. Every step ends merged to main (CLAUDE.md §Git Workflow, local `--no-ff`).

**Goal:** a second iPhone app, „Boop RPG”, that holds Boop's six areas (Edzés, Étel, Sport, Súly, Alvás, Energia)
with no functional difference, inside the approved living 16-bit world, on invented data until the account step.

**Architecture:** a one-time copy of Boop's app and kit at the copy point (#184) into `ios/Rpg*`, modules renamed,
its own identity and keychain group, the Napkelte kit swapped for `RpgDesign` (the approved kor-4 spike kit), a new
frame host that opens rooms directly (no Ma gate). Boop is never touched; later Boop function changes are carried
over per area (spec §5.5).

**Tech stack:** SwiftUI, Swift Package (RpgKit), Metal (living scenes), ActivityKit/WidgetKit (Lock Screen card),
AlarmKit, HealthKit read, Open-Meteo over URLSession, XCTest/Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-01-rpg-hat-terulet-design.md` (owner OK #198). Inventory:
`docs/superpowers/specs/2026-12-01-rpg-hat-terulet-leltar/`. Approved spike: `docs/design_2.0/prototypes/rpg-latvanyterv/kor-4/`
at `f4159f0d5` (owner OK 2026-12-03, „Jóváhagyom”). Bd: `mezo-r36n9.247` (series), `.247.2` (this session).

## Global constraints

- Nothing under `ios/Boop*`, `ios/BoopKit`, `ios/BoopLive`, `ios/BoopWidgets*`, `ios/BoopTests`, `backend/`, `api/`
  changes. Gate per step: `git diff --stat origin/main...HEAD -- ios/Boop* backend api` is empty.
- Invented data only (#172). No request to production or to Open-Meteo from tests; real clients blocked in test and
  demo builds. No sign-in before the account step.
- Never emoji, never „Mezo” in a visible string. Display name „Boop RPG” (working name).
- Never commit the owner's city, screenshots with real data, or health values (public repository).
- Look: only `RpgDesign` (kor-4 rules: dark glass panels, pixel world, Boop's scales for weight and reps, the area bar
  at the bottom inside an area, the check-in energy wheel stays). Napkelte look changes in Boop are never carried.
- Bundle ids: `io.mrkuhne.rpg`, `io.mrkuhne.rpg.widgets`, `io.mrkuhne.rpg.tests`; keychain group
  `$(AppIdentifierPrefix)io.mrkuhne.rpg.shared`. No App Group, no URL scheme, no push entitlement.
- Each area step: verify its whole inventory (#176) → copy/restyle → carry over Boop commits since the copy point →
  fix its defects with tests → simulator check against every row. A verification that changes what he sees goes back
  to him (spec §8); smaller finds are decided here and listed under „Eltérések a tervtől”.

## Review focus

1. **Cold start with a saved running workout, offline, no brief, no Health** → the workout reopens (`.261`, KER-077).
   Test in Task 1: `FrameHostTests.testSavedWorkoutReopensWithoutBriefOrNetwork`.
2. **Keychain isolation** → the RPG app never reads Boop's token or device id. Test in Task 1:
   `RpgKeychainTests.testUsesOwnAccessGroup` (the group string resolves to `io.mrkuhne.rpg.shared`).
3. **Any network call in a test or demo build** → refused before it leaves the process. Test in Task 1:
   `NetworkGuardTests.testDemoAndTestBuildsRefuseRealHosts` (APIClient, HealthLink, BackgroundSyncHost, weather).
4. **City empty, weather service down or slow** → no request before a city; on failure the scene shows „no weather”
   and no error page. Tests in Task 2: `WeatherStoreTests.testNoRequestWithoutCity`, `.testFailureFallsBackToClear`.
5. **A notification or Lock Screen route for a page that is not in the RPG app** → it opens the RPG frame (or the
   „ez a rész a Boopban van” line), never a blank screen. Test in Task 2: `RouteTableTests.testEveryBoopRouteHasATarget`.

---

### Task 0: Copy point and baseline

**Files:** none changed; results go into the spec §5.1 and this plan's header.

- [ ] Branch `feat/rpg-frame` from `origin/main`; write the copy hash into spec §5.1 and here.
- [ ] Check that the branch contains the merged RPG work: `git merge-base --is-ancestor b88a1b5c3 HEAD`. The spike branch
      `spike/rpg-kor-4` gets merged to main first, together with this plan (spike + docs only).
- [ ] Run Boop's tests at the copy point (`ios/README.md` lines 33 and 37), in the background, through `tail`. Record
      failures in `.247.2` notes. Known: `.182`, `.52`, `.95`. These are not copied as defects.
- [ ] Re-check the spec §9 pickup table with `bd show` (`.239` is closed and merged, so it is in the copy).

### Task 1: Frame — the copy, identity, frame host, safety (merge 1)

**Files:**
- Create: `ios/tools/rpg-fork.sh` copies `ios/BoopKit → ios/RpgKit`, `ios/Boop → ios/Rpg`, `ios/BoopLive → ios/RpgLive`,
  `ios/BoopWidgets → ios/RpgWidgets` and the six areas' tests into `ios/RpgTests`. It renames modules
  (`BoopAPI→RpgAPI`, `BoopCore→RpgCore`, `BoopShared→RpgShared`), drops `BoopDesign` (replaced in Task 2) and cuts the
  folders outside the six areas (`Evad` pages, `Penz`, `Level`, `Kezdolap`, `Nap` ring home, `Onboarding` except
  sign-in). Re-running it is idempotent; after the first run it is history and the copy is edited by hand.
- Create: `ios/Rpg.xcodeproj` (from Boop's pbxproj with paths and names rewritten; its own `Rpg` scheme),
  `ios/Rpg.entitlements`, `ios/RpgWidgets.entitlements`, `ios/Rpg-Info.plist`, `ios/RpgWidgets-Info.plist` (usage strings
  name „Boop RPG"), `ios/scripts/install-rpg-on-phone.sh` (Debug + demo mode, see Task 10).
- Create: `ios/Rpg/Frame/RpgRoot.swift` builds the per-user stores the way `RootView.updateLink` does, puts them in the
  environment and opens rooms directly; `ios/Rpg/Frame/RoomRoute.swift`.
- Modify (bundle-bound code): logger subsystems, the push registrar default id (registrar removed: no push),
  `RestEndSignal.route`, `TechniqueWebPlayer` origin, visible „Boop” app-name strings.
- Create: `ios/RpgKit/Sources/RpgCore/Network/NetworkGuard.swift`. One switch read by `APIClient`, `HealthLink`'s client,
  `BackgroundSyncHost`'s client and the weather client. It refuses every non-preview host when
  `ProcessInfo` says XCTest or the demo flag is on.
- Test: `ios/RpgTests/Frame/FrameHostTests.swift`, `RpgKeychainTests.swift`, `NetworkGuardTests.swift`.

**Interfaces (produced):**
- `enum RoomRoute: Hashable { case edzes(tab: String?), etel(tab: String?), sport, suly, alvas, energia, chat, capture(CaptureDoor), naploCatchUp, inBoop(String) }`
- `@MainActor final class RpgRouter: ObservableObject { func open(_ r: RoomRoute); func open(url: URL) -> Bool }`.
  `open(url:)` maps Boop's `boop://…` strings.
- `struct NetworkGuard { static var demo: Bool; static func allows(_ url: URL) -> Bool }`

- [ ] Run `rpg-fork.sh`; build `RpgKit` and `Rpg` until both compile (Napkelte calls compile against a temporary
      `RpgDesign` shim that re-exports the copied Napkelte kit. Task 2 swaps it).
- [ ] Settle the store list from KER (spec §4.6): keep `EvadStore`, `RitmusEnvironment`, `ReminderHub`, `RitmusRouter`,
      `MorningStore`; cut `PenzStore`, `LevelStore`, the Évad pages; decide `KapacitasStore` and the rest by the rule
      „a store a six-area page reads stays”. Write the table into the `.247.2` notes.
- [ ] Settle the notification list from KER (spec §4.4) the same way; no push registration.
- [ ] Write the three test files (Review focus 1–3); run them, and they fail.
- [ ] Implement `RpgRoot`, `RpgRouter`, `NetworkGuard`, own keychain group; run them, and they pass.
- [ ] Copied tests: `cd ios/RpgKit && xcodebuild test -scheme RpgKit-Package …` and `cd ios && xcodebuild test -project
      Rpg.xcodeproj -scheme Rpg …` are green apart from the Task 0 baseline failures.
- [ ] The app opens on the simulator in demo mode with invented data; Boop-untouched gate empty.
- [ ] Commit `feat(rpg): frame — copy at <hash>, own identity, rooms open without the Ma gate (mezo-r36n9.247.2)`, then merge.

### Task 2: World — RpgDesign, valley, scenes, weather, chat entry, „+”, notifications switch (merge 2)

**Files:**
- Create: `ios/RpgKit/Sources/RpgDesign/` from kor-4 `App/Kit.swift`, `Scale.swift`, the `AreaBar`, and the glyph atlas.
  Remove the Task 1 shim.
- Create: `ios/Rpg/World/` from kor-4 `World.swift`, `LivingView.swift`, `LivingScenes.swift`, `Living.metal` (compiled
  by the Xcode build into the default metallib), `art/living_*` into the asset bundle; `Data.swift`'s places and
  characters become `Place`/`Character` with routes (`RoomRoute`).
- Add: **Csillagvizsgáló** as a small building on the hill. A tap opens the „ez a rész a Boopban van” line (the owner
  agreed 2026-12-03; it has no owner while the Szkeptikus is out).
- Create: `ios/Rpg/World/Sky/SunTimes.swift` gives real sunrise and sunset from the city's coordinates (NOAA formula, no
  network). `ios/Rpg/World/Sky/WeatherStore.swift` uses the Open-Meteo geocoder once and the forecast with a 1 h cache.
  `ios/Rpg/Settings/CityField.swift` holds the city, stored on the device only. The credit line appears under the city field.
- Modify: notifications behind one main switch that starts off (#173); the rest-end signal stays outside the switch.
- Test: `WeatherStoreTests` (Review focus 4), `SunTimesTests.testBudapestJune21` (sunrise 04:46 ±2 min, a
  public reference city, not his), `RouteTableTests` (Review focus 5), `NotificationSwitchTests.testOffByDefaultRestEndStillScheduled`.

**Interfaces (produced):** `WeatherStore.current: Weather?` (nil means clear); `SunTimes.rise(for: Date, at: Coord) -> Date`;
`LivingState.hour` fed from the clock plus `SunTimes`; `.areaBar(_:badges:ask:tab:)` modifier.

- [ ] Tests first, then the code. Valley and all eight scenes run at 15:00, at night and in rain on the simulator,
      reduced motion gives a still picture, and the scenes stop when hidden (the `LIVING running 0` log).
- [ ] 30 fps on the heaviest scene (`LIVING stats` log ≥ 30 on the simulator, and Instruments on the phone in Task 10).
- [ ] Commit, then merge.

### Tasks 3–8: the six areas (one merge each)

The same loop for each, in this order: **3 Edzés** (EDZ, BLK; PLY already verified), **4 Sport** (SPT), **5 Súly**
(SUL), **6 Alvás** (ALV), **7 Energia** (CHK), **8 Étel** (ETA, ETB).

- [ ] **Verify the whole list first (#176):** a sonnet subagent checks every row of the area's inventory file against
      the copy-point code with `path:line` and marks it `✓`/`✗`/`new`. This plan keeps only the summary; the row files
      in the inventory folder are updated. A find that changes what he sees goes to him first, as a business decision.
- [ ] **Carry over:** `git log <copy>..origin/main -- ios/Boop/<area> ios/BoopKit/Sources/BoopCore/<area>`. Function
      changes are carried; look-only changes are not (spec §5.5).
- [ ] **Restyle:** swap `NK*`/`Hue` for `RpgDesign`; tabs through `.areaBar` (Edzés: Ma · Mezociklus · Gyakorlatok ·
      Előzmények, Vilma; Étel: Ma · Receptek · Kamra · Hét, Béni; Sport, Súly: their Boop tabs; Alvás: Ma · Hét ·
      Előzmények, Szunya; Energia: Ma · Check-inek · Minták, Derű). Edzés, Étel, Sport and Súly remember their tab;
      Alvás and Energia reopen on Ma.
- [ ] **Fix the area's defects, each with a failing test first:**

  | Step | Defects |
  |---|---|
  | 3 Edzés | `.251` (a write finds only its own workout; a refused start holds its group), `.250`, `.252`, `.253`, `.255` per #196 (old saved workouts still open), `.260`, `.262`, `.264`; one queue owner per app |
  | 6 Alvás / 7 Energia | `.249` path removed: no Health upload in the RPG app; values come from the server (Boop uploads) |
  | 9 (below) | `.263`; `.265`, `.266` in the frame if not already done in Task 1 |

- [ ] **Simulator check against every row:** largest text, VoiceOver labels, SE width, reduced motion, empty, loading,
      error and offline states. Evidence goes in `kor-5-evidence.md` in the shared notes folder, never in the repo.
- [ ] Gates: RpgKit and Rpg tests, `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`, and an empty
      Boop-untouched check. Commit `feat(rpg): <area> (mezo-r36n9.247.2)`, then merge.

### Task 9: Napló catch-up and the outside doors (merge 9)

- [ ] `NapokTab` + `NaploCatchUp` for the six areas, hosted in the Kert (journal lines, day ratings and the evening close
      stay out); `.263` fixed with a test.
- [ ] Every outside door (Évad, Átrendezés, Forma, evening close, one-line journal, Pénz, „+” Napló and Kiadás) shows
      the line „Ez a rész a Boop appban van.”; `RouteTableTests` covers each.
- [ ] Carry-over issue: Boop commits since each area's step, handled before calling the version done.

### Task 10: Whole app — check, docs, phone (merge 10)

- [ ] One full round against spec §14; a fresh review on the most capable model for the whole `ios/Rpg*` diff.
- [ ] Docs: `docs/features/rpg-ios.md` (new, 10 sections), feature index row, milestone, handbook page under
      `docs/boop-handbook/`, `_jegyek.json`, `_kiadasok.json`, `_dontesek.json`; then one Notion sync.
- [ ] **Phone (after his yes, below):** first the free-team limit test (Boop + widget + RPG + widget). If it does not fit,
      stop and ask him (paid team, or no Lock Screen card in one app). Then install the Debug build with demo mode, walk
      through it, and measure 30 fps with Instruments.
- [ ] Account connection: **not in this plan.** It needs its own yes after `.249` and `.251` are solved.

## Eltérések a tervtől

- Task 1: `RpgDesign` is Boop's design module renamed (no shim); Task 2 re-skins its `NK*` parts with the kor-4 kit, so
  every copied view switches look without touching its structure.
- Task 1: Alvás and Energia still open through the Nap host (`NapView`) until their steps (6, 7) settle the brief-room
  inputs; in demo mode the brief is always there. The other four areas open directly.
- Task 1: cut now — the Pénz and Levél folders, Boop's ring home and kit gallery, the weekly-review reminder; the Évad
  pages and `Kapacitas` stay until the Nap host is replaced (they are tied to the Ma wall). RpgCore keeps its Pénz
  models (data layer, unused).
- Task 1: the RPG app also uploads no calendar to the server (Boop does), same reason as Health (§5.6).
- Task 2: the world is its own SwiftPM module `RpgWorld` (art, Metal shader, kit, valley, places), not `ios/Rpg/World/`:
  the kor-4 names (`Section`, `Ring`, `C`…) clash with SwiftUI and the app; the app only sees `WorldHome`, `LivingState`,
  `WorldDoor`, `SunTimes`.
- Task 2: no four-tab bar; the valley is the one home and the settings button sits on it (profiles and quests are
  left out, spec §4.3).
- Task 2: weather is fetched in the demo build too (it is the owner's own city, not his account); tests never reach
  the network (`WeatherStore.allowed` follows `NetworkGuard.forceBlocked` / `RpgMode.testing`).
- Task 2: the Csillagvizsgáló is the spike's scope icon plus a sign on the hillside, no new art; a tap shows the Boop line.
- Task 2: the real sun moves the drawn sky by remapping real sunrise/sunset onto the scene's 6:30/18:30 keys
  (`SceneClock.sceneHour`); polar day/night falls back to the clock.
- Task 2: the valley's content is the six keepers (one row per area) and the Tábortűz card, not the spike's invented
  „today” cards and lanterns (no invented health numbers on the home).
- Task 2: the RpgDesign re-skin is limited to the ground colour, the card glass, the primary/secondary pill and the sky
  screen; each area's own restyle happens in its step (3–8). Sheets keep their painted header until then.
- Task 2: the weekly review and evening close notifications open the „Boopban van” line (those flows are in Boop);
  `WeeklyReviewTests` follows.
- Task 3: one queue owner per app (spec §7) — the background reminder actions write into the live app's queue when it
  runs for the same folder (`HeadlessContext.Parts.outbox`), else into a keep-only queue that the app sends later.
- Task 3: `.251` keeps each started workout's template day on the phone (`WorkoutRefTemplates`, one small key per
  workout), so a queued write after a relaunch reaches only its own workout; old queued writes without one keep the old
  lookup. A refused start holds the rest of its workout in the queue (not lost, not sent).
- Task 3: the area bar's last button stays „Boop” and opens Boop's chat, not the spike's „Vilma” (spec §4.3, #174: the
  characters' voices wait for the game layer). The bar, its tabs and the remembered tab were already the shared kit's.
- Task 3: the raised „+” stays over the rooms above the area bar, as in Boop (spec keeps „+” on every page); the
  spike hid it in rooms — listed for the owner with the other small visible differences at the end.
- Task 3: inventory corrections — EDZ 36 rows and BLK 4 rows fixed against the copy, new rows EDZ-316..324 and
  BLK-440..443. The Napló „as planned” door (EDZ-311) is left to step 9 with the Napló catch-up.
- Task 3: the valley's „Völgy” heading stays at the standard text size (largest sizes made it cover the
  Csillagvizsgáló); everything below it still grows. Large-text nits copied from Boop (area-bar labels shorten,
  two eyebrows cut) are left as Boop has them.
- Task 4: Sport inventory — 225 of 242 rows ✓, 9 rows corrected, 6 new (SPT-396..401). Three texts reworded in the RPG
  copy: the leg-day hint no longer promises a one-tap „Könnyítés” (it exists in neither app), and the two „a kondi
  napjait az Évadban” lines say the Évad is in the Boop app. The Ma wall / Kezdőlap rows (SPT-385, 388, 400) are
  replaced by the world doors (spec §4.1). The watch wording stays: the Apple Watch records the session and Boop sends
  it to the server, so the RPG app shows it.
- Task 4: at the largest text the Ma „A napod” timeline labels overlap and the Hét load-card header breaks mid-word —
  copied unchanged from Boop, filed as its own issue for both apps. Reduced motion for the scenes could not be switched
  on the simulator reliably; checked on the phone in Task 10.
- Task 5: Súly inventory — 89 rows ✓, 2 corrected, 5 new (SUL-190..194); the ✗ rows are the cut parts (home ring,
  Évad, Forma, no Health upload). Fixed: the room now re-reads after a weigh-in queued on the phone and on return to
  the app — Boop did both from its home ring, which the RPG app does not have. The goal row and four Súly texts say the
  Évad is in the Boop app. Two compiled-but-uncalled Health upload paths (`BackgroundSyncHost.syncIncremental`,
  `HealthSync`) are removed or guarded in step 6 with `.249`. The other areas' refresh signals that Boop's home ring
  carried (meal drafts) are checked in their steps.
- Task 5 evidence gap: demo mode keeps no new weigh-in (it only queues), so the re-read cannot show a new value on the
  simulator; the chain is checked in code (`captureWeight` and the server confirm both bump `weightTick`, the room
  re-reads on it). Live proof needs the connected account (not in this plan). Large-text stat truncation added to
  mezo-r36n9.283 (Boop has the same).
- Task 6: Alvás inventory — 98 rows ✓, 16 ✗ (the cut Évad/Ma-wall parts and the four fixed below), 6 new
  (ALV-200..205). Fixed in the RPG copy: the room shows whenever the server has a brief, even if Health was never
  linked on this phone (Boop uploads it, spec §5.6) — before, the not-connected page hid it; the bedtime toggle says the
  app's notifications are off instead of silently arming nothing (#173); the denied text names „Boop RPG”; the Pulzus
  door in the brief opens its room (the tap did nothing when Alvás was opened from the valley). `.249`: the background
  wake-up no longer reaches the Health upload path, and the connect flow ends after the permissions instead of waiting
  on a backfill that never runs; tests pin both (`NoHealthUploadTests`).
- Task 6: the room still opens on Ma every time and some „hamarosan” toasts remain — both as in Boop and in the plan.
- Task 7: Energia inventory — 111 of 128 rows ✓, 16 ✗ (the cut Ma-wall parts and the Napló catch-up left to step 9),
  1 corrected, 10 new (CHK-200..209). Fixed in the RPG copy: the Check-inek tab names the rounds in Hungarian (it
  showed „morning”, „midday” — Boop has the same slip, filed with the Boop issues); a round saved since the morning
  brief (here or in Boop) clears the „kérdezek” mark at once; Energia merges the server's day itself (Boop did it on
  its Ma page), so Boop's check-ins show on the curve; the breathing card no longer points at a Ma page; with no brief
  yet the room's own colour and name wait for it or offer a retry, instead of Boop's „Kösd össze az Egészséget”.
- Task 7: reminders and the main switch (#173) — iOS asks for notification permission when he turns the switch on,
  not after his first check-in with the switch off; turning it on re-plans at once; the Emlékeztetők page says while
  the switch is off that nothing rings from here; the evening close is not scheduled (it lives in Boop).
- Task 7: §5.6 applied to the check-in — the RPG app sends no watch snapshot (pulse, HRV, steps, sleep) with a
  check-in, and the detail leaves the „AZ ÓRÁD EKKOR” row out when there is none (Boop's check-ins keep theirs).
- Task 7: the Emlékeztetők page drops the „Zárjuk le a napot” row (it would not ring here). Demo mode still shows
  invented watch values on a check-in (the preview environment); the live wiring sends none. Large-text breaks in
  Energia are the shared kit's, as in Boop — added to mezo-r36n9.283.
- Task 8: Étel inventory — ETA 257 of 266 rows ✓, 9 ✗, 1 corrected, 8 new (ETA-910..917); ETB 277 of 284 ✓
  (42 of them corrected for Boop's later restyle), 7 ✗, 7 new (ETB-900..906). Every Étel file is line-identical to
  Boop. The refresh signals Boop's home carried are not lost: the room listens to the meal-draft and „+” meal ticks
  itself. Fixed in the RPG copy: reminder rows (supplements, the Emlékeztetők page) say the app's notifications are off
  instead of looking armed, and iOS is not asked for permission while the switch is off; the room re-reads the day on
  return to the app (Boop's home did that); the camera and calendar hints name „Boop RPG” in the iPhone settings; the
  menu and the skip-undo texts say the season and the Átrendezés are in the Boop app; Hét without a season says where
  the menu and the list come from.
- Task 9: Napló catch-up and the outside doors — the Kert gets a „Napló” card (a new valley door) that opens the
  Napló days with the catch-up only; the day detail drops the closed-day card and the journal lines, the day list drops
  the rating word, and the catch-up block drops „Lezárom a napot” and hides itself when nothing is left to catch up.
  The gym catch-up now ends with a toast (.263), and the app trims cached data older than 30 days at launch (.266).
  .265 does not apply: the Ma-wall phases it fixes are not reachable in the RPG app. The „+” Napló entry opens the
  „a Boop appban van” page (Kiadás already did); `RouteTableTests` covers the Napló door, Évad / Forma / Pénz / Levél,
  the evening close and the weekly review.
- Task 10: fresh review on the most capable model — no Health path, no route crash, Boop diff empty. Fixed: turning
  the main switch off now takes the armed alarms down and no alarm permission is asked while it is off; turning it on
  arms his reminders at once; the evening round never counts as due in Energia (it is Boop's evening close); the
  widgets, the workout Live Activity and the install-expiry warning name „Boop RPG” (the warning stays behind the main
  switch, #173). Three minor or unreachable finds went to their own issue. `ios/scripts/install-rpg-on-phone.sh` was
  written here (step 1 had not). Phone: Boop, Boop RPG and the old health probe all fit on the free team; the valley
  holds 58–60 frames per second on the phone (Instruments, 10 s, no hitches).

## Amire most adsz engedélyt

| # | Mit | Miért |
|---|---|---|
| 1 | Új appnevek a telefonhoz: az RPG app, a zárolt képernyős kártyája és a tesztjei saját azonosítót kapnak | e nélkül nem lehet a Boop mellé telepíteni, és a Boop marad érintetlen |
| 2 | A tíz lépés mindegyike kérdés nélkül bekerül a fő ágba, ahogy elkészül, és a próbaváltozat is bekerül, a tervvel együtt | így nem áll meg a munka; a Boopot egyik lépés sem érinti |
| 3 | A végén telepítés a telefonodra, kitalált adatokkal: előbb egy próba arra, hogy elfér-e négy app az ingyenes fiókon | hogy végig tudd nyomkodni |
| 4 | Ha nem fér el: akkor megállok, és megkérdezlek (fizetős fiók vagy egy kártya elhagyása) | ez pénz vagy funkció, a te döntésed |

Nem kérek engedélyt, mert ebben a tervben nincs: a fiókod összekötése (külön igen kell rá, a két Edzés-hiba javítása
után), szerver- vagy adatbázis-változtatás, élesítés, költés.
