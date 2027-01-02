# Értesítések rendje (package 3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline, in the session that owns
> `mezo-r36n9.635.2` (munkamenet: one piece of work = one session). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Atlas starts at most two notifications a day (the morning brief notice and the day close), at the owner's
own rhythm, never when it would be noise, with four switches and a master mute on the account sheet and the day's
open/closed state on the „Mai nap” widget.

**Architecture:** One pure planner in `BoopCore` decides every Atlas-started notification (the cap of two holds by
construction: one id per kind per day). The existing `RitmusReminders` family keeps its ids, its centre seam and its
tap routing and only asks the planner what to schedule. Everything the user asked for keeps its own planner untouched;
the master mute is one gate in the two system adapters. Local notifications only, no server push.

**Tech Stack:** Swift, SwiftUI, `UNUserNotificationCenter` behind the `ReminderCenter` seam, WidgetKit, XCTest.
No backend change is planned.

**Spec:** `docs/superpowers/specs/2027-01-02-atlas-pszichologiai-keretek-design.md` §3 Package 3 (approved, OK 1).
**Look:** branch `spike/atlas-ertesitesek` (the UI code of the spike is kept). **Issue:** `mezo-r36n9.635.2`.
**Decision number:** `#TBD` until the final rebase.

## Global Constraints

- Atlas-started = the morning message and the evening close, nothing else. At most two a day.
- Nothing Atlas starts is time-sensitive: `interruptionLevel == .active` on every request (a Focus mode silences it).
- User-asked notifications behave exactly as before: own reminders and alarms, rest timer, meal draft ready, weekly
  menu ready (the menu bell), movement detected, a switched-on chain reminder, a switched-on bedtime reminder.
- Visible strings: Hungarian, never emoji, never „Mezo”, glyphs only through `PCGlyphSeat` / `PCIconSet`.
- Lock-screen text is neutral unless `AtlasKapcsolok.lockDetailKey` is on.
- Free Apple team: no push, no App Group (widgets read the shared Keychain snapshot), pending requests stay far
  below 64.
- Out of scope: server-sent notifications (`mezo-r36n9.19`), a Watch element, packages 1, 2, 4, 5, spec §5.

## Kész, ha… (from the issue)

1. On a test day at most two Atlas-started notifications fire.
2. None fires in quiet hours, a Focus mode, a workout or recovery mode, and none when the thing is already done.
3. An ignored notification is never re-sent; the thinning after 3 and 7 untouched days works and is restored by
   opening the app.
4. The four switches work, with the basic tap haptic and today's own progress kept when counters are off.
5. The lock screen shows neutral text by default and the detail switch works.
6. Nothing Atlas starts is time-sensitive.
7. The permission is asked once, after the first morning brief, and existing users see no change.
8. A home-screen widget shows whether today is closed.
9. User-asked notifications behave exactly as before.
10. Standing items: largest Dynamic Type and VoiceOver on every touched control; parity; `xcodebuild test` for
    BoopKit and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale; docs
    (`boop-ios.md`, `_platform-notifications.md` corrected, feature index, milestone); merged, installed on the
    phone, walked through live.

## Amire most adsz engedélyt

- **Beolvasztás** a fő ágba és **telepítés a telefonodra** (a telefon legyen feloldva; más munkamenettel egyeztetve,
  egyszerre csak egy telepít). **Szerverkiadás nincs**, a szerver nem változik.
- **Ami megváltozik a mostanihoz képest:**
  - A 12:30-as és a 16:00-s kitöltés-emlékeztető **alapból kikapcsol** (nálad is, egyszer); az „Atlas üzenetei”
    lapon visszakapcsolhatod.
  - A 07:30-as reggeli emlékeztető helyett egy üzenet jön a szokásos ébredésedkor: „Elkészült a reggeli
    összefoglalód”. Ha a reggeli időt korábban kézzel átállítottad, az marad.
  - A 20:00-s „holnap mérj” csengő megszűnik; egy fél mondat lesz az esti zárás üzenetében. A zárolt képernyőn
    alapból csak ennyi: „Holnap reggelre is van egy kérésem”; a mérést csak a részletes szöveg nevezi meg.
  - A déli és a délutáni emlékeztető, ha bekapcsolod, a te kérésed: **nem számít bele a napi kettőbe** (a
    specifikáció a három kitöltés-emlékeztetőt még együtt sorolta Atlas saját üzenetei közé).
  - Új felhasználótól az értesítés-engedélyt nem az indulásnál és nem az első kitöltés után kérem, hanem egyszer, az
    első reggeli összefoglaló után, egy lapon, ami megmondja, mi jön és mikor. Nálad, ahol már megvan az engedély,
    ez a lap nem jelenik meg.
  - „Teljes csend”: semmi nem szól, a saját emlékeztetőid sem. Az ébresztőid igen, és a heti újratelepítésre
    figyelmeztető szervizüzenet is.
  - A régi „Atlas emlékeztetői” lap helyére az új „Atlas üzenetei” lap kerül (ugyanazok a beállítások, két ajtóval:
    a fiókodnál és az Emlékeztetők oldalon).
- **Amit a kapcsolók ma még nem tudnak:** az „Atlas személyisége” kikapcsolva ma a beszélgetést állítja tényszerűre;
  a reggeli üzenet és a Ma szövegei az 1. csomaggal (Atlas hangja) követik. A „Számlálók és ünneplés” a ma meglévő
  sorozatokat, összesítőket és ünneplő animációkat rejti el; amit a 2. és az 5. csomag hoz, azt ők kötik rá. Mindkettő
  külön feladatként fel van írva.
- **Éles adat nem változik**, új költség nincs.

## Sorting of what the look holds (spike, reviewed)

| Where | In front | Behind a door | Left out |
|---|---|---|---|
| Account sheet | four switches in one group, master mute in its own tray | „Mikor írjak” → the times sheet | — |
| Atlas üzenetei sheet | two own messages (switch, time, „own rhythm” line), two askable reminders, bedtime, lock-screen detail | — | the old sheet's „Zárás: perccel a lefekvés előtt” stepper (the close is 75 min before bed or a clock time set by hand) |
| Permission moment | what comes and when, two answers | — | — |
| Widget „Mai nap” | open / closed mark under the rows | — | — |

## What the look review changed (fresh-context agent, 2027-01-02; no Critical, 11 Important, all fixed on the spike)

- The neutral evening text no longer names the weigh-in; the lock-screen switch says exactly which two messages it
  covers.
- The times sheet has two heads, „Amit magamtól írok” and „Amit te kérsz”, and follows the account sheet: with
  Atlas's own messages off or the master mute on, the affected trays are fainter and a line says why.
- One treatment for everything the master mute holds back (fainter, „Teljes csend alatt szünetel” to the eye and to
  VoiceOver), the movement notice included.
- Widget: „Zárás hátravan” / „Lezárt nap”; the open empty state is unchanged from today; the mark also shows when
  only reminders are left.
- The switches' keys hold no dot (a dotted `@AppStorage` key does not update another view); checked live: the Ma
  card loses the streak without a relaunch. VoiceOver drops the forgiven-miss clause with counters off.
- Smaller: the bedtime stepper names itself at the largest sizes, a still-hook moved under `#if DEBUG`, the
  permission sheet's close button reads „Bezárom”, „napszámlálók” instead of „összesítők”.
- Carried into the tasks below: the widget writer must keep `closedDay` (Task 6), a swipe-down on the permission
  moment counts as „Most nem” and the sheet moves from the account sheet to Ma (Task 4), an alarm that fell back to
  a notification still rings under the master mute (Task 3), the habit tick's own success haptic stays with counters
  off (Task 5).

## Review Focus

- A phone left untouched for 8 days, then opened at 23:00: both messages come back from the next day, nothing fires
  that night (test in Task 1).
- Bedtime target missing or unparsable, no sleep data at all: morning falls back to 07:30, evening to 21:30 (Task 1).
- Midnight between planning and firing: a close planned for today must not fire after the day was closed at 23:59;
  the refresh after a saved close removes it (Task 3).
- A settings file written by the current build (no new keys): decodes, migrates once, a second launch changes
  nothing (Task 2).
- A widget snapshot stored by the current build (no `closedDay`): decodes, shows „Nyitott nap” (Task 6).

---

### Task 1: The planner (pure, `BoopCore`)

**Files:** Create `ios/BoopKit/Sources/BoopCore/Ertesitesek/AtlasUzenetPlanner.swift`,
`ios/BoopKit/Sources/BoopCore/Ertesitesek/UsualWake.swift`; Test
`ios/BoopKit/Tests/BoopCoreTests/AtlasUzenetPlannerTests.swift`, `UsualWakeTests.swift`.

**Interfaces (produced):**

```swift
public struct Clock: Equatable, Codable, Hashable, Sendable { public var hour: Int; public var minute: Int }
public struct AtlasUzenetInput: Sendable {
    public var now: Date; public var calendar: Calendar
    public var messagesOn: Bool; public var muted: Bool
    public var morningOn: Bool; public var morningByHand: Clock?
    public var eveningOn: Bool; public var eveningByHand: Clock?
    public var usualWake: Clock?          // UsualWake.median
    public var bedtimeTarget: Clock?      // from the brief's bedtime target
    public var lastForegroundOpen: Date?
    public var morningDoneDays: Set<String>   // yyyy-MM-dd: morning check-in saved or the brief read
    public var closedDays: Set<String>
    public var workoutRunning: Bool; public var recovery: Bool
    public var weighInDueDays: Set<String>    // the evening of these days carries the weigh-in clause
}
public struct AtlasUzenet: Equatable, Sendable {
    public enum Kind: String, Sendable { case morning, evening }
    public var kind: Kind; public var day: String; public var fire: DateComponents; public var weighIn: Bool
}
public func atlasUzenetek(_ input: AtlasUzenetInput) -> [AtlasUzenet]
public enum UsualWake { public static func median(wakeTimes: [Date], calendar: Calendar) -> Clock? }
```

**Rules the tests pin (exact values):** horizon 7 days from today; times: morning = by hand, else `usualWake`, else
07:30; evening = by hand, else bedtime − 75 min, else 21:30. Quiet hours 22:00–06:00: an automatic time inside them
moves to the nearer edge (06:00 / 22:00), a time set by hand is kept. Nothing when `muted` or `!messagesOn`; a kind
off is skipped; a day in `morningDoneDays` / `closedDays` is skipped for its kind; `recovery` → nothing;
`workoutRunning` → nothing firing within the next 180 minutes; past times of today are skipped. Thinning: morning
only for days ≤ last open + 3, evening ≤ last open + 7 (no last open = today counts as the open). One entry per kind
per day, so ≤ 2 a day and ≤ 10 pending. `UsualWake.median`: median clock of the wake times of the last 14 nights,
`nil` under 5 nights.

- [ ] Write `AtlasUzenetPlannerTests` (one test per rule above plus the Review Focus cases 1 and 2) and
  `UsualWakeTests`; run `swift test --filter AtlasUzenetPlannerTests` in `ios/BoopKit` → fails to compile.
- [ ] Implement both files; run the filter again → pass. Commit `feat(ios): the planner of Atlas's own messages`.

### Task 2: Settings, one-time migration, last open

**Files:** Modify `ios/BoopKit/Sources/BoopCore/Reminders/BoopReminderSettings.swift`; Test
`ios/BoopKit/Tests/BoopCoreTests/BoopReminderSettingsTests.swift` (extend or create).

- New keys, all optional on decode: `morningByHand: Clock?`, `closeByHand: Clock?`, `rendVersion: Int` (default 0).
- `public mutating func migrateToRend()` (idempotent, guarded by `rendVersion < 1`): `noon.enabled = false`,
  `afternoon.enabled = false`; if `morning` differs from 07:30 then `morningByHand = Clock(morning.hour,
  morning.minute)`; `rendVersion = 1`. A fresh `init()` has noon/afternoon off and `rendVersion = 1`.
- Last foreground open: `AtlasKapcsolok.lastOpenKey` (`atlas.uzenet.utolso.megnyitas`, a `Date` in defaults), written
  only on `scenePhase == .active` in `RootView`, never from background refresh.

- [ ] Tests: old file (no new keys) → migrated once, second call no change; hand-set 06:50 morning kept; fresh init.
  Run → fail. Implement → pass. Commit.

### Task 3: Scheduling (`RitmusReminders` asks the planner; the weigh-in bell folds in; mute)

**Files:** Modify `ios/Boop/Ritmus/RitmusReminders.swift`, `ios/Boop/Ertesitesek/AtlasKapcsolok.swift`,
`ios/Boop/Nap/BedtimeReminder.swift` (`SystemReminderCenter.add`), `ios/Boop/Csengo/CsengoNotifier.swift`,
`ios/BoopKit/Sources/BoopCore/Csengo/CsengoRings.swift`, `ios/Boop/RootView.swift`,
`ios/Boop/App/BackgroundSyncHost.swift`; Test `ios/BoopTests/RitmusRemindersTests.swift`,
`CsengoNotifierTests.swift`, `ios/BoopKit/Tests/BoopCoreTests/CsengoRingsTests.swift`, new
`ios/BoopTests/AtlasCsendTests.swift`.

- `RitmusReminders.plan` builds an `AtlasUzenetInput` (ledger → done/closed days; `EdzesStore.sessionFile` exists →
  `workoutRunning`; persisted `MovementBasis.resting` / `brief.day.recovery` → `recovery`; weigh-in due from the
  `csengoRings` weight rule) and maps `atlasUzenetek` to requests: morning keeps the id
  `boop.ritmus.checkin.morning.<day>` (tap still opens the morning check-in), evening `boop.ritmus.close.<day>`;
  texts from `AtlasUzenetCopy` with `detail: AtlasKapcsolok.isOn(lockDetailKey)`; `interruptionLevel = .active`.
  Noon / afternoon stay in this family as they are, only when switched on.
- The weight ring leaves `csengoRings` (the menu ring stays); `CsengoNotifier.sync` cancels leftover
  `csengo-meres-*` pending ids once.
- Bedtime target and last plan inputs are persisted (defaults) so a cold background wake plans the same times.
- Refresh triggers: existing ones, plus a saved morning check-in or close, workout start / end, a switch change,
  foreground open (which also removes delivered `boop.ritmus.*` of past days).
- Master mute: `SystemReminderCenter.add` and `SystemCsengoRinger.schedule` return without scheduling while
  `AtlasKapcsolok.silenceKey` is on; switching it on removes all pending requests except `boop.expiry`; switching it
  off re-runs every family's refresh (the `RootView` refresh key includes the switch). AlarmKit alarms are untouched,
  and an alarm that fell back to a notification (`PEmlekeztetoRows.swift:194`) is exempt from the gate like
  `boop.expiry`: „Az ébresztőid igen” must stay true.
- Sign-out clears the `boop.ritmus.`, `boop.szokas.`, bedtime and bell families.
- The bedtime reminder is refreshed from the live refresh site (today only the retired `Nap/MaiView` does it).

- [ ] Tests first: ≤ 2 Atlas requests for any day; no request `.timeSensitive`; neutral vs detail body; done /
  closed / workout / recovery cases through the fake centre; a saved close removes today's pending close (Review
  Focus 3); leftover `csengo-meres-*` cancelled; mute on → fake centre receives no add and pending is cleared
  except expiry; mute off → families re-added; user-asked families produce byte-identical requests to `main` when
  mute is off (own reminder, chain, bedtime, menu ring). Run `xcodebuild test -only-testing:BoopTests/…` → fail.
- [ ] Implement → pass. Commit.

### Task 4: The permission moment

**Files:** Modify `ios/Boop/Porcelan/Ma/PMaPage.swift` (presents `PErtesitesKeres`),
`ios/Boop/Ritmus/RitmusReminders.swift:78` (no implicit ask), `ios/Boop/Porcelan/Indulas/PIndulasAtlas.swift` +
`IndulasModel.swift:397` (the onboarding step no longer raises the system question; its sentence stays for package 1
to reword), new `ios/BoopKit/Sources/BoopCore/Ertesitesek/ErtesitesKeres.swift`; Test
`ios/BoopKit/Tests/BoopCoreTests/ErtesitesKeresTests.swift`.

- `public func shouldAskNow(status: ReminderPermission, asked: Bool, briefRead: Bool) -> Bool` = status
  `.notDetermined` && !asked && briefRead. „Brief read” = the brief's opened text was closed or the morning check-in
  was saved, whichever comes first (flag `atlas.brief.olvasva`). Asked flag `atlas.ertesites.kerdezve` is set by
  either answer. „Igen, szólj” → `requestAuthorization([.alert, .sound])` then a refresh; „Most nem” → nothing more,
  ever (the switches and explicit switch-ons still ask: own reminder, chain reminder, bedtime, rest end). A
  swipe-down is „Most nem” (`onDismiss`). The spike's presentation from `PAccountSheet` (stills only) is removed.
- Existing users (status already decided) never see the sheet: covered by the pure function's test.

- [ ] Tests → fail → implement → pass. Commit.

### Task 5: The sheets on real data, the switches everywhere

**Files:** Modify `ios/Boop/Porcelan/Ertesitesek/PAtlasUzeneteiSheet.swift` (reads / writes `BoopReminderSettings`
through the store the old sheet used), `PAtlasKapcsolok.swift`, `ios/Boop/Porcelan/Keret/PAccountSheet.swift` (real
rhythm line), `ios/Boop/Porcelan/Emlekeztetok/PEmlekeztetokPage.swift:65` (opens the new sheet); Delete
`PAtlasEmlekeztetoiSheet` from `PEmlekeztetoSheets.swift`; counters switch in
`Szokasok/PSzokasokPage.swift`, `PSzokasokParts.swift`, `PSzokasHabitPage.swift`, `Ma/PMaBParts.swift`,
`Rutin/PRutinPage.swift`, `AHeted/PAHetedParts.swift`, `PAHetedPage.swift`, `PAHetedReward.swift`,
`Ritmus/PCheckinDone.swift`, `Boop/Edzes/WorkoutCeremony.swift`, `EdzesKozben/PKozbenParts.swift`,
`Mezociklusok/PMcReport.swift`; personality switch ↔ `ChatPreferences.personality` (`off` ⇔ `.factual`, the
previous value remembered and restored).

- Counters off hides streaks, totals and celebration animations and their celebration haptics; the plain tap haptic,
  the tick's own success haptic (`PMaBParts.swift:227`) and today's own progress (ring, today's ticks, today's
  numbers) stay. VoiceOver texts drop the hidden parts.
- With „Atlas saját üzenetei” off the „Mikor írjak” row reads „Most nem írok magamtól” and still opens the sheet.
- DEBUG still-hooks of the spike (`-pErtOpen`, `-pErtOwn`, `-previewNotify rend…`, `-pRendOnly`) stay DEBUG-only.

- [ ] Build; walk every touched screen on the iPhone 17 Pro Max at default and largest text, VoiceOver labels,
  swipe-down; counters on / off on each listed place. Commit per area.

### Task 6: The widget

**Files:** Modify `ios/Boop/Emlekeztetok/WidgetSnapshotWriter.swift` (sets `closedDay` from the ledger and reloads
the `boop.day` / `boop.next` timelines after a saved close; today line 20 rebuilds the snapshot without it and
`save()` at 37-38 ignores it when comparing, so both must carry it), `WidgetSnapshotBuilder.make` (carries it), `ios/BoopWidgets/DayWidgets.swift` (a second timeline
entry at the next midnight so „Lezárt nap” does not outlive the day); Test
`ios/BoopKit/Tests/BoopSharedTests/WidgetDayTests.swift`, `WidgetSnapshotBuilderTests.swift`.

- [ ] Tests: `closedDay == today` → `closed`; yesterday's `closedDay` → open; snapshot JSON without the key decodes
  (Review Focus 5). Fail → implement → pass. Commit.

### Task 7: Docs, gates, review, ship

- [ ] Docs: `docs/features/_platform-notifications.md` rewritten to the real state (families, ids, who asks for
  permission, the two-a-day rule, mute, thinning); `docs/features/boop-ios.md`; feature index row; milestone entry in
  `docs/milestones/roadmap.md`; decision `#TBD` in `14-decisions.md`; a line in `docs/IZLES.md` only if the owner
  rejected something.
- [ ] bd issues under `mezo-r36n9.635`: package 1 honours the personality switch in the brief, Ma and notification
  wording; packages 2 and 5 honour the counters switch; dead `WallNotifier` removal (own small issue).
- [ ] Gates: `xcodebuild test` for BoopKit and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`.
- [ ] Fresh-context review (most capable model) of the code written since the look review; fix Critical / Important.
- [ ] `git fetch`, rebase on `origin/main`, affected tests again, decision number, `--no-ff` merge via detached HEAD,
  `git push origin HEAD:main`, fast-forward the primary checkout.
- [ ] Phone install (agreed with the other sessions), live check: switches, the times sheet, a morning and an evening
  message with the time set a few minutes ahead, the widget after a close; then close the issue, tracker backup,
  `bd dolt push`, push; Hungarian report: merged · deployed (nothing to deploy) · installed.
