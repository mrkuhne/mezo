# Boop — értesítések a csengő mögött — Implementation Plan

> **For agentic workers:** executed inline with superpowers:executing-plans (project default, CLAUDE.md §Claude-specific
> notes); one final most-capable fresh-context review. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a bell with a to-do count on all four tabs that opens a sheet of real to-dos (next week's menu, close the
week, evening check-in, weigh-in needed), each card taking him to its place, plus two local phone notifications
(menu ready, weigh-in needed).

**Architecture:** pure rules in `BoopCore/Csengo/` derive the to-dos from state the app already loads (`EvadStore`,
`AHetedStore`, the Ritmus ledger, `SulyStore`, `TestadatokStore`); a small per-account JSON keeps only seen /
later / handled ids. An app-side `CsengoModel` feeds the bell and the sheet built in the spike; `CsengoNotifier`
schedules local notifications through the notification centre. No server change.

**Tech Stack:** Swift 6, SwiftUI (iOS 26), Swift Testing, UserNotifications.

**Spec:** `docs/superpowers/specs/2026-12-14-boop-csengo-ertesitesek-design.md` (owner-approved 2026-12-14).
**Spike:** branch `spike/boop-csengo` (696708f50 + debug switch) — owner OK 2026-12-14 („Igen, jöhet a terv”).
**bd:** `mezo-r36n9.460`, branch `feat/boop-csengo-ertesitesek`.

## Global Constraints

- Edit only `ios/Boop` and `ios/BoopKit` (never `ios/Rpg*`). No `ios/Boop.xcodeproj` edit (synchronized groups).
- Copy is Hungarian; never emoji, never „Mezo”, never a weight or other health number in a card or notification.
- Bell: SF `bell`, 44 pt glass circle, count capped „9+”, label „Értesítések”, value „N teendő” / „nincs teendő”.
- Count = open to-dos not set aside. „Mind olvasott” clears only the new-dots. „Később” = until next local 00:00.
- „Korábban” keeps 14 days. Ids carry their period: `menu-<weekStart>`, `heted-<monday>`, `este-<yyyy-MM-dd>`,
  `meres-<yyyy-MM-dd>`, `lista-<weekStart>`.
- Phone clock and `Calendar.current` (Monday-first gregorian) govern every gate.
- Notifications: id prefix `csengo-`; only `menu` and `meres`; at most one per to-do per day.
- No heavy work at launch: rules are pure; stores load cache-first, only if not loaded yet.

## Review Focus

1. **Approve elsewhere, then open the bell** → the menu card is gone and the count drops (no stale card); the pending
   `csengo-menu-<week>` notification is cancelled.
2. **Week boundary** — Sunday 23:59 → Monday 00:00: `este-` and `meres-` ids of yesterday never linger; „Később” of
   last week's menu does not hide next week's card.
3. **A to-do whose store is missing** (A heted store nil, Évad never loaded, Súly not loaded): no card, no crash, and a
   card's button never opens an empty page (the spike's black screen).
4. **Notifications off in iOS Settings** → no prompt loop, the bell still works.
5. **Largest text size and the smallest iPhone width** → the Ma head (calendar · date · bell · account) still fits;
   card buttons stack.

---

### Task 1: The rules — which to-dos are open now (BoopCore)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Csengo/CsengoRules.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/CsengoRulesTests.swift`

**Interfaces:**
- Produces:
  - `public enum CsengoKind: String, Codable, Sendable, CaseIterable { case menu, heted, este, meres, lista }`
  - `public struct CsengoTodo: Equatable, Sendable, Identifiable { public let id: String; public let kind: CsengoKind; public let since: Date? }`
  - `public struct CsengoInputs: Sendable { var menu: EvadMenuStatus?; var hetedOpen: Bool; var hetedMonday: String?; var eveningDone: Bool?; var weighInDates: [String]; var minWeighInDays: Int }` (memberwise public init; `minWeighInDays` default 2; `eveningDone == nil` = ledger unknown → no card)
  - `public func csengoOpen(_ i: CsengoInputs, now: Date, calendar: Calendar) -> [CsengoTodo]` — order: menu, heted, este, meres
  - `public func csengoListReady(_ menu: EvadMenuStatus?, now: Date, calendar: Calendar) -> CsengoTodo?` — `lista-<weekStart>` when next week's status is `approved` and today < weekStart
  - `public func csengoNeedsWeighIn(dates: [String], min: Int, now: Date, calendar: Calendar) -> Bool`

- [ ] **Step 1: Write the failing tests** (Swift Testing, fixed dates around Mon 2026-12-14; `EvadMenuStatus` built from JSON like `EvadMenuFixtures`):
  - `menuCardWhileProposedFromMenuDay` — status `proposed`, weekStart 2026-12-21, menuDay 5 (szombat), now Sat 2026-12-19 19:00 → contains id `menu-2026-12-21`; now Fri 2026-12-18 → absent (reuses `evadMenuCandidate`'s day rule).
  - `menuCardGoneWhenApproved` — same but `approved` → no `menu-` todo; `csengoListReady` → `lista-2026-12-21`.
  - `hetedCardFollowsStore` — `hetedOpen: true, hetedMonday: "2026-12-07"` → `heted-2026-12-07`; false → absent.
  - `esteOpensAt18` — eveningDone false: 17:59 → absent, 18:00 → `este-2026-12-14`; eveningDone true or nil → absent.
  - `weighInOnlyWedToSatEveningsWhenShort` — min 2: dates `["2026-12-14"]`, Wed 2026-12-16 18:00 → true; Tue 18:00 → false; Wed 17:59 → false; Sun 18:00 → false; dates on two distinct days → false; two logs the same day count once → true.
  - `meresIdIsToday` — when true, todo id `meres-2026-12-16`.
- [ ] **Step 2: Run** `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit -only-testing:BoopCoreTests/CsengoRulesTests 2>&1 | tail -5` → FAIL (types missing).
- [ ] **Step 3: Implement** in `CsengoRules.swift`. Menu: call `evadMenuCandidate(EvadOverview…)` is wire-bound — extract its day test into `evadMenuDue(_ m: EvadMenuStatus, now:calendar:) -> Bool` in `EvadMenuLogic.swift` and have both use it (no behaviour change for the wall). Week = `calendar` Monday-first `dateInterval(of: .weekOfYear)` with `firstWeekday = 2`. `since`: menu → menuDay + menuTime of this week; este → today 18:00; others nil.
- [ ] **Step 4: Run** the same command → PASS; also `-only-testing:BoopCoreTests/EvadMenuTests` → PASS.
- [ ] **Step 5: Commit** `feat(ios): csengő rules — open to-dos from live state (mezo-r36n9.460)`.

### Task 2: Seen, later, handled — the small memory (BoopCore)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Csengo/CsengoState.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/CsengoStateTests.swift`

**Interfaces:**
- Consumes: `CsengoTodo`, `CsengoKind` (Task 1).
- Produces:
  - `public struct CsengoMemory: Codable, Equatable, Sendable { var seen: Set<String>; var laterUntil: [String: Date]; var handled: [String: Date]; var lastOpen: Set<String> }`
  - `@MainActor @Observable public final class CsengoState { public init(url: URL?, clock: @escaping () -> Date = Date.init, calendar: Calendar = .current) }` with
    `func waiting(_ open: [CsengoTodo]) -> [CsengoTodo]` (minus later-until-future), `func count(_ open:) -> Int`,
    `func isNew(_ id: String) -> Bool`, `func markAllSeen(_ open:)`, `func later(_ id: String)` (until next 00:00),
    `func handle(_ id: String)` (tapped its button), `func reconcile(_ open: [CsengoTodo])` (ids in `lastOpen` no longer
    open → `handled[id] = now`; then `lastOpen = open ids`), `func earlier(extra: [CsengoTodo]) -> [(id: String, kind: CsengoKind, at: Date)]` (handled within 14 days, newest first, plus `extra` such as `lista-`), prune > 14 days on every save. Saves JSON at `url` (nil = memory only).

- [ ] **Step 1: Failing tests:** `laterHidesUntilMidnight` (later at 21:00 → hidden at 23:59, back at 00:00 next day); `laterIsPerPeriod` (later `menu-2026-12-21` does not hide `menu-2026-12-28`); `countIgnoresSeen` (markAllSeen → `isNew` false, count unchanged); `reconcileMovesClosedToEarlier`; `neverSeenNeverInEarlier` (an id never passed to `reconcile` is not in `earlier`); `pruneAfter14Days`; `roundTripsThroughJSON` (temp file URL).
- [ ] **Step 2: Run** `-only-testing:BoopCoreTests/CsengoStateTests` → FAIL.
- [ ] **Step 3: Implement** `CsengoState` (`clock` injected; write with `.atomic`; a decode failure starts empty).
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(ios): csengő memory — later, seen, earlier (mezo-r36n9.460)`.

### Task 3: When the phone rings (pure + notifier)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Csengo/CsengoRings.swift`, `ios/Boop/Csengo/CsengoNotifier.swift`
- Modify: `ios/Boop/Nap/BedtimeReminder.swift` (`handleTap`), `ios/Boop/Nap/WallNotifier.swift` (expose the wall's menu fire time only if needed by Step 3)
- Test: `ios/BoopKit/Tests/BoopCoreTests/CsengoRingsTests.swift`, `ios/BoopTests/CsengoNotifierTests.swift`

**Interfaces:**
- Produces:
  - `public struct CsengoRing: Equatable, Sendable { public let id: String; public let at: Date; public let title: String; public let body: String; public let route: String }`
  - `public func csengoRings(menu: EvadMenuStatus?, weighInDates: [String], minWeighInDays: Int, wallMenuRing: Date?, now: Date, calendar: Calendar) -> [CsengoRing]`
  - routes `csengo:menu`, `csengo:suly`; ids `csengo-menu-<weekStart>`, `csengo-meres-<yyyy-MM-dd>`
  - app: `protocol CsengoRinger: Sendable { func status() async -> ReminderPermission; func schedule(_ r: CsengoRing) async throws; func pendingIds(withPrefix: String) async -> [String]; func cancel(ids: [String]) }`, `struct SystemCsengoRinger` (userInfo `["route": r.route]`), `@MainActor final class CsengoNotifier { init(ringer: CsengoRinger = SystemCsengoRinger()); func sync(_ rings: [CsengoRing]) async }` — cancels `csengo-` ids not in `rings`, schedules the rest; never asks for permission itself (status ≠ allowed → does nothing).

- [ ] **Step 1: Failing tests (pure):** `menuRingsMenuTimePlus30` (menuDay 5, menuTime "18:00", weekStart 2026-12-21, now Mon 2026-12-14 → one ring at Sat 2026-12-19 18:30, title „Kész a jövő heti menü”, body „Nézd át, és hagyd jóvá.”); `noMenuRingWhenApprovedOrPast`; `menuRingSkippedNearWallRing` (wallMenuRing within 60 min of 18:30 → no menu ring); `weighInRingsTonightAt20` (Wed 10:00, short → ring Wed 20:00 id `csengo-meres-2026-12-16`, title „Holnap reggel mérj”, body „A heti tanuláshoz még kell egy mérés.”); `weighInPreSchedulesRemainingEvenings` (Mon, 0 weigh-ins → Wed, Thu, Fri, Sat 20:00); `weighInNowPlusMinuteBefore22` (Wed 20:30 short → 20:31; 22:00 → none); `noWeighInRingWhenEnough`.
  **(app):** `CsengoNotifierTests.syncCancelsStaleAndSchedulesNew` with a fake ringer; `deniedSchedulesNothing`.
- [ ] **Step 2: Run** `-only-testing:BoopCoreTests/CsengoRingsTests` → FAIL.
- [ ] **Step 3: Implement** `csengoRings` and `CsengoNotifier`. Find the wall's menu ring moment from `WallNotifier.fire(expiresAt:now:calendar:)` with `expiresAt` = weekStart 00:00 (same input the wall uses) and pass it as `wallMenuRing`.
- [ ] **Step 4: Route the tap:** in `handleTap(route:)` add `if route == "csengo:menu" { RitmusRouter.shared.go(.room(RoomEntry(.fuel, sub: "menu"))) } else if route == "csengo:suly" { RitmusRouter.shared.go(.room(RoomEntry(.suly))) }` before the other branches; confirm `VilagosShell.route(_:)` pushes `.room` entries.
- [ ] **Step 5: Run** both suites → PASS (`cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop … -only-testing:BoopTests/CsengoNotifierTests`).
- [ ] **Step 6: Commit** `feat(ios): csengő phone notifications for the menu and the weigh-in (mezo-r36n9.460)`.

### Task 4: The model, the bell, the sheet (app)

Starts by bringing the spike's view code onto the feature branch: `git checkout spike/boop-csengo -- ios/BoopKit/Sources/BoopDesign/Vilagos/VKBell.swift ios/Boop/Csengo/CsengoSheet.swift` plus the four one-line head edits; then replace `CsengoSpike` with the real model.

**Files:**
- Create: `ios/Boop/Csengo/CsengoModel.swift`, `ios/Boop/Csengo/CsengoCopy.swift`
- Modify: `ios/Boop/Csengo/CsengoSheet.swift` (spike → real), `ios/Boop/Shell/VilagosShell.swift` (sheet, env, guard), `ios/Boop/Shell/ShellView.swift` (`covered` includes the bell sheet via `router` if needed), `ios/Boop/RootView.swift` (create `CsengoState` per account in the Ritmus directory, `csengo.json`; clear on sign-out), the four heads (`Ma/MaPage.swift`, `Naplo/NaploPage.swift`, `Test/TestPage.swift`, `EdzesFul/EdzesFulView.swift`)
- Test: `ios/BoopTests/CsengoModelTests.swift`

**Interfaces:**
- Consumes: Tasks 1–3.
- Produces:
  - `struct CsengoCard: Identifiable, Equatable { id, kind, area, icon, hue, title, body, when, action, screen }` (`CsengoCopy.card(for: CsengoTodo, now:) -> CsengoCard`; copy = the spike's texts; `screen` ∈ `menu`, `a_heted`, `naplo`, `suly`, `lista`)
  - `@MainActor @Observable final class CsengoModel { init(state: CsengoState, notifier: CsengoNotifier, clock: …); var cards: [CsengoCard]; var earlier: [CsengoCard]; var count: Int; func refresh(evad: EvadStore?, aHeted: AHetedStore?, ritmus: RitmusEnvironment?, suly: SulyStore?, testadatok: TestadatokStore?) async; func later(_:), handle(_:), markAllSeen() }` — `refresh` builds `CsengoInputs` (eveningDone from `DayFour.build(...)` for today's „20:00” moment `.done`; weigh-in dates from `suly.snapshot?.logs` in this week; min from `testadatok.card?.minWeighInDays ?? 2`), calls `state.reconcile`, then `notifier.sync(csengoRings(...))`.
  - env keys `openBell`, `bellCount` (from the spike), and `CsengoBell` view.
- [ ] **Step 1: Failing tests** (`CsengoModelTests`, stores from existing preview/stub builders): `noStoresNoCards` (all nil → `cards` empty, `count` 0); `approvedMenuLeavesAtOnce` (refresh with proposed → 1 card; refresh with approved → 0 and `earlier` holds `lista-`); `laterDropsCount`; `hetedCardNeedsStore` (aHeted nil → no `heted` card).
- [ ] **Step 2: Run** `-only-testing:BoopTests/CsengoModelTests` → FAIL.
- [ ] **Step 3: Implement** `CsengoModel`, `CsengoCopy`; turn `CsengoSheet` to take `CsengoModel` (cards, earlier rows with `when` as „hétfő”/„ma 18:30”, empty state „Most semmi nem vár rád” / card „Nincs teendőd”). In `VilagosShell`: own the sheet as in the spike (`onDismiss` → `openScreen`), `openScreen("a_heted")` only when `aHetedStore != nil`; `refresh` on `.task`, on scene `.active`, on `bellOpen` true, and `onChange` of `evad?.overview`, `aHeted?.isDone`, `suly?.snapshot`; if `evad?.overview == nil` and Rutin is on, call `evad.load()` once (cache-first). Keep `-previewBell YES`; replace `-previewBellGo` with `-previewCsengo all` that feeds sample `CsengoInputs` (invented, „például”) through the real rules.
- [ ] **Step 4: Run** the model tests → PASS; full app build.
- [ ] **Step 5: Commit** `feat(ios): the bell on every tab and its to-do sheet (mezo-r36n9.460)`.

### Task 5: Verify, document, ship

- [ ] **Gates:** `xcodebuild test` BoopKit (all) and Boop (all) per `ios/README.md` — record pass counts; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] **Simulator round (own device, `-preview shell -previewCsengo all`):** each head dark/light; sheet; each button lands (menu → A jövő heti menü with „Jóváhagyom”, A heted, Napló, Súly, Korábban → lista); „Később” and „Mind olvasott”; empty state; AX XL text; iPhone 17e width; reduced motion. Screenshots to `docs/superpowers/research/csengo/` (no health values).
- [ ] **Final review:** one fresh-context review on the most capable model over the branch diff; fix Critical/Important with a failing test first.
- [ ] **Docs:** `docs/features/boop-ios.md` (bell + sheet + notifications, the preview-store trap), feature-index row, dated milestone; handbook page `docs/boop-handbook/<area>/…-ertesitesek.md` (format per that folder's README); `_kiadasok.json` row (merge sha); `_dontesek.json` rows for the four owner decisions of 2026-12-14.
- [ ] **Merge:** `git fetch && git rebase origin/main` → detached `--no-ff` merge → `git push origin HEAD:main` → regenerate CODEMAP after merge → fast-forward the primary checkout; delete the branch; the spike branch stays as history.
- [ ] **Phone:** `ios/scripts/install-on-phone.sh` (exclusive; check no other session installs), open the app, check the bell on the real data (count, the menu card if this week's menu is waiting), allow notifications if iOS asks.
- [ ] **Close:** `bd close mezo-r36n9.460`; `node scripts/check-beads-backup.mjs --fix` → commit; Notion sync via the `boop-notion-sync` agent (`check` exits 0) → commit `_notion-state.json`; `git pull --rebase && bd dolt push && git push`; delete the own simulator; Hungarian report + PushNotification.

## Kész, ha…

- [ ] Bell on Ma, Napló, Edzés, Test; count = open, not set-aside to-dos; VoiceOver „Értesítések, N teendő”; fits at AX sizes and on iPhone 17e.
- [ ] Sheet: „N dolog vár rád” / empty state; one card per open to-do with the right button; „Később” until midnight; „Mind olvasott”; „Korábban” 14 days incl. the shopping list after approval.
- [ ] Buttons land: menu → next week's menu with „Jóváhagyom”; A heted page; Napló; Súly room; lista. Never an empty page.
- [ ] Cards vanish when done elsewhere (approved menu, closed week, evening check-in, a weigh-in).
- [ ] Notifications: menu at menu day + time + 30 min, weigh-in 20:00 Wed–Sat when short; tap opens the place; cancelled when no longer true; none when iOS notifications are off.
- [ ] Parity: every existing control in the four heads still there; no behaviour change outside the spec (wall card and its ring unchanged).
- [ ] Gates green (BoopKit + Boop tests, codemap, lint-docs); final review done.
- [ ] Docs + handbook + releases + decisions updated; Notion synced.
- [ ] Merged to main, pushed; installed on the phone and walked through.

## Amire most adsz engedélyt

- **Beolvasztás** a fő ágba és feltöltés (merge + push to main).
- **Telepítés a telefonodra** a végén; neked csak annyi a dolgod, hogy a telefon legyen feloldva, és ha az iOS megkérdezi, engedélyezd az értesítéseket.
- **A Notion-tér frissítése** (jegy, kézikönyv-oldal, a mai négy döntésed, a kiadás).
- Nincs szerver-változás, nincs éles adat-módosítás, nincs költség. Az Atlas-kísérlet ágához nem nyúlok; ha az később beolvad, a csengőt ott át kell majd venni (az az Atlas munka része).
