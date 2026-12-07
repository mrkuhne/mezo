# Boop világos S1 — kit, shell, Ma, score pages — Implementation Plan

> **For agentic workers:** executed inline (`superpowers:executing-plans`, house rule `munkamenet`); one final
> most-capable fresh-context review. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the orb-ring home with the agreed dark Bevel-direction shell (Ma · Napló · Edzés · Test + „+",
„Kérdezd Boopot" bar), a production design kit, the Ma page on real data and the three score detail pages; hide the
non-core areas behind one route guard without deleting code.

**Architecture:** A new kit folder `BoopDesign/Vilagos/` ports the S0 spike's dark `VilagosKit` (dark only). Pure
builders in `BoopCore` turn the day brief into ring models (`DailyScores`) and Health day totals into personal
baselines (`Vitals`); they carry all logic and the tests. A new `VilagosShell` becomes `ShellView`'s content in place
of `KezdolapView` (kept, unreferenced); Napló/Edzés/Test host today's rooms as clean placeholders. `ShellView`'s
page-level presentations stay where they are (boop-ios.md §9).

**Tech Stack:** SwiftUI (iOS 26: `glassEffect`, `MeshGradient`, `Canvas`), Swift Testing / XCTest as already used in
`BoopKit/Tests` and `ios/BoopTests`, HealthKit through the existing `HealthReader` protocol.

**Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` (§5.1–5.3, §5.8, §8, §10 contract,
§11 look). Executable look: `docs/design_2.0/prototypes/boop-ios-spike/BoopSpike/Vilagos{Kit,Ma,Regen}.swift`,
screenshots `vilagos-v2-0{5,6,7,8}-sotet-*.png`, `vilagos-v2-09-tanul.png`, `vilagos-v2-11-sotet-nincs-adat.png`.

## Global Constraints

- Dark only (decision #202): ground `#0D0C0F`, ink white / 64 % / 36 %, track + hairline white 8 %, card radius 24
  continuous, fill white 8.5 %→3.5 %, border white 14 %→3 %, no shadow (spec §11 tables verbatim).
- Hues: Terhelés `#FA8521`/`#FFC74D`, Regeneráció `#21B880`/`#8CE6A8`, Alvás `#6E5CF2`/`#B39EFF`; better `#21A86B`,
  worse `#ED5C45`; macros fehérje `#F26185`, szénhidrát `#FAB833`, zsír `#669EFA`.
- Rings: Ma 86 pt / stroke 9, detail 200 pt / stroke 16; sweep 1.0 s ease-out, none under reduced motion; never 0 for
  missing data; Terhelés may exceed 100 % (marker on the track, label carries the real number).
- Type: Dynamic Type styles only; gauges and the tab bar cap at `.xxLarge`, everything else scales; VoiceOver label
  on every control.
- No emoji, never „Mezo" in a visible string, no Bevel name/assets/copy.
- Hidden = unreachable, code and data stay; no file under a hidden area is deleted.
- Do not touch `backend/`, `api/`, `ios/BoopKit/Sources/BoopAPI/**`, `ios/Boop.xcodeproj/**` (file-system
  synchronized groups: new Swift files need no project edit), `Package.swift`.
- Regenerációs learning threshold = 14 nights (`BoopScores.MIN_NIGHTS_FOR_FORMA`).

## Review Focus

1. **Old server / missing `terheles`** (field absent or `null`) → Terhelés ring shows the no-data state, Ma still
   renders; pinned in Task 1 and Task 2 tests.
2. **First launch without Health permission or with < 7 days of vitals** → Egészségfigyelő and value cards say
   „Még tanulom (n/7 nap)" / „Nincs engedély", never a made-up range; pinned in Task 3.
3. **A hidden area asked for from outside the UI** (a reminder notification tap, an old `@SceneStorage("tab")` value
   „terv", a widget link, `router.openReview()`) → nothing opens, the shell stays on its tab; pinned in Task 7.
4. **Offline / brief fetch fails with a cached brief** → Ma shows the cached day with a quiet „Nem frissült" line;
   with no cache, ring no-data states + retry; pinned in Task 2 (model) and checked in the walkthrough.
5. **Terhelés over 100 % and a past day picked from the date menu** → ring full + marker + „112 %"; a past day shows
   that day's brief and the header says the date, not „Ma"; pinned in Task 2.

---

## File structure

| Path | Responsibility |
|---|---|
| `ios/BoopKit/Sources/BoopCore/Morning/Brief.swift` | + `Brief.Terheles` mirror of `BoopBrief.terheles` |
| `ios/BoopKit/Sources/BoopCore/Scores/DailyScores.swift` (new) | brief → three `ScoreRing` models + captions |
| `ios/BoopKit/Sources/BoopCore/Vitals/Vitals.swift` (new) | day totals → per-vital reading, personal normal range, Egészségfigyelő summary |
| `ios/BoopKit/Sources/BoopCore/Vitals/VitalsStore.swift` (new) | 30-day Health read through `HealthReader`, cached, loads behind |
| `ios/BoopKit/Sources/BoopDesign/Vilagos/*.swift` (new) | VK tokens, card, heads, number, ring, score ring, Boop dot + message card, trend card + glow line, tick bar, tick dial, dots, hero panel, timeline row, bottom chrome |
| `ios/Boop/Shell/VilagosShell.swift` (new) | tab state, chrome, tab content, chat + room covers |
| `ios/Boop/Shell/HiddenAreas.swift` (new) | the one route guard |
| `ios/Boop/Shell/ShellView.swift`, `RitmusRouter` call sites | host `VilagosShell`, route destinations through the guard |
| `ios/Boop/Ma/MaPage.swift`, `MaCards.swift`, `ScoreDetailPage.swift`, `ScoreDetailContent.swift` (new) | Ma page and the three detail pages |
| `ios/Boop/Capture/CaptureSheet.swift` | doors trimmed per §5.8 |
| `ios/Boop/BoopChat/BoopTabView.swift` | restyled to the kit |
| `ios/Boop/Connect/PreviewTransport.swift` | brief fixture gains `terheles` (states via `-previewTerheles`) |

---

### Task 1: `Brief.terheles` in BoopCore

**Files:** Modify `ios/BoopKit/Sources/BoopCore/Morning/Brief.swift`; Test `ios/BoopKit/Tests/BoopCoreTests/BriefTerhelesTests.swift`

**Interfaces — Produces:** `public struct Brief.Terheles: Sendable, Equatable { score: Int?; targetMin: Int?;
targetMax: Int?; state: State }`, `enum State: String { nodata, learning, under, in, over }` (unknown raw → `.nodata`);
`public var terheles: Brief.Terheles? = nil` on `Brief`, mapped from `b.terheles` (generated optional).

- [ ] Test `terhelesMapsAllFields` (JSON with `{"score":34,"targetMin":20,"targetMax":40,"state":"in"}` → equal),
  `terhelesAbsentIsNil` (old payload), `terhelesNullScoreIsNoData` (`{"score":null,"state":"nodata"}`) — fixtures via
  `Brief(json:)`.
- [ ] Run `xcodebuild test … -only-testing:BoopCoreTests/BriefTerhelesTests` → FAIL; implement; → PASS.
- [ ] Add `terheles` to `PreviewTransport`'s brief JSON (default `in` 34 / 20–40; `-previewTerheles over|nodata|learning|absent`).
- [ ] Commit `feat(boop): Terhelés on the app's brief model (mezo-r36n9.288.3)`.

### Task 2: `DailyScores` — the three ring models

**Files:** Create `ios/BoopKit/Sources/BoopCore/Scores/DailyScores.swift`; Test `…/BoopCoreTests/DailyScoresTests.swift`

**Interfaces — Produces:**
```swift
public enum ScoreKind: String, CaseIterable, Sendable { case terheles, regeneracio, alvas }
public struct ScoreRing: Sendable, Equatable {
    public let kind: ScoreKind
    public let percent: Int?              // nil = no data; may exceed 100 (Terhelés)
    public let band: ClosedRange<Int>?    // Terhelés target band in %
    public let learning: (done: Int, of: Int)?   // Regeneráció only (Equatable by hand)
    public let caption: String            // under the Ma ring
    public let accessibility: String      // full sentence for VoiceOver
    public var fraction: Double? { percent.map { min(Double($0) / 100, 1) } }
    public var over: Bool { (percent ?? 0) > 100 }
}
public func dailyScores(_ brief: Brief?) -> [ScoreRing]   // always 3, order terheles, regeneracio, alvas
public func sleepDuration(_ minutes: Int) -> String        // 466 → "7 ó 46 p"
```
Rules: Alvás = `metric(.alvas).score`, caption = sleep duration or „Nincs mai adat". Regeneráció =
`metric(.forma).score`; `brief.state == .learning` or score nil with `nightsKnown < 14` → learning
`(min(nightsKnown,14), 14)`, caption „Még tanulja a szokásod"; else caption = forma metric `caption` if non-empty,
otherwise „Nincs mai adat". Terhelés from `brief.terheles`: absent/`nodata` → no data, caption „Nincs mai adat";
`learning` → percent shown, caption „Tanulom a célod"; band present → caption „Mai cél 20–40 %". `nil` brief → three
no-data rings.

- [ ] Tests: `nilBriefGivesThreeNoDataRings`, `terhelesBandCaption` (34, 20–40 → "Mai cél 20–40 %", band 20...40),
  `terhelesOver100KeepsRealNumber` (112 → percent 112, fraction 1, over true), `terhelesAbsentIsNoData`,
  `regeneracioLearningSegments` (state learning, nightsKnown 5 → learning (5,14), percent nil),
  `alvasCaptionIsDuration` (totalMin 466 → "7 ó 46 p"), `noDataIsNeverZero` (score nil → percent nil).
- [ ] FAIL → implement → PASS → commit `feat(boop): daily score rings from the brief (mezo-r36n9.288.3)`.

### Task 3: `Vitals` — personal baselines + Egészségfigyelő

**Files:** Create `ios/BoopKit/Sources/BoopCore/Vitals/{Vitals.swift,VitalsStore.swift}`; Test `…/BoopCoreTests/VitalsTests.swift`

**Interfaces — Produces:**
```swift
public enum VitalKind: String, CaseIterable, Sendable { case restingHr, hrv, respRate, spo2, wristTemp, steps, activeKcal }
public enum Polarity: Sendable { case higherBetter, higherWorse, neutral }
public struct VitalReading: Sendable, Equatable {
    public let kind: VitalKind
    public let today: Double?             // latest day (today, else last night's value for overnight vitals)
    public let series: [Double?]          // 30 days, oldest first, gaps nil
    public let normal: ClosedRange<Double>?   // p20…p80 of the earlier days; nil while calibrating
    public let calibrating: (have: Int, need: Int)?   // need = 7
    public var status: VitalStatus { get }   // .inRange, .better, .worse, .calibrating, .missing
}
public func vitalReadings(_ days: [DayTotals], today: String) -> [VitalKind: VitalReading]
public struct HealthWatch: Equatable { public let checked: Int; public let normal: Int; public let off: [VitalKind] }
public func healthWatch(_ r: [VitalKind: VitalReading]) -> HealthWatch?   // over restingHr, hrv, respRate, spo2, wristTemp; nil if none checkable
@MainActor @Observable public final class VitalsStore { public init(reader: HealthReader?, clock: @escaping () -> Date = Date.init)
    public private(set) var readings: [VitalKind: VitalReading]; public private(set) var denied: Bool
    public func load(force: Bool = false) async }
```
Polarity: restingHr higherWorse, hrv higherBetter, respRate higherWorse, spo2 higherBetter, wristTemp neutral (outside
either way = off), steps/activeKcal higherBetter. Status: outside `normal` on the good side → `.better`, bad side →
`.worse`, neutral outside → `.worse`. Store: one `dayTotals(from: today-30, to: now)` read, no re-read within 10 min
unless `force`, keeps the last readings on error.

- [ ] Tests: `calibratingUnderSevenDays` (5 days → calibrating (5,7), normal nil, status .calibrating),
  `normalIsP20toP80OfEarlierDays`, `restingHrAboveNormalIsWorse`, `hrvAboveNormalIsBetter`, `missingTodayIsMissing`
  (never 0), `healthWatchCountsFive` (all in range → checked 5, normal 5), `healthWatchListsOff`,
  `storeKeepsReadingsOnError` (stub reader throws on second load).
- [ ] FAIL → implement → PASS → commit `feat(boop): personal vital baselines and the health watch (mezo-r36n9.288.3)`.

### Task 4: The kit — `BoopDesign/Vilagos/`

**Files:** Create `VKTokens.swift`, `VKCard.swift` (VKCard, VKCardHead, VKSectionTitle, VKStatus, VKNumber),
`VKRing.swift` (VKRingSpec, VKRing, VKScoreRing), `VKBoop.swift` (VKBoopDot, VKBoopMessageCard), `VKChart.swift`
(VKGlowLine, `vkSmoothPath`, VKTrendCard), `VKGauges.swift` (VKTickBar, VKTickDial, VKDots), `VKHero.swift`
(VKHeroPanel with mesh presets `.ma`, `.terheles`, `.regeneracio`, `.alvas`, `.nodata`), `VKTimeline.swift`
(VKTimelineRow), `VKChrome.swift` (VKBottomChrome, VKTopButtons). Test `ios/BoopKit/Tests/BoopDesignTests/VilagosKitTests.swift`.

**Interfaces — Produces:** port of the spike's dark branch only (drop `VTheme`/light paths; tokens are statics on
`VK`). Additions over the spike: `VKRingSpec(over: Bool)` draws a 3 pt white-90 % marker across the track at 12
o'clock when over; `VKBoopMessageCard(title:body:time:onOpen:)` with the last lines faded; `VKTrendCard(icon:title:
value:unit:status:series:band:hue:onOpen:)` (`series` empty → no chart, „Még nincs elég adat"); pure helpers
`vkDotsOn(cols:rows:fraction:) -> Int`, `vkBandTrim(_ band: ClosedRange<Int>) -> ClosedRange<Double>` (clamped 0…1),
`vkTicksOn(count:fraction:) -> Int`. `VKBottomChrome(tab: Binding<VKTab>, onAsk:, onPlus:)`, `enum VKTab: String,
CaseIterable { case ma, naplo, edzes, test }` with the spike's titles and SF Symbols.

- [ ] Tests for the three pure helpers (`vkDotsOn(9,2,0.5) == 9`, clamp at 0 and 1, `vkBandTrim(20...140) == 0.2...1.0`,
  `vkTicksOn(44, 0.709) == 31`).
- [ ] FAIL → port → PASS. DEBUG gallery screen `-preview vilagosKit` (every ring state incl. over-100, learning, no data;
  cards; trend with gap) in `ios/Boop/Shell/VilagosKitGallery.swift`; screenshot it on the own simulator.
- [ ] Commit `feat(boop): dark Világos design kit (mezo-r36n9.288.3)`.

### Task 5: Ma page

**Files:** Create `ios/Boop/Ma/MaPage.swift`, `ios/Boop/Ma/MaCards.swift`.

**Interfaces — Consumes:** `dailyScores`, `healthWatch`, `VitalsStore`, `MorningStore` (`brief`, `load(date:)`),
`EtelStore`/`etelDayPoints`, `dayMoments(_:cap:)`, `maiCopy`. **Produces:** `MaPage(onScore: (ScoreKind) -> Void,
onTab: (VKTab) -> Void, onChat: () -> Void)`.

Top to bottom per spec §5.2 on `VKHeroPanel(.ma)`: date button („Ma" + „dec. 7., hétfő" + chevron → menu of the last
14 days, loads that day; a past day shows its date as the eyebrow and no greeting), greeting (`greeting()`), the
glass capsule with profile (`openAccount`); three `VKScoreRing` buttons → `onScore`. Then `VKBoopMessageCard`
(title = forma headline, body = `brief.brief` lines joined, time = `generatedAt` HH:mm, open → `onChat`); Kaja card
(kcal so far / target, three macros as `VKDots` 7×3 — fehérje vs `proteinTarget`, szénhidrát and zsír vs their share
of `kcalTarget` at 50 % / 30 % — trailing „Étel-pontszám N"; tap → Étel room); Sport card (gym `session` or first
`sport`, minutes / exercises, `Indítás` → Edzés tab when not done, „Kész" tick when done; steps `VKTickBar` vs
`stepsGoal`; no session and no sport → „Ma pihenőnap" + steps only); Egészségfigyelő (`healthWatch` → „Minden a
megszokott tartományban" or what is off, `VKTickDial` „5/5 normál"; calibrating/denied copy; tap → Test tab);
Idővonal (`dayMoments(brief, cap: 12)` as `VKTimelineRow`s). Loading: rings in no-data state, cards as quiet
placeholders; fetch failed with a brief → cached day + „Nem frissült · Újra"; no brief → „Most nem érem el Boopot" +
retry. Whole cards are buttons with VoiceOver labels; content fades under the bottom chrome.

- [ ] Build; launch with `-preview shell` on the own simulator (default, `-previewTerheles over`, learning brief,
  `nodata`, largest Dynamic Type, iPhone SE width); screenshots next to the spike's.
- [ ] Commit `feat(boop): Ma page on the day brief (mezo-r36n9.288.3)`.

### Task 6: Score detail pages

**Files:** Create `ios/Boop/Ma/ScoreDetailPage.swift` (shared pattern), `ios/Boop/Ma/ScoreDetailContent.swift`
(per-kind data). **Produces:** `ScoreDetailPage(kind: ScoreKind, onBack: () -> Void, onChat: () -> Void)`.

Pattern per spec §5.3 / spike `VilagosRegen`: glass back + info button (info sheet: what the score means, from the
handbook copy), title, date line, `VKRing` 200/16 on `VKHeroPanel(kind)`, baseline line under it, two value cards,
Boop interpretation (`metric.sentence`; Terhelés: band + state sentence built in `ScoreDetailContent`), „Miért nincs
adat?" card when the ring has no data (no permission / no watch night / learning n/14), Idővonal filtered to the
score's moments, Trendek. Per kind:
- **Regeneráció:** value cards Nyugalmi HRV + Nyugalmi pulzus (today vs normal from `VitalsStore`); trends HRV,
  nyugalmi pulzus (30 days, band = normal).
- **Alvás:** value cards Alvásidő + Mélyalvás (brief sleep); trends mélyalvás (`deepSleepWeek`, 7 days, band = its
  p20–p80 when ≥ 5 values), nyugalmi pulzus.
- **Terhelés:** value cards Lépés + Aktív energia (brief day, vs vitals normal); trends lépés, aktív energia (30 days).
No score-history curve (the % per day) in S1 — see „Eltérések" below. Ghosted neighbour days are left out.

- [ ] Build; screenshots of all three kinds in data / learning / no-data states.
- [ ] Commit `feat(boop): score detail pages (mezo-r36n9.288.3)`.

### Task 7: Shell, route guard, „+" trim, chat restyle

**Files:** Create `ios/Boop/Shell/VilagosShell.swift`, `ios/Boop/Shell/HiddenAreas.swift`; Modify
`ios/Boop/Shell/ShellView.swift` (body hosts `VilagosShell`; `KezdolapView` stays in the tree unreferenced),
`ios/Boop/Shell/BoopDestination.swift`, `ios/Boop/Capture/CaptureSheet.swift`, `ios/Boop/BoopChat/BoopTabView.swift`,
plus the entrances listed under „Guard call sites". Test `ios/BoopTests/HiddenAreasTests.swift`, `VilagosShellRoutingTests.swift`.

**Interfaces — Produces:**
```swift
enum HiddenArea: CaseIterable { case penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok, receptek }
func isHidden(_ d: BoopDestination) -> Bool
func isHidden(_ pick: CapturePick) -> Bool
enum ShellPlace: Equatable { case tab(VKTab), room(RoomEntry), chat, score(ScoreKind) }
func shellPlace(for d: BoopDestination) -> ShellPlace?   // nil = hidden or .home-with-nothing
```
Routing: `.home`/`.nap(.ma)` → tab Ma; `.nap(.napok)` → tab Napló; `.room(.mozgas)` → tab Edzés; `.room(.alvas)`,
`.room(.suly)` → tab Test then that room as a cover; `.room(.fuel)`, `.room(.sport)` → room cover over the current
tab; `.chat` → chat cover; hidden hues (`.penz`, `.level`, `.evad`, `.pulzus`, `.forma`) → nil. Restored
`@SceneStorage("tab")` values map through the same function (old „terv" → nil). Tabs: Ma = `MaPage`; Napló =
`NapokOnlyRoom` (its „Ma" switch → Ma tab); Edzés = the Edzés room (`NapView(initialRoom: .mozgas)`); Test = a clean
kit page with two cards, Alvás and Súly, opening those rooms (S5 replaces it). Rooms get `nkFloatingPlus` false and a
bottom inset for the chrome; their back goes to the Ma tab. `@SceneStorage("vtab")` keeps the tab. „Kérdezd Boopot"
→ `BoopTabView` as a full-screen cover, restyled: `VK.ground`, kit cards for Boop's turns, glass input.
„+" sheet: Kiadás and Emlékeztető doors removed, `isHidden(pick)` guard in `handle`; „Edzés indítása" → Edzés tab.
`RitmusRouter.openReminders/openNewReminder/openReview` become no-ops behind the guard; reminder and weekly-review
notifications are not scheduled while hidden. Background jobs feeding hidden UI keep running (listed in the report).

**Guard call sites** (recon 2026-12-07; each a one-line `HiddenAreas` check, nothing deleted):
- Notification taps: `Nap/BedtimeReminder.swift` `handleTap` — weekly-review and reminder routes → no-op (check-in,
  close, workout, rest-end stay).
- Schedulers: `RootView.swift` stops mounting `WeeklyReviewTriggers` and `ReminderTriggers`;
  `Emlekeztetok/ReminderScheduler.swift` `refresh` removes its own pending requests and AlarmKit alarms and schedules
  none while hidden (covers the `BackgroundSyncHost` cold path); `WeeklyReviewReminder` cancels its request.
  `ReminderHub` itself stays (rest-end alarm, bedtime reminder use it).
- Widgets: `Emlekeztetok/WidgetSnapshotWriter.swift` writes an empty reminder list while hidden (Day / Lock / Next
  widgets then show no reminder rows).
- „+": Kiadás, Emlékeztető doors and the Recept / Kamra food chips go (spec §8: composer recipe/pantry entrances);
  the composer's own `.recipe`/`.pantry` entrances are not offered.
- Rooms reached from the tabs: `Nap/NapView.swift` drill → hidden hues build nothing; `Nap/AreaRoom.swift`
  `otherAreas` / Pulzus row filter hidden hues; `Nap/DaySheet.swift` hides `DayCapacityBlocks` + Átrendezés;
  `Edzes/EdzesRoom.swift` hides the Évad (`onOpenSeason`) door (Éves terv and the block week-review stay — they are
  Edzés); `Suly/SulyTabs.swift` hides the Évad goal link; `Etel/EtelRoom.swift` shows only the Ma tab (Receptek ·
  Kamra · Hét hidden, menu/list cards hidden) and hides the supplement „Emlékeztess" toggle.
- The old Ma page (MaWall, MaReminders, WallNotifier) is no longer mounted anywhere; already-pending wall
  notifications expire within the day.

- [ ] Existing tests that pin removed doors are updated, not deleted wholesale: `CaptureSheetTests` (door list),
  `MaFoodRowsTests` (food chips), `BoopDestinationTests` („terv" restore); `KezdolapRingTests` stays green (ring code kept).
- [ ] Tests: `reminderSchedulerSchedulesNothingWhileHidden` (in `ReminderSchedulerTests`), `hiddenHuesAreUnreachable` (each hidden hue → `shellPlace == nil`), `oldTervKeyOpensNothing`,
  `edzesRoomIsTheEdzesTab`, `alvasRoomOpensOverTest`, `capturePenzAndReminderAreHidden`, `napokIsNaploTab`.
- [ ] FAIL → implement → PASS; build; walk every tab, the bar, „+", a notification-tap preview (`-previewOpen
  reminderNew` must open nothing), chat.
- [ ] Commit `feat(boop): four-tab shell, Boop bar, hidden areas behind one guard (mezo-r36n9.288.3)`.

### Task 8: Gates, docs, review, ship

- [ ] `xcodebuild test` BoopKit-Package and Boop (commands in `ios/README.md`) on the own simulator — green.
- [ ] `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] Docs: `docs/features/boop-ios.md` (new shell, kit, Ma, detail pages, hidden areas, guard), feature-index row,
  dated milestone entry; handbook pages under `docs/boop-handbook/` (Ma, the three scores, navigation, hidden areas);
  `_jegyek.json` row, `_kiadasok.json` row (merge sha), `_dontesek.json` only if the owner decides something new.
- [ ] Final fresh-context review (most capable model) of the branch; fix Critical/Important with failing tests first.
- [ ] Rebase on `origin/main` → local `--no-ff` merge (detached HEAD) → `git push origin HEAD:main` → codemap regen
  check → fast-forward the primary checkout.
- [ ] `ios/scripts/install-on-phone.sh` → walk through on the phone (Ma, each ring → detail, each tab, „+", Boop bar).
- [ ] Notion sync once (`boop-notion-sync` worker), `check-beads-backup --fix`, `bd close`, push, Hungarian report with
  screenshots.

## Kész, ha…

- [ ] Bottom bar Ma · Napló · Edzés · Test + separate „+", „Kérdezd Boopot" bar on all four tabs opens the restyled chat.
- [ ] Ma shows the three rings on real data (Terhelés band / over-100 / no data; Regeneráció learning n/14; Alvás
  duration), Boop's card, Kaja, Sport, Egészségfigyelő, Idővonal; every card opens its place.
- [ ] Each ring opens its detail page (header, big ring, two value cards, interpretation, „Miért nincs adat?" when
  missing, idővonal, trends with personal band).
- [ ] Napló / Edzés / Test open today's Napok, Edzés room, Alvás + Súly rooms — nothing core lost (parity: every
  control and data field of those screens still reachable).
- [ ] „+" offers exactly: étel (fotó, szöveg, vonalkód), víz, edzés indítása, sport, súly, check-in, napló, alvás
  (+ étrend-kiegészítő kept); any of them ≤ 2 taps from Ma.
- [ ] Pénz, Levél, Évad, Energia, Forma room, kapacitás, emlékeztetők, receptek/kamra/heti menü unreachable from tabs,
  „+", notifications, deep links, widgets; code untouched otherwise; guard tests green.
- [ ] Bar (playbook §9): largest Dynamic Type, VoiceOver labels on every touched control, iPhone SE width, reduced
  motion (no sweep), empty / loading / error / offline states, cached brief shows instantly, no heavy work at launch
  (vitals load behind); smooth scroll on Ma and a detail page.
- [ ] Looks match the S0 dark spike by eye, side by side; no emoji, no „Mezo".
- [ ] Gates: BoopKit + Boop `xcodebuild test` green, codemap regenerated, lint-docs 0/0.
- [ ] Docs + handbook updated; merged to main; installed on the phone and walked through; Notion synced; issue closed.

## Eltérések a tervtől (known at planning time)

- **No per-day score curve** (Regeneráció/Alvás/Terhelés % over 30 days) on the detail pages: the server keeps no
  score history and fetching past briefs can trigger new AI generation. Trends show the measured values (HRV, pulse,
  sleep, steps, energy) with the personal band instead. Follow-up issue under the programme: a score-history read on
  the server.
- **Ghosted neighbour days** at the hero ring's edges are left out (same reason).
- **Egészségfigyelő** is computed on the phone from Health (30 days, needs 7 days to calibrate); S5 extends it.

## Amire most adsz engedélyt

- Merge to main and push; install on the phone (please keep it unlocked during the install).
- Hiding Emlékeztetők also **silences the reminder notifications and alarms you set** (and the Sunday weekly-review
  notification); the reminders stay stored and come back if the area is un-hidden. The bedtime reminder and the
  rest-end alarm keep working.
- Small guard edits in files no running work claims: Étel room, Edzés room, Súly tabs, Nap day sheet / area room /
  room switch, reminder scheduler + widget writer, notification tap handler.
- No production data change, no backend change, no new spending.
