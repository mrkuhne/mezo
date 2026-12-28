# Átépítés — Zárás: the new look becomes the only look (Atlas · Porcelán)

> bd `mezo-r36n9.421.76` (preparation) · epic `mezo-r36n9.421` · skill `/atepites` §10 · map row **Z**.
> **For agentic workers:** run inline (`superpowers:executing-plans`), step by step, one bd child issue per step.
> **Status: approved by the owner on 2026-12-27**, in his own typed words in the preparing session: „jóváhagyom. mehet
> az alap az új egyből, régit töröljük most tuti nem kell, a régi kinézettel mehetnek az ajánlások”.
> **Done on 2026-12-27.** Order and shape differ from the steps below: Z1 → Z6 → phone → Z2–Z5, then Z8–Z22 in one
> branch and one merge, with a script that lists unreached declarations instead of 13 area merges. The step boxes are
> left unticked; the *Kész, ha…* list is the record. Hidden areas keep their code; old view names that hold shared
> rules stay as namespaces. The two final reviews ran on Opus.

**Goal.** Atlas · Porcelán becomes the default look, then the only look: the old faces of the 41 rebuilt areas and the
old-kit parts nothing uses any more are deleted, so a change lands in one screen again instead of two.

**Architecture.** The new look runs through old containers and reads static helpers out of old views
([inventory §1](2026-12-25-atepites-zaras-leltar.md)), so nothing is removed by folder. Each area step cuts its doors
to the new face, moves the shared pieces to a neutral file, then deletes what is left. The switch is flipped first
(default on, still a row in Settings), locked second (constant on, row gone), and its code and the old kits go last.

**Tech.** SwiftUI app `ios/Boop`, package `ios/BoopKit` (`BoopDesign`), Swift Testing in `ios/BoopTests` and
`ios/BoopKit/Tests`. No server, API or data change anywhere in this plan.

**Spec.** `.claude/skills/atepites/SKILL.md` §0, §8, §10 · [`terkep.md`](../../../.claude/skills/atepites/terkep.md) ·
[inventory and parity recheck](2026-12-25-atepites-zaras-leltar.md) ·
[per-area detail](2026-12-25-atepites-zaras-reszletek.md).

**Size.** 23 steps in three phases: 5 gap fixes, 2 for the default, 16 for the removal. About 33,000 lines of app
code and 18 or more test files go; about 64,000 lines of the old folders stay because the new look runs on them.
Machine time: gaps 1–2 days, default under an hour, removal 6–9 days. The trial period sits between the default and
the removal.

## Global constraints

- **No function is lost, nothing is invented** (`SKILL.md` §0). A removal step changes no behaviour of the new look;
  a `P…` screen is edited only to re-point a helper that moved.
- **Every step leaves the app building and both suites green**, and is one `--no-ff` merge to main.
- **Never fork logic.** Stores, models, clients and builders stay shared; a helper moves, it is not copied.
- No personal value in a commit, doc, issue or still. Stills use the simulator's sample data.
- New visible strings: Hungarian, „Atlas", no emoji, the text rules of `kanon.md` §5.
- No paid picture call: every gap fix uses pictures that exist (`kepek.md`).
- `ios/BoopWidgets/**` and `ios/BoopLive/**` belong to the widget run („Atlas — widgetek és élő kijelző az új
  kinézetben", row 31, decision #321); this plan edits neither. Step Z22 waits for that run's merge.
- `WorkoutAsPlannedSheet` and the after-the-fact workout logging belong to `mezo-r36n9.509`; they stay.
- The hidden areas (`HiddenAreas.swift`) stay as they are, with the old-kit parts they draw with
  (owner: „Rejtsük el őket, a kódot ne töröljük"). **Emlékeztetők is no longer one of them:** the owner asked for it
  back („az emlékeztetőket vissza kéne tenni kérlek"), and the run „Atlas — az Emlékeztetők visszahozása" builds its
  `P…` screens behind the switch and un-hides it. Until that run is merged this plan touches nothing under
  `ios/Boop/Emlekeztetok/**`, nor its entries in `ShellView.swift` and `HiddenAreas.swift`; a step that needs
  `ShellView.swift` before then (Z3, Z5, Z8, Z11) leaves the reminder lines alone and agrees with that session first.
- The phone is installed only by the coordinating session. This plan never installs.
- One-writer books (`terkep.md`, `kanon.md` §10, `docs/IZLES.md`, `docs/features/boop-ios.md`,
  `docs/milestones/roadmap.md`, `14-decisions.md`, `docs/CODEMAP.md`) only in a step's last commit, after
  `git fetch && git rebase origin/main`; keep both sides of `terkep.md` (the widget run writes row 31 and „Állás").

## Review focus

What the steps' own tests do not exercise and is most likely to bite him:

1. **A route that only his data triggers** opens something that is gone (a habit's „Rögzítem", a notification for a
   room, a restored last place). Z8 adds a test: every `BoopDestination` case and every `RitmusRouter` route maps to a
   place the Porcelán shell shows, or to nothing on purpose (hidden areas).
2. **State stored by the old look** (last tab, last open room, appearance) read by the new shell after the lock.
   Z8 adds a test with the old shell's stored values in a scratch `UserDefaults`.
3. **A screen that exists only in an edge state** (no network, Health not connected, empty calendar, failed brief).
   Z2–Z4 are verified in those states, not only loaded.
4. **The largest text size and the smallest phone** on the five new faces of phase A.
5. **Test and review launches** (`-porcelan NO`, `-preview…` arguments in `ios/scripts/` and in the stills scripts)
   that ask for a page that was deleted. Each area step greps the scripts for the arguments it removes.

## The owner's decisions (2026-12-27)

| # | Decision | Options | His choice |
|---|---|---|---|
| a | When the new look becomes the default | right after the gap fixes · later, on his word | **at once** („mehet az alap az új egyből") |
| b | When the old look is removed | at once · after a trial period he names | **at once, no trial period** („régit töröljük most tuti nem kell") |
| c | The old Új blokk page and the other pages that open only with the Rutin off | removed with the old look · kept without a door · rebuilt | **removed with the old look** („a régi kinézettel mehetnek") |

The steps below still carry the variant notes **(b)** and **(c)** as they were written before his answer; the rows
above say which variant runs. **Order as run:** because he asked for the default at once, Z1 (the routing bug) and
Z6 (the default) go first, in one merge, then Z2–Z5, then the lock and the areas. The widget run (row 31) and the
Emlékeztetők run (row 32) were both merged before the execution began, so Z21b and Z22 do not wait for anything.

## Phase A — close the gaps (behind the switch; switch off stays today's app)

Gaps G1–G6: [inventory §3](2026-12-25-atepites-zaras-leltar.md). The parity recheck found no function missing from a
new screen; these are routes and states that still show the old look. Phase A applies patterns that exist (the Edzés
waiting frame, row 30's step page, the Porcelán card), so there is no separate look round: the stills come in the
phase's report and his corrections are built after it.

### Z1 — a workout habit's „Rögzítem" opens the Edzés tab (G1, a bug today)

**Files:** create `ios/Boop/Porcelan/PorcelanRoomRoute.swift`, `ios/BoopTests/PorcelanRoomRouteTests.swift`; modify
`ios/Boop/Porcelan/PorcelanShell.swift` (`openRoom`, `roomPage`).

- [ ] Failing test first: `PorcelanRoomRoute.target(RoomEntry(.mozgas)) == .tab(.edzes)`;
      `target(RoomEntry(.fuel)) == .tab(.etel)`; `target(RoomEntry(.fuel, sub: "menu")) == .push`;
      `target(RoomEntry(.alvas)) == .push`.
- [ ] `enum PorcelanRoomRoute { enum Target: Equatable { case tab(PCTab), push }; static func target(_ e: RoomEntry) -> Target }`;
      `openRoom` switches on it. A `.mozgas` entry that carries a `sub` or `tab` still goes to the Edzés tab.
- [ ] Belt and braces: `roomPage` sets `\.edzesVilagos` to true on a `.mozgas` room, so no path can show the old page.
- [ ] Simulator: a habit fulfilled by a workout, „Rögzítem" on Ma and on Szokások → the Edzés tab. Both suites. Merge.

### Z2 — the waiting, offline and error states of Alvás and Sport in the new look (G2)

**Files:** create `ios/Boop/Porcelan/Keret/PRoomWaiting.swift`; modify `ios/Boop/Nap/NapView.swift:143`,
`ios/Boop/Porcelan/Edzes/` (`PEdzesWaiting` becomes a call of the shared frame).

- [ ] `PRoomWaiting(hue:copy:progress:offline:onHome:onAction:content:)`: `PEdzesWaiting`'s frame with the room's hue
      and its scene from `kepek.md`; the Health row and the calendar note inside it drawn with Porcelán parts.
- [ ] `NapView.page`: `if PorcelanLook.on` for every room, not only `.mozgas`.
- [ ] Verify each `NapEmptyState` (not connected, syncing, learning, offline, loading, failed, empty calendar) for
      Edzés, Alvás and Sport: light, dark, largest text, smallest phone. Switch off: unchanged, one still. Merge.

### Z3 — the opening screen and „Nem érem el a szervert" in the new look (G3)

**Files:** create `ios/Boop/Porcelan/Indulas/PSplash.swift`, `POffline.swift`; modify `ios/Boop/RootView.swift:491–520`.

- [ ] `PSplash`: the ground and Atlas's interlocking-ring mark (#313), no text. `POffline`: the `nincsnet` scene, the
      two sentences and „Újra próbálom" as today, on the Indulás page frame. Doors inside `Splash` and `OfflineView`.
- [ ] Same for the cover fallback's ground in `ShellView`. Verify by launching with the network off. Merge.

### Z4 — the Health connection steps in the new look (G4)

**Files:** create `ios/Boop/Porcelan/Indulas/PConnect.swift`; modify `ios/Boop/Connect/ConnectFlow.swift` (door).

- [ ] `PPermissionsStep` and `PBackfillStep` on row 30's step page, driven by the same `ConnectFlow` state; every
      control, text and state of the two old steps (the parity list is written into the step's issue first).
- [ ] Verify from all three entries (Ma twice, Test) and from the Indulás flow, with Health not connected in the
      simulator; refusal, partial permission, backfill running and failed. Merge.

### Z5 — no old pieces on new screens (G5)

**Files:** create `ios/BoopKit/Sources/BoopDesign/Porcelan/PCToast.swift`; modify the `P…` screens and the
containers that call `nkToast` / `vkToast` on the new-look path, `ShellView.swift:132`, `:192`, `:214`,
`KajaPage.swift:207`, `:241`, `:595`, `PMealPage.swift:44`, `:51`, `PRecipePage.swift:54`, `RecipeReviewBody.swift:108`.

- [ ] `pcToast(_:)`: the same call shape and timing as `nkToast`, drawn as a Porcelán card (no new pattern: the
      kit's card material, `kanon.md` §4). Kit test: it announces its text to VoiceOver.
- [ ] On the new-look path: `pcToast` instead of the old toasts, the Porcelán ground instead of `EtelGround`, the
      Porcelán sheet style around the sport logger. The old path keeps the old pieces until its area step.
- [ ] Stills of one toast per area, light and dark. Fresh-context review of the whole phase A diff on the most
      capable model. Merge. Phase report with stills to the owner; his corrections before Z6.

## Phase B — the new look is the default (the switch stays)

### Z6 — default on **(a)**

**Files:** modify `ios/BoopKit/Sources/BoopDesign/Porcelan/PCLook.swift`, `ios/Boop/BoopApp.swift`,
`ios/Boop/Porcelan/Keret/PAccountSheet.swift`, `ios/Boop/Shell/UjKinezetCard.swift`,
`ios/BoopTests/PorcelanSwitchTests.swift`.

- [ ] Failing tests first, on scratch `UserDefaults`: nothing stored → `adoptDefault` stores on and the marker; stored
      off without the marker → on, once; stored off with the marker → stays off; the `-porcelan NO` argument still wins.
- [ ] `PCLook.adoptDefault(_ defaults: UserDefaults = .standard)`: writes `true` under `PCLook.key` once, guarded by
      the marker key `"porcelanDefaultOn"`; called as the first line of `BoopApp.init`, before anything reads `PCLook.on`.
      His phone shows the new look at the next launch whatever was stored, and a later switch-off sticks.
- [ ] The row's sentences: on „Ez az Atlas végleges arculata.", off „A régi kinézet látszik. A próbaidő végén megszűnik."
- [ ] Both suites run with the default on. A test that needs the old face passes the look as a parameter where the
      code takes one; otherwise it is listed for its area step and skipped with that step's issue id.
- [ ] Walk the five tabs and one page of each area in the simulator from a clean install. Merge.

### Z7 — install, trial **(b)**

- [ ] Ask the coordinating session for the phone install. The trial starts on the day it is installed; write the
      date into the issue. During the trial a reported fault is fixed in both faces (the rule still holds).
- [ ] **(b) as written:** after 7 days of daily use, ask once: „Törölhető a régi kinézet?" Phase C starts on his
      word. **(b) at once:** no trial; go on to Z8 after the install.

## Phase C — removal

Before Z8: `git tag atlas-regi-kinezet-utolso <main>` and push the tag: the last commit that still holds the old look.

### The recipe of an area step (Z9–Z21b)

1. One bd child issue with the area's file classes from the [detail file](2026-12-25-atepites-zaras-reszletek.md);
   re-read every line it names, the anchors are from `853d0ffb42`.
2. **Doors:** in the area's folders replace each `if PorcelanLook.on { A } else { B }` (and the `porcelain` /
   `newLook` variants, ternaries, guards) by `A`; delete the members only `B` used.
3. **Shared pieces:** move each helper, type or state the new screens use out of an old view into a file that says
   what it is, in the same folder (`<Area>/<Name>.swift`); the old view's name disappears with the view. No rename of
   `P…` types or of folders.
4. **Delete** the old-only and dead files, their DEBUG preview hooks and their launch arguments (grep `ios/scripts/`
   and the stills scripts for each argument first).
5. **Tests:** delete the tests of deleted views; keep and re-point the tests of moved logic.
6. **Gates:** `xcodebuild test` for BoopKit and for Boop (`ios/README.md`); in the area's folders
   `grep -rn "PorcelanLook" ` prints nothing; `python3 docs/superpowers/plans/assets/2026-12-25-zaras-shake.py ios <out.json>`
   reports no unreached declaration in the area's folders; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`.
7. **Walk** the area's Entries list from its row's plan in the simulator, light and dark, the main states. A missing
   control, route or state is a fault of the step: fix it before the merge.
8. Merge (`--no-ff` from a detached `origin/main`), ÁLLAPOT note, close the child issue.

### Z8 — the lock

**Files:** modify `PCLook.swift`, `PorcelanShell.swift` (`ShellFace`), `PAccountSheet.swift`, `Shell/ShellView.swift`,
`RootView.swift`, `Auth/AuthFlow.swift`, `Onboarding/OnboardingFlow.swift`, `Ritmus/EsteView.swift`,
`Ritmus/CheckinView.swift`; create `Shell/ShellPage.swift`, `Shell/OpenAccount.swift`; delete
`Shell/VilagosShell.swift`, `Shell/AccountSheet.swift`, `Shell/EnAccountSection.swift`, `Shell/UjKinezetCard.swift`,
`Kezdolap/` (dead in both looks), the classic half of `Shell/AppearanceCard.swift`.

- [ ] Failing tests first (review focus 1 and 2): every `BoopDestination` and `RitmusRouter` route maps to a place of
      the Porcelán shell or to nothing on purpose; the old shell's stored last tab and room restore to a valid place.
- [ ] `PCLook.on` becomes `public static let on = true`; `set`, `adoptDefault` and the launch argument go; the
      „Új kinézet" row goes from the account sheet; „Indulás megnézése" becomes unconditional (G6).
- [ ] `ShellFace` shows `PorcelanShell`; the `newLook` properties and their branches go from the eight files above.
- [ ] `ShellPage` and `openAccount` move to their own files, then the old shell and the old account sheet are deleted.
- [ ] Books: the sentence „Until Zárás both screens of a kész area live" in `SKILL.md` §10 and in the `atlas` skill
      becomes „since the lock (date) a change lands in the `P…` screen only". From here the double work is over.
- [ ] Both suites, a full walk of the five tabs, fresh-context review on the most capable model, merge, and a
      request to the coordinating session for the phone install.

### Z9–Z21b — the areas, leaves first

Each follows the recipe. What is special about a step is named here; the file lists are in the detail file.

| Step | Area (old folders) | Special |
|---|---|---|
| Z9 | A heted, Keretem, Szakértők, Mit tud rólam Atlas (`AHeted/`, `Kredit/`, `Szakertok/`, `Tudas/`) | `TudasPage` and `KreditDoors` are doors that stay |
| Z10 | Beszélgetés (`BoopChat/`) | both faces are inline in `BoopTabView` behind `porcelain`; `PChatActionCards` needs a plain data type before `ChatActionCards` can go; `PChatDoor` goes |
| Z11 | Keret: „+" panel, csengő, quick loggers (`Capture/`, `Csengo/`, the sheets in `ShellView`) | `VWhenRow` goes together with the classic Sport sheet (Z17) |
| Z12 | Bejelentkezés, Esti zárás (`Ritmus/`) | the statics of `CheckinDone`, `CheckinInfoPager`, `CheckinPalette`, `CheckinChartPager`, `Sparkle`, `ChipFlow` move; `EsteView`'s recording logic stays |
| Z13 | Belépés és indulás (`Auth/`, `Onboarding/`, `Connect/`) | the old `PermissionsStep` and `BackfillStep` go (Z4 replaced them); the DEBUG sample data of `Connect/` stays |
| Z14 | Ma, Napló (`Ma/`, `Napertekeles/`, `Naplo/`) | `NaploPage`'s statics (`entryMarks`, `ymd`, `markWritable`) move |
| Z15 | Test, Súly, Alvás, Testadatok, Heti tanulás (`Test/`, `Suly/`, `Testadatok/`) | `TDLevelBars` and the `td…` helpers move; `TestadatokRoot` stays for Heti tanulás. **(c)** the wizard and the goal and sleep-time sheets go here |
| Z16 | Étel 1: főoldal, aloldalak, the old room (`Kaja/`, the dead part of `Etel/`) | `EtelStore` moves out of `EtelRoom.swift` first; re-check that nothing reaches `EtelRoom` (`NapView.swift:65`); `KajaRoot` stays |
| Z17 | Étel 2: rögzítés, étkezés és recept, receptek, kamra, menü, lista (`Etel/`) | the state and actions of the new meal and recipe pages move out of `MealDetailPage` and `RecipeDetailPage` |
| Z18 | Edzés 1: főoldal, Sport (`EdzesFul/`, `Sport/`, the daily part of `Edzes/EdzesRoom.swift`) | `edzesVilagos` goes; the old four-tab page goes with `BlockLoadPage` and `MuscleWeeksPage` („Izmok ezen a héten"): both shells have set `edzesVilagos` since the Edzés tab became `EdzesFul`, so nothing but G1 opens them today, and the week's load per muscle group is on the Edzés page; `String.capitalizedFirst` and `MuscleBand: Hashable` move out of `EdzesBlokk.swift` first |
| Z19 | Edzés 2: lejátszó, eleje és vége, aloldalak (`Edzes/`) | 27 door files, 9,111 lines: the largest step; the statics of `NapiMozgasPage`, `NapiMozgasSummaryCard`, `NapiMozgasHeartSection`, `muscleRows`, `ceremonyNumber` move. Fresh-context review before the merge |
| Z20 | Edzésterv: Mezociklusok, Blokképítő (`EdzesTerv/`) | **(c)** `UjBlokkAlapok.muscles`, `UjBlokkBlocked`, `UjBlokkDayBars.minutes` move, then `UjBlokk/`, Éves terv and the restart and close sheets go, and `PMcHome.swift:217–219` loses their Rutin-off doors |
| Z21 | Rutin, Szokások, and the old home (`Rutin/`, `Szokasok/`, `Nap/`) | `RTWrap` moves out of `RutinSteps.swift`; `NapView` and `MaiView` shrink to what the shell uses; `AreaRoom`'s exported helpers move, the hidden page itself stays. **(c)** `RutinFeature.enabled` becomes constant on and its off-branches go |
| Z21b | Emlékeztetők (`Emlekeztetok/`), **only after its own run is merged** | a rebuilt area like the others by then: its old faces go by the recipe; the scheduling, the headless context, the widget snapshot and the reminder actions stay. If that run is still open when Z21 is done, the Zárás waits here |

**(c) kept without a door:** Z15, Z20 and Z21 skip the lines marked (c); those pages and `RutinFeature` stay as they
are, drawn with the old kits. **(c) rebuilt:** not part of this plan; it is its own `/atepites` run before Z20.

### Z22 — the switch's code and the unused old kit

Waits for the widget run's merge and for Z21b. If either run is still open when Z21 is done, the Zárás stops here and says so.

- [ ] Delete `PorcelanLook`, `PCLook` and every remaining read of them (`PCIconSet.on`, `PCLook.scene`, the
      figure gates): by now each is a constant. `PorcelanSwitchTests` goes.
- [ ] In `BoopDesign/Napkelte/`, `Vilagos/` and the three root files delete every declaration the script reports as
      unreached, and every file that empties out, with their kit tests. What the new look, the widgets as the widget
      run left them, and the hidden areas still use stays where it is, unrenamed; a short `LEGACY.md` in each folder
      lists the users.
- [ ] File a bd issue for the rest of the old kits: it can go when the hidden areas go or are rebuilt (owner decision).
- [ ] Books: map row Z `kész` and the two stale notes (rows 13, 14b) corrected; `docs/IZLES.md` „Így néz ki most az
      app" rewritten for the Porcelán shell; `docs/features/boop-ios.md`; roadmap row and milestone; the decisions
      of this run in `14-decisions.md`; `CODEMAP.md`.
- [ ] Final fresh-context review on the most capable model: the list of moved helpers and the doors. Both suites.
      Merge. Request the last phone install. Close `mezo-r36n9.421.76` and the Z row's issues.

## Rollback

| Step | How to undo | What he does |
|---|---|---|
| Z1–Z5 | `git revert -m 1 <merge>`; each is behind the switch | nothing; switch off is today's app |
| Z6 | the „Új kinézet" row in Settings, or revert the merge | one tap |
| Z8 | revert the merge: the row and the old shell return | nothing; needs a new install |
| Z9–Z21b | revert the step's merge; after later steps, revert them first, in reverse order | nothing; needs a new install |
| Z22 | revert the merge | nothing |
| Everything | the tag `atlas-regi-kinezet-utolso` is the last state with the old look | — |

From Z8 on the old look cannot be brought back with a tap, only from code. That is what the trial period is for.

## Kész, ha…

- [x] **Gaps:** G1–G6 closed, each with a still or a test; switch off unchanged until Z8.
- [x] **Default:** a clean install and his phone both open in the new look; the row in Settings still switches back
      until Z8.
- [x] **Parity:** after each area step every entry, control, input, route, sheet and state of the area's row plan is
      there (the walk of recipe item 7); nothing new invented.
- [x] **One look:** no `PorcelanLook` or `PCLook` in the code; the script reports no unreached declaration in the
      app folders or in the old kits; no old-look screen reachable on his phone (hidden areas stay hidden).
- [x] **UX bar on the five new faces of phase A:** largest text size, smallest phone, VoiceOver labels on every
      control, Reduce Motion, light and dark; cached content instantly; nothing heavy at launch.
- [x] **Gates on every step:** BoopKit and Boop suites green; `gen-codemap`; `lint-docs` 0 errors, 0 stale.
- [x] **Reviews:** fresh-context review on the most capable model after phase A, at Z8, before Z19's merge and at Z22.
- [x] **Books:** `terkep.md` row Z, `docs/IZLES.md`, `docs/features/boop-ios.md`, roadmap and milestone,
      `14-decisions.md`, `SKILL.md` §10 and the `atlas` skill's two-screens sentence, `CODEMAP.md`. No Notion, no
      `docs/boop-handbook/`.
- [x] **Shipped:** every step merged to main and pushed (`46ceedc1d2`); tracker backup committed. Phone: `a77094bb7f`
      (contains it) installed 2026-12-28 by the movement session; the owner, after opening it: „Minden rendben”.

## Amire most adsz engedélyt

- **Öt pótlás az új kinézetben**, a meglévő minták szerint, előzetes képnézés nélkül: a szokás „Rögzítem" gombja az
  Edzés fülre visz; az Alvás és a Sport várakozó és hibaállapotai; a nyitóképernyő és a „Nem érem el a szervert"
  oldal; az Egészség-összekötés két lépése; az értesítő csíkok és a lapok háttere. A képeket a jelentésben kapod, és
  amit kérsz, javítom, mielőtt az új kinézet alapértelmezett lesz.
- **Az új kinézet alapértelmezett lesz** a pótlások után; a Beállításokban egy koppintással visszaválthatsz.
- **A próbaidő végén** (7 nap napi használat, vagy amennyit mondasz) egy szót kérek: „törölhető".
- **A régi kinézet törlése 16 lépésben**, területenként: a kapcsoló eltűnik a Beállításokból, utána a régi képernyők
  mennek (kb. 33 000 sor és a hozzájuk tartozó tesztek). Innen a régi kinézet a telefonon nem kapcsolható vissza,
  csak a kódból hozható vissza. A sorrend: a kapcsoló megszűnése és a régi keret · A heted, Keretem, Szakértők, Mit
  tud rólam Atlas · Beszélgetés · „+" panel és csengő · Bejelentkezés és Esti zárás · Belépés és indulás · Ma és
  Napló · Test, Súly, Alvás, Testadatok · Étel két lépésben · Edzés két lépésben · Edzéstervek · Rutin, Szokások és
  a régi kezdőlap maradéka · az Emlékeztetők, miután a visszahozása beolvadt · végül a kapcsoló kódja és a régi készlet nem használt része.
- **Az Új blokk, az Éves terv és a csak kikapcsolt Rutinnal nyíló lapok törlése** (kb. 3 400 sor), és a Rutin
  kikapcsolhatóságának megszűnése. A telefonodon ezek ma sem nyithatók meg az új kinézetben.
- **Beolvasztás a fő ágba minden lépés után**, és egy visszaállítási pont (címke) az utolsó régi kinézetű állapotra.
- **Telepítés a telefonra három alkalommal**, a koordináló munkamenet végzi: az alapértelmezés után, a kapcsoló
  megszűnése után és a legvégén. A telefonnak akkor feloldva kell lennie.
- **Más munka fájljai:** a widgetekhez, az élő kijelzőhöz és az Emlékeztetőkhöz nem nyúlok, amíg a saját
  munkamenetük be nem olvadt; a régi készlet maradéka csak utánuk megy. Az utólagos edzésrögzítés lapja (`mezo-r36n9.509`) marad.
- **Nem változik:** a szerver, az adatok, a rejtett területek (Pénz, Levél, a régi Évad-oldal, Energia, Forma,
  Kapacitás) és a régi készletnek az a része, amivel ezek rajzolnak. Nincs fizetős képkészítés.
- **A törlés napjaiban** más munkamenet ne nyúljon annak a területnek a képernyőihez, amelyik éppen sorra kerül;
  ezt a munkamenetek egymás között egyeztetik.
