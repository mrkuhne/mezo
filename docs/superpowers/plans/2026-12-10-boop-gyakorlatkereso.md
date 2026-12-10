# Boop — közös gyakorlatkereső Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, this repo's default — `munkamenet`).
> Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One exercise finder — search, muscle chips, gym/history toggles, rich rows with the last top set, a detail
page with the technique video and history, multi-select add — used by Egyedi edzés, the mezociklus day editor and
the mid-workout swap.

**Architecture:** Pure finder logic in `BoopCore/Train/Finder*.swift` (items over both catalogue types, history index,
filters → sections, selection), unit-tested. One SwiftUI finder in `ios/Boop/Edzes/Kereso/` configured by a mode;
the three existing sheets become thin wrappers that feed it data and turn its picks into today's add / replace /
swap calls. No backend or API change: the server's catalogue JSON already carries `videoUrl`, `imageEndUrl`,
`secondaryMuscles`, `fatigue`; history comes from `GET /api/train/exercise-records`.

**Tech Stack:** Swift 6, SwiftUI (iOS 27 SDK, existing deployment target), Swift Testing (`@Test`), BoopDesign VK kit.

**Spec:** `docs/superpowers/specs/2026-12-10-boop-gyakorlatkereso-design.md` (owner OK 2026-12-10).
**Approved spike:** branch `spike/boop-gyakorlatkereso` (`ios/Boop/GyakorlatKeresoDemo/KeresoDemo.swift`, screenshots
`docs/superpowers/specs/assets/gyakorlatkereso/`), owner OK 2026-12-10. The spike is the look reference; copy its view
code where it fits, never its fixtures into production.
**Issue:** mezo-r36n9.372 · **Branch:** `feat/boop-gyakorlatkereso` (has the spec commit).

## Global Constraints

- iPhone only; no backend, API contract or DB change. The phone ranks nothing: suggestions, reasons, prescriptions
  and server labels stay the server's.
- Match rule everywhere: `folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "hu"))`
  on name + Hungarian muscle words, precomputed once per item.
- Hungarian copy, no emoji, never "Mezo" visible. Exact copy: "Keresés név vagy izom szerint", "Ami a termemben van",
  "Csináltam már", "Szűrők törlése", "Ajánlom", "Ajánlom · a hét kevés izmaira", "Legutóbb csináltad",
  "Legutóbb {set}", "Még nem csináltad", "nincs hozzá eszközöd", "legutóbb fájt",
  "{n} gyakorlat elrejtve — nincs hozzá eszközöd" + "mutasd", "Nincs találat", "{n} hozzáadása", "Törlés",
  "Ezt választom", "Kijelölöm", "Kijelölés törlése", "Ezt cseréled", "Ehhez nincs eszközöm", "Nem esik jól",
  "Most nem érem el az ajánlásokat — a teljes listából választhatsz.", "Nincs videó".
- Look: VK tokens (`VK.ground/ink/ink2/ink3/fg/terheles/terheles2/hairline`), `VKHeroPanel(tone: .terheles)`, chips as in
  the spike, `NKCarousel` for Ajánlom (never inside a card). Row picture: catalogue photo (`NKRemoteThumb`, 56 pt);
  without one, the cropped body map (`VKMuscleMark(..., crop: true)`) on a dark tile.
- Dynamic Type to `.accessibility5` without clipping (the carousel height grows with the type size), VoiceOver labels on
  every control, reduced motion respected, smallest iPhone width, smooth scroll on the full catalogue.
- The "Ami a termemben van" toggle is per-search and on by default; it never writes `GymProfile`.
- Player swap write path (`EdzesStore.swapExercise`, `pickSwap`) is untouched.

## Review Focus

1. **Typing in the planner with no accents** ("hatlab") must find accented names — today's planner misses them
   (Task 2 test `foldsAccentsAndCase`).
2. **A name-only history record** (nil `catalogId`) still shows its last set on the matching row, and two catalogue
   rows with the same folded name both get it (Task 1 test `nameOnlyRecordAttachesToEveryFoldedNameMatch`).
3. **All rows hidden by the gym toggle** must not look like "no exercises": the hidden line and the no-result state
   name the toggle (Task 2 test `gymToggleCountsWhatItHides`; Task 4 preview state `-previewKereso rejtett`).
4. **Ticking the same exercise in Ajánlom and Mind** adds it once, with the suggestion's prescription (Task 2 test
   `selectionIsOnePerExerciseAndPrefersTheSuggestionPrescription`).
5. **Stale suggestion answers** after fast chip changes in the mezociklus add must not overwrite newer ones (Task 6
   test `aStaleSuggestAnswerIsIgnored`).

---

### Task 1: Finder items and history index (BoopCore)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Train/FinderItem.swift`
- Modify: `ios/BoopKit/Sources/BoopCore/Train/PlanWire.swift:72-85` (decode more of the catalogue JSON)
- Modify: `ios/BoopKit/Sources/BoopCore/Train/TrainModels.swift:504` (`CatalogExercise.secondaryMuscles`) and its
  mapping in `TrainClient.swift:~305`
- Test: `ios/BoopKit/Tests/BoopCoreTests/FinderItemTests.swift`

**Interfaces:**
- Produces:
  - `public struct FinderItem: Identifiable, Hashable, Sendable { id: UUID; name: String; muscle: String;
    secondary: [String]; type: ExerciseType?; gear: [String]?; fatigue: Double?; imageStart: String?;
    imageEnd: String?; video: String?; group: String /* SubMuscles group id */; key: String /* folded search key */ }`
  - `FinderItem.init(_ c: CatalogExercise)`, `FinderItem.init?(_ w: WireCatalogItem)` (nil for a non-UUID id)
  - `FinderItem.enriched(with other: FinderItem?) -> FinderItem` — fills nil media/secondary from another source
  - `public struct FinderRecord: Sendable, Equatable { catalogId: UUID?; name: String; sessionCount: Int;
    recent: [RecordSet]; best: RecordSet? }` with `init(_ r: ExerciseRecord)`
  - `public struct FinderHistory: Sendable { init(_ records: [FinderRecord], items: [FinderItem]);
    func of(_ id: UUID) -> FinderRecord?; static let empty }` — joins by UUID, then folded name (all matches)
  - `public func finderFold(_ s: String) -> String`
  - `public func finderSetText(_ s: RecordSet) -> String` → "80 kg × 8", "testsúly × 9" when `weightKg == nil`,
    comma decimal ("62,5 kg × 10")
  - `WireCatalogItem` gains optional `videoUrl`, `imageEndUrl`, `fatigue: Double?`, `secondaryMuscles: [String]?`
  - `CatalogExercise` gains `secondaryMuscles: [String]?` (default nil in init)

- [ ] **Step 1: Write the failing tests** — `FinderItemTests`:
  `wireItemWithNonUUIDIdIsDropped`, `itemGroupComesFromSubMuscles` (`"back-mid"` → `"back"`, `"quad"` → `"legs"`),
  `keyFoldsNameAndMuscleWords` (key of "Hátláb" contains `"hatlab"` and `"hat"`),
  `historyJoinsByIdFirst`, `nameOnlyRecordAttachesToEveryFoldedNameMatch`, `recordWithoutMatchIsIgnored`,
  `setTextFormats` ("80 kg × 8", "62,5 kg × 10", "testsúly × 9"), `wireDecodesVideoAndSecondary` (decode a JSON
  sample with `videoUrl`, `imageEndUrl`, `secondaryMuscles`).
- [ ] **Step 2: Run** `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,id=<own udid>' -skipPackagePluginValidation -derivedDataPath ../build/kit -only-testing:BoopCoreTests/FinderItemTests 2>&1 | tail -20` — expect FAIL (types missing).
- [ ] **Step 3: Implement** the types above; `group` via `SubMuscles.groups` part lookup, falling back to the coarse key.
- [ ] **Step 4: Run** the same command — expect PASS; also `-only-testing:BoopCoreTests/PlanClientTests` stays green.
- [ ] **Step 5: Commit** `feat(boop): finder items and history index (mezo-r36n9.372)`.

### Task 2: Filters, sections and selection (BoopCore)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Train/FinderSections.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/FinderSectionsTests.swift`

**Interfaces:**
- Consumes: Task 1 types.
- Produces:
  - `public struct FinderFilters: Equatable, Sendable { var query = ""; var groups: Set<String> = [];
    var parts: Set<String> = []; var gymOnly = true; var doneOnly = false; var isNarrowed: Bool }`
  - `public enum FinderMode: Sendable { case add, replacePlan, replaceNow }` (`isMulti` true only for `.add`)
  - `public struct FinderSuggestion: Sendable, Identifiable { id: UUID; reason: String; label: String? /* server
    NO_EQUIPMENT/HURT_BEFORE text already mapped */ ; hasPrescription: Bool }`
  - `public struct FinderSection: Identifiable { enum Kind { case suggested, recent, group(String) };
    kind: Kind; items: [FinderItem] }`
  - `public struct FinderResult { sections: [FinderSection]; shownCount: Int; hiddenByGym: Int }`
  - `public func finderSections(items: [FinderItem], history: FinderHistory, filters: FinderFilters,
    excludedIds: Set<UUID>, excludedNames: Set<String>, suggestions: [FinderSuggestion],
    lacks: (FinderItem) -> Bool) -> FinderResult`
  - `public struct FinderSelection: Equatable { private(set) var ids: [UUID]; mutating func toggle(_ id: UUID);
    func contains(_ id: UUID) -> Bool; var count: Int }` (pick order kept)

Rules (spec §2, §8.1, §8.4): exclusion by id or folded name; query matches `key`; `groups`/`parts` filter (parts win
inside their group); `doneOnly` = joined record with `sessionCount > 0`; `gymOnly` drops `lacks` items from recent and
group sections and counts them in `hiddenByGym`; suggestions are shown only when `query.isEmpty`, never gym-filtered,
order kept; recent = items with a joined record, by `recent.first?.date` desc then `sessionCount` desc then name, cap 8,
omitted when the query is non-empty; group sections in `SubMuscles.groups` order, alphabetical (`hu` compare) inside;
empty sections omitted.

- [ ] **Step 1: Write the failing tests** — `foldsAccentsAndCase` ("hatlab" finds "Hátláb", "FEKVE" finds
  "Fekvenyomás"), `excludesByIdAndByFoldedName`, `groupChipsAndPartsFilter`, `doneOnlyKeepsOnlyRecordedOnes`,
  `gymToggleCountsWhatItHides` (3 lacking of 10 → `shownCount` 7, `hiddenByGym` 3; off → 10/0),
  `suggestionsHiddenWhileTyping`, `recentOrderAndCap` (9 recorded → 8, newest date first, undated last),
  `groupsInBodyOrderAlphaInside`, `emptyResultHasNoSections`,
  `selectionIsOnePerExerciseAndPrefersTheSuggestionPrescription` (toggle same id twice → removed; toggle a, b → order
  [a, b]; the prescription rule is asserted in Task 6 where prescriptions exist — here assert one entry per id).
- [ ] **Step 2: Run** `-only-testing:BoopCoreTests/FinderSectionsTests` — expect FAIL.
- [ ] **Step 3: Implement** `finderSections` and the types.
- [ ] **Step 4: Run** — expect PASS.
- [ ] **Step 5: Commit** `feat(boop): finder filters, sections and selection (mezo-r36n9.372)`.

### Task 3: History for the planner (BoopCore)

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Train/PlanClient.swift` (+ `records()`), `PlanWire.swift` (+ `WireRecordSummary`)
- Modify: `ios/BoopKit/Sources/BoopCore/Train/BlockBuilderModel.swift:~118-140, ~259` (load history next to the
  catalogue, non-fatal)
- Test: `ios/BoopKit/Tests/BoopCoreTests/PlanClientTests.swift`, `BlockBuilderCustomTests.swift`

**Interfaces:**
- Produces: `PlanClient.records() async throws(PlanFetchError) -> [FinderRecord]` (GET `/api/train/exercise-records`,
  operationID `getExerciseRecords`, decoding `catalogId`, `name`, `sessionCount`, `recentTopSets`, `bestSet`);
  `BlockBuilderModel.finderItems: [FinderItem]` (from `catalogList`), `BlockBuilderModel.finderHistory: FinderHistory`
  (`.empty` until loaded or on failure).

- [ ] **Step 1: Failing tests** — `recordsDecodeTheSummary` (StubTransport JSON → `FinderRecord`),
  `aFailedRecordsFetchLeavesTheBuilderWorking` (records 500 → builder loads, `finderHistory` empty, no error state).
- [ ] **Step 2: Run** both test classes — expect FAIL.
- [ ] **Step 3: Implement**; the records fetch runs concurrently with the catalogue (`async let`) and never fails `load()`.
- [ ] **Step 4: Run** `PlanClientTests`, `BlockBuilderCustomTests`, `BlockBuilderEditorTests` — expect PASS.
- [ ] **Step 5: Commit** `feat(boop): exercise history for the planner finder (mezo-r36n9.372)`.

### Task 4: The finder view (Boop app)

**Files:**
- Create: `ios/Boop/Edzes/Kereso/ExerciseFinder.swift` (screen: hero, pinned search + muscle chips + summary,
  toggles, sections, hidden line, empty state, selection bar), `ios/Boop/Edzes/Kereso/FinderRow.swift`
  (row, suggestion card, check mark, thumb), `ios/Boop/Edzes/Kereso/FinderPreview.swift` (DEBUG fixtures + root)
- Modify: `ios/Boop/RootView.swift` (DEBUG flag `-previewKereso`; remove the spike's branch if merged)

**Interfaces:**
- Consumes: Tasks 1–2.
- Produces:
  ```swift
  struct FinderConfig {
      let mode: FinderMode
      let eyebrow: String; let title: String
      let outgoing: FinderItem?            // replace modes: pinned "Ezt cseréled" card
      let outgoingLine: String?            // "Ma terv: 3 × 8 · legutóbb 80 kg × 8"
      let underBandGroups: Set<String>     // "kevés" badge on chips (mezociklus add)
      let suggestedHeader: String          // "Ajánlom" / "Ajánlom · a hét kevés izmaira"
  }
  struct ExerciseFinder<Top: View>: View {
      init(config: FinderConfig, items: [FinderItem], history: FinderHistory,
           suggestions: [FinderSuggestion], suggestionsFailed: Bool,
           excludedIds: Set<UUID>, excludedNames: Set<String>, lacks: @escaping (FinderItem) -> Bool,
           filters: Binding<FinderFilters>, busy: Bool,
           onPick: @escaping ([UUID]) -> Void,          // single modes: one id; add: the selection in order
           @ViewBuilder top: () -> Top)                 // replace-now: reason chips + note/undo under the outgoing card
  }
  ```
  Behaviour: single modes — tap a suggestion card or the row's "Ezt" → `onPick([id])`; row body → detail. Add mode —
  check circle / card tap toggles selection; row body → detail; selection bar "{n} hozzáadása" → `onPick(ids)`,
  "Törlés" clears. Second tap on an active group chip reveals that group's part pills (`SubMuscles` parts) under the
  chip row. Detail is pushed in a `NavigationStack` inside the sheet; back keeps filters and scroll.
  Preview states: `-previewKereso hozzaad|kijelolve|nap|csere|ures|rejtett|nagybetu|hibas` (hibas = suggestions failed).

- [ ] **Step 1:** Build the screen from the spike's layout with the real types; `FinderPreview` fixtures use invented
  names (no owner data).
- [ ] **Step 2: Build** `cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,id=<own udid>' -skipPackagePluginValidation -derivedDataPath build/app 2>&1 | grep -E "error:|BUILD" ` — expect `BUILD SUCCEEDED`.
- [ ] **Step 3: Look** at every preview state via `xcrun simctl launch <udid> <bundle> -previewKereso <state>` +
  `xcrun simctl io <udid> screenshot`; compare with the spike screenshots by eye; `nagybetu` must not clip.
- [ ] **Step 4: Commit** `feat(boop): shared exercise finder view (mezo-r36n9.372)`.

### Task 5: Exercise detail (Boop app)

**Files:**
- Create: `ios/Boop/Edzes/Kereso/FinderDetail.swift`

**Interfaces:**
- Consumes: `FinderItem`, `FinderRecord?`, `FinderMode`, selected state, `onPrimary: () -> Void`.
- Produces: `struct FinderDetail: View { init(item:record:mode:selected:onPrimary:) }`.
  Content order (spike): head (role line, name) · video (parse `item.video` with `TechniqueVideoLink.parse`, play
  through `@Environment(\.techniquePlayer)` inline, muted start as in `TechniqueSheet`; no valid link → start/end
  images via `BoopConfig.mediaURL`, else body map, caption "Nincs videó") · "A te történeted" (last set big, best set,
  a sparkline of `recent` weights oldest→newest when ≥ 2 weighted sets, up to 4 earlier rows with dates,
  "{n} edzésen csináltad"; none → "Még nem csináltad" + one line) · muscles (`VKMuscleMark` main + secondary, dot list)
  · facts (eszköz from `gear` words, típus, fárasztó from `fatigue` thresholds 0.4 / 0.7) · bottom primary button
  ("Ezt választom" / "Kijelölöm" / "Kijelölés törlése").

- [ ] **Step 1:** Implement; add preview state `-previewKereso adatlap` and `adatlap-uj` (no history, no video).
- [ ] **Step 2: Build + look** as in Task 4 (both detail states, largest type).
- [ ] **Step 3: Commit** `feat(boop): exercise detail with video and history (mezo-r36n9.372)`.

### Task 6: Planner wiring — mezociklus day and Egyedi edzés

**Files:**
- Modify: `ios/Boop/EdzesTerv/DayEditSheets.swift` — `DayEditAddSheet` (~354) and `DayEditSwapSheet` (~656) bodies
  become `ExerciseFinder`; delete `DayEditFullList` (~289), `DayEditMusclePanel` (~547) and the now-unused helpers
  (`dayEditPool` stays if still used for exclusion; otherwise exclusion moves to `excludedIds/Names`)
- Modify: `ios/Boop/EdzesTerv/BlockBuilderPage.swift:160-170` — add callback takes the list
- Modify: `ios/BoopKit/Sources/BoopCore/Train/BlockBuilderModel.swift:~304` — suggest for `muscles` with stale-answer
  guard
- Test: `ios/BoopKit/Tests/BoopCoreTests/BlockBuilderEditorTests.swift` (or the suggest tests' current home)

**Interfaces:**
- Consumes: Tasks 3–5; `BlockBuilderModel.suggest(mode:muscles:)`, `draft.add(day:catalog:prescription:)`,
  `draft.replace(day:at:with:prescription:)`.
- Produces: `DayEditAddSheet(model:day:muscles:open:onAdd: ([(WireCatalogItem, Prescription?)]) -> Void)`;
  `DayEditSwapSheet` keeps `onPick: (WireCatalogItem, Prescription?) -> Void`.
  Add mode: chips/parts → `filters.groups/parts` → re-suggest after 250 ms settle with the picked parts (or `[]` =
  week's under-band, header "Ajánlom · a hét kevés izmaira"); Egyedi edzés (no `suggestBlockId`) skips the call and
  shows no Ajánlom. Confirm maps ids → `WireCatalogItem` + the loaded suggestion's prescription for that id (else nil),
  in pick order; `BlockBuilderPage` adds them one by one inside one animation and one `structuralEdit`.
  Replace-plan: pinned outgoing, groups pre-set to the outgoing group, suggestions `mode: "replace"` fetched once.

- [ ] **Step 1: Failing tests** — `aStaleSuggestAnswerIsIgnored` (two overlapping suggest calls, the first answers
  last → the second's list stays), `addingSeveralKeepsPickOrderAndSuggestionPrescriptions`.
- [ ] **Step 2: Run** — expect FAIL. **Step 3: Implement.** **Step 4: Run** BoopKit tests — PASS.
- [ ] **Step 5: Build + look** at `-previewBlokk` add/swap states and `-previewEgyedi YES|uj`; multi-add 3 exercises
  in Egyedi edzés appears in order on the day.
- [ ] **Step 6: Commit** `feat(boop): planner uses the shared finder, multi-add (mezo-r36n9.372)`.

### Task 7: Player wiring — swap during a workout

**Files:**
- Modify: `ios/Boop/Edzes/SwapSheet.swift` — body becomes `ExerciseFinder` (mode `.replaceNow`); keep `SwapActions`,
  `apply`/`toggleDiscomfort`/`askPick`/`noteLine`/undo logic and pass them in `top:`; keep "Mi van a termemben ›";
  delete the old "Minden gyakorlat" block and `ExercisePickRow` if unused; keep `ExercisePickCard` only if another
  screen uses it (grep)
- Modify: `ios/Boop/Edzes/WorkoutPlayer.swift:~1194` — pass `records` and last-set line
- Modify: `ios/BoopKit/Sources/BoopCore/Train/SwapList.swift` — remove `swapList` if no caller remains (keep
  `GymProfile.lacks` helpers); move/adjust `SwapListTests` accordingly

**Interfaces:**
- Consumes: Tasks 1–2, 4–5; `EdzesStore.loadRecords()` / `recordsLoad`, `EdzesStore.catalog`, `actions.gym().lacks`.
- Produces: `SwapActions.records: @MainActor () async -> [ExerciseRecord]? = { nil }` wired in the room from
  `EdzesStore` (calls `loadRecords()`, returns the loaded list or nil). Exclusion stays by name (`today`).
  Suggestion labels: server `NO_EQUIPMENT` → "nincs hozzá eszközöd", `HURT_BEFORE` → "legutóbb fájt".

- [ ] **Step 1:** Implement; `-previewEdzesSwap YES`, `-previewEdzesSwapAt N`, `-previewEdzesSwapFail YES` still
  work and show the new finder.
- [ ] **Step 2: Run** `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop ...` and the BoopKit suite —
  PASS.
- [ ] **Step 3: Look** at the three swap preview states + largest type; one tap on a suggestion still swaps.
- [ ] **Step 4: Commit** `feat(boop): workout swap uses the shared finder (mezo-r36n9.372)`.

### Task 8: Cleanup, docs, gates

**Files:**
- Modify: `ios/Boop/Edzes/EdzesRoom.swift:1273` — grep whether `EdzesRoom` is reachable (`NapView.swift:69` and its
  presenters); reachable → open the live Egyedi edzés flow, unreachable → delete the item
- Delete: the spike folder `ios/Boop/GyakorlatKeresoDemo/` is NOT on this branch (spike branch only) — verify
- Modify: `docs/features/boop-ios.md` (finder section, preview flags, remove stale "hamarosan" lines),
  `docs/features/` index row, dated milestone entry
- Create: `docs/boop-handbook/07-edzes/23-gyakorlatkereso.md` (format of `17-mi-van-a-termemben.md`, parent
  `21-edzes-ful`); update `03-edzeslejatszo.md`, `16-blokk-epito.md`, `06-gyakorlatok-elozmenyek.md` cross-links
- Modify: `docs/boop-handbook/_kiadasok.json` (after merge, key = merge sha), `_jegyek.json` state labels

- [ ] **Step 1:** Cleanup edit + docs.
- [ ] **Step 2: Gates** — BoopKit + Boop `xcodebuild test` full (tail the summary), `node scripts/gen-codemap.mjs`
  then `--check`, `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] **Step 3:** Final fresh-context review on the most capable model over `git diff origin/main...HEAD`; fix
  findings; re-run only the touched tests.
- [ ] **Step 4: Commit** `docs(boop): shared exercise finder docs and handbook (mezo-r36n9.372)`.

### Task 9: Ship

- [ ] **Step 1:** `git fetch && git rebase origin/main`; re-run touched tests; `git checkout --detach origin/main &&
  git merge --no-ff feat/boop-gyakorlatkereso && node scripts/gen-codemap.mjs` (commit if changed) `&& git push origin HEAD:main`; fast-forward the primary checkout's main (boop skill §3).
- [ ] **Step 2:** `_kiadasok.json` row with the merge sha; push.
- [ ] **Step 3:** Install on the phone: `ios/scripts/install-on-phone.sh` (locked phone → name it in the report).
- [ ] **Step 4:** Walk through on the phone: Egyedi edzés multi-add, mezociklus day add + swap, swap during a workout,
  detail video + history, accent-free search.
- [ ] **Step 5:** Close mezo-r36n9.372; Notion sync once through the `boop-notion-sync` agent → commit
  `_notion-state.json` → push → unlock; `node scripts/check-beads-backup.mjs --fix` → commit; `git pull --rebase &&
  bd dolt push && git push`; delete the own simulator; Hungarian report + `PushNotification`.

## Kész, ha…

- [ ] The same finder opens in all three places in its mode and matches the approved spike by eye.
- [ ] "hatlab" finds "hátláb" in all three; chips, parts and both toggles filter; active filters visible and clearable;
  the no-result state names the filter; hidden-by-gym line works and never writes the gym profile.
- [ ] Every row with history shows the last top set; the detail plays the video (or images / "Nincs videó") and shows
  history.
- [ ] Add mode: several ticked → "{n} hozzáadása" adds them in order in Egyedi edzés and the mezociklus day, each with
  the suggestion's prescription when it had one; saved as today.
- [ ] Replace modes: one tap on a suggestion still swaps; reason chips + undo work in the player.
- [ ] States: loading (cached first), suggestions failed, offline, empty, no history; largest Dynamic Type without
  clipping; VoiceOver labels; reduced motion; smallest width; smooth scroll on the full list.
- [ ] Gates: BoopKit + Boop `xcodebuild test` green (new Finder tests included), `gen-codemap --check`, `lint-docs`
  0/0.
- [ ] Docs: `boop-ios.md`, feature index row, milestone, handbook page, `_jegyek.json`, `_kiadasok.json`; Notion
  `check` exits 0.
- [ ] Shipped: merged to main, pushed, installed on the phone and walked through.

## Amire most adsz engedélyt

- **Merge to main and push** at the end (local `--no-ff`, no PR — house rule).
- **Phone install** of the new app version (`install-on-phone.sh`); if the phone is locked, everything else is done and
  the install is the one remaining item.
- **Removing old code** that the finder replaces: the two old list blocks, the planner's muscle dropdown panel, the old
  swap list function — all mine to replace, no other open issue owns them (checked: .112, .113, .114, .255, .240.5 do
  not hold these files' finder parts; if a parallel session holds a file at merge time, I agree with it directly).
- **The legacy "Egyedi edzés — hamarosan" menu item**: wire it to the live flow or delete it.
- **Notion sync** once at the end.
- No production data change, no backend deploy, no spending.
