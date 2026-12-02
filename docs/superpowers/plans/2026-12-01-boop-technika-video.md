# Technique video during a workout — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, **inline in this one session**
> (`munkamenet`, mezo-r36n9.254). Steps are commits, not sessions. Tick a box only with evidence.

**bd:** `mezo-r36n9.234` · **Status:** approved by the owner 2026-12-02 (#185, „Igen, jóváhagyom”) · **Build starts only after `mezo-r36n9.235` merges.**

**Goal:** add, watch, replace and remove a YouTube/Instagram technique video on the Technika sheet, from the player and
from the block's exercise settings, without touching the running workout.

**Architecture:** pure logic (links, what video to show, playback states, rest line) and one `@Observable`
`TechniqueVideoModel` live in `BoopCore`. The model becomes the only owner of the exercise catalog that `EdzesStore`
exposes today. One SwiftUI sheet is used in both places; the web player sits behind an environment value, so no test
touches YouTube or Instagram. No contract, generator or backend code changes: `catalogId` comes with `.235`, and the
save goes through `RawJSONClient`.

**Tech stack:** Swift 6, SwiftUI, WebKit, iOS 26.0, XCTest / Swift Testing (follow each target's existing style).

**Spec:** `docs/superpowers/specs/2026-11-30-boop-technika-video-design.md` (approved; §7.1 = look + phone results,
pictures in `specs/assets/technika-video/`). Decisions #148–#152, #179, #181. Reference code, **never merged**:
`spike/boop-technika-video` (`dbfcfafd9`), `ios/Boop/Edzes/TechnikaVideoSpike.swift`.

## Global constraints

- Copy texts verbatim from spec §5.1–§5.7. Visible text: no emoji, never "Mezo". Napkelte kit only; SF Symbols only for
  chevrons and arrows (the system paste button draws its own icon).
- Match a video by catalog id only, never by name. Stills may still use the name when there is no id.
- Nothing from YouTube/Instagram loads before a tap. At most one web view. YouTube: at least 200×200, nothing over it,
  starts muted. No login in the embedded view. No own `AVAudioSession`.
- A video never changes a session's step, sets, values, rest end, notification, alarm or Live Activity.
- Saving is online only: no outbox kind, no queue. Remove sends an explicit `{"videoUrl": null}`.
- New `SessionExercise` fields are optional, so an old `workout.json` restores.
- Production: no write in this work. Tests never save to production. Never commit the Apple team id.
- **Every simulator/device command names one exact id** (§Devices). Never pick "the first" or "a connected" device.

## Preconditions — all must hold before Task 1

- [ ] The owner approved this plan, including „Amire most adsz engedélyt".
- [ ] `.235` **and `.240.9`** are on `main` (messages: local_087d8b21, local_02ac8ee0); main CI is green; new branch `feat/technika-video`
      from fresh `origin/main`. Re-read every line number below and compare names with the merged code:
      `TodayExercise.catalogId`, `PlannedExercise.catalogId`, `SessionExercise.catalogId`. **Never add them again.**
- [ ] Tell local_02ac8ee0 when the build starts and before the merge. Send it the exact `EdzesStore.init` lines
      **before** editing them (`.240.4` may change `init` too; whoever edits it second rebases). Don't wait for
      `.240.4`, and never read its closing file: check `closingSince` only.
- [ ] Owns check (table below) clear, or agreed in writing with the owning session. Write the Owns list into the issue.
- [ ] The contract slot is **not needed** (no `api/**` or `BoopAPI/**` change). If that turns out wrong, get the slot
      first. If `.227` needs a shared file too, it goes first.

### Files and claims (as of 2026-12-01; check again at the start)

| File | What changes | Who to clear it with |
|---|---|---|
| new `BoopCore/Train/{TechniqueVideoLink,TechniqueVideoClient,TechniqueVideoModel,TechniquePlayback}.swift` + tests | new | none found |
| new `ios/Boop/Edzes/TechniqueVideo/{TechniqueSheet,TechniqueVideoCard,TechniqueRestLine,TechniqueWebPlayer,TechniqueWebPolicy}.swift` + tests | new | none found |
| `BoopCore/Train/PlanTransport.swift` | a status-returning call; behaviour of `sendRaw` unchanged | check `.248` |
| `BoopCore/Train/WorkoutSession.swift` | `SessionExercise.videoURL`, init, both swaps, `apply(plan:)`, `setVideo`, `currentRestEndsAt` | `.235` merged; `.232` (set order, untouched); `.240` |
| `Boop/Edzes/EdzesStore.swift` | catalog load through the model, `applyVideo` | `.235` merged; `.240` (`closingSince`, `.240.4`); `.15` |
| `Boop/Edzes/EdzesRoom.swift` | player arguments, one `.environment(...)` after the covers | `.240.9`; `.235`; **`.113`** |
| `Boop/Edzes/WorkoutPlayer.swift` | `exerciseHead`'s photo, `techniqueSheet`, sheet case/detents, two inputs, DEBUG hook | `.235` merged; `.232`; `.230` (head **buttons** not touched); `.15` |
| `Boop/EdzesTerv/DayEditSheets.swift` | `DayEditSettingsSheet` only | no explicit claim found; block editor area, **`.113`** |
| `Boop/Connect/PreviewTransport.swift` | `setExerciseVideo` + review states | `.227`, `.235` (other cases) |
| `backend/src/test/**/CatalogWriteContractIT.java`, `ExerciseCatalogPermissionIT.java` | **tests only**, Task 8 | `.248`/`.216` (check) |
| docs, handbook, `_jegyek`/`_kiadasok`, milestone, code map | Task 8 | whoever is editing them then |

`BlockBuilderPage.swift` (`.113`) is **not touched**: the Technika view switches inside `DayEditSettingsSheet`, and a
day locked by a running workout already opens its settings. Decisions #163 and #168 cover only `.235` and `.240`.

### Devices

Create two simulators at the start, save the printed ids in the bd ÁLLAPOT, and use only those:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
RT=com.apple.CoreSimulator.SimRuntime.iOS-27-2; DT=com.apple.CoreSimulator.SimDeviceType
xcrun simctl create "Boop · mezo-r36n9.234 b" $DT.iPhone-17-Pro-Max $RT    # → SIM_BIG=<id>
xcrun simctl create "Boop · mezo-r36n9.234 b SE" $DT.iPhone-SE-3rd-generation $RT  # → SIM_SE=<id>
```

KIT: `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination "id=$SIM_BIG" -skipPackagePluginValidation -derivedDataPath ../build/kit`
APP: `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination "id=$SIM_BIG" -skipPackagePluginValidation -derivedDataPath build/app`
(use `-only-testing:` while working; pipe to a log and read the summary and exit code). Every `simctl` command takes
`$SIM_BIG` or `$SIM_SE`, never `booted`. Phone commands take the owner's phone udid, and only after checking in
`devicectl`'s JSON that this device has `reality == physical` and `platform == iOS`. The install script's own device
search is not used until that check is in it. Delete both simulators at the end, by id.

## Review focus

1. **A save that times out after the server stored it:** reload the catalog first; if it already has the new link, show
   success, not an error. → Task 2 `timeoutThatArrivedIsSuccess`
2. **A late save while a workout is closing** (`closingSince` set): the frozen session and its file stay unchanged; only
   the catalog row updates. → Task 3 `lateSaveDoesNotTouchAClosingWorkout`
3. **Share link that the server pattern accepts** (`/share/reel/<id>`): refused with the share sentence. → Task 1
4. **The catalog loaded but has no row for this id:** the saved copy still plays, editing is off, and it never says
   „nincs videó" from the missing row. → Task 2 `missingCatalogRowKeepsTheCopy`
5. **Rest skipped or extended on the Lock Screen while the sheet is open:** the line follows the new end time;
   a skipped rest disappears and never shows „Lejárt a pihenő". → Task 4 `skippedRestIsNotOver`

---

### Task 1: Links

**Files:** create `ios/BoopKit/Sources/BoopCore/Train/TechniqueVideoLink.swift`, test
`Tests/BoopCoreTests/TechniqueVideoLinkTests.swift`.

**Produces:**
```swift
public struct TechniqueVideoLink: Equatable, Sendable {
    public enum Provider: Sendable { case youtube, instagram }      // displayName: „YouTube" / „Instagram"
    public enum Kind: String, Sendable { case watch, shorts, reel, p, tv }
    public let provider: Provider, kind: Kind, id: String, start: Int?
    public var url: URL { get }                                       // the saved https form
    public enum Parsed: Equatable, Sendable { case link(TechniqueVideoLink), share, unsupported }
    public static func parse(_ raw: String) -> Parsed
}
```

- [ ] Failing table tests, input → saved form:
  - `youtube.com/watch?v=ID`, `m.`, `www.`, `?si=x&v=ID`, `youtu.be/ID?si=x`, `/embed/ID`, `/live/ID`,
    `youtube-nocookie.com/embed/ID` → `https://www.youtube.com/watch?v=ID`
  - `t=90`, `t=90s`, `t=1m30s`, `start=90` → `…&t=90`; Shorts `?t=5` → `/shorts/ID?t=5`; `t=abc`, `t=0` → no time
  - `/reel/`, `/reels/` → `/reel/ID/`; `/p/`, `/tv/` keep their kind; `someone/reel/ID`, `?igsh=…` → username and
    tracking dropped; surrounding spaces ignored; `http` → `https`
  - `.share`: `instagram.com/share/reel/ID`, `/share/p/ID`, `/share/ID`
  - `.unsupported`: blank, plain words, TikTok, `youtube.com.example.com`, `ftp:`, a 10-character YouTube id, a
    4-character Instagram id, `youtube.com/@channel`
  - `everyAcceptedResultMatchesTheServerPattern`: the `videoUrl` pattern copied from `train.yml` into the test. Every
    `.link(x)` url matches it; say in a comment which schema it is copied from.
- [ ] KIT `-only-testing:BoopCoreTests/TechniqueVideoLinkTests` fails → implement on `URLComponents` → passes.
- [ ] Commit `feat(boop): technique video links (mezo-r36n9.234)`.

### Task 2: Saving, and the one video model

**Files:** create `BoopCore/Train/TechniqueVideoClient.swift`, `TechniqueVideoModel.swift`; modify `PlanTransport.swift`;
tests `TechniqueVideoClientTests.swift`, `TechniqueVideoModelTests.swift` (with the existing `StubTransport`).

**Produces:**
```swift
extension RawJSONClient { func sendStatus(_ m: HTTPRequest.Method, _ path: String, operationID: String,
                                          body: Data?) async throws(PlanFetchError) -> (status: Int, body: Data) }
public enum TechniqueVideoError: Error, Equatable, Sendable { case offline, badLink, forbidden, notFound, unauthorized, server }
public struct TechniqueVideoItem: Equatable, Sendable { public let id: UUID, videoURL: String?, mediaEditable: Bool }
public struct TechniqueVideoClient: Sendable { public init(raw: RawJSONClient)
    public func setVideo(catalogId: UUID, url: String?) async throws(TechniqueVideoError) -> TechniqueVideoItem }

@MainActor @Observable public final class TechniqueVideoModel {
    public enum CatalogPhase: Equatable { case idle, loading, loaded, failed }
    public enum Shown: Equatable { case unlinked, loading, failed, none, link(String) }
    public enum Outcome: Equatable { case saved, failed(String) }   // the sentence from §5.7
    public typealias Save = @Sendable (UUID, String?) async throws(TechniqueVideoError) -> TechniqueVideoItem
    public init(save: Save?, loadCatalog: (@Sendable () async throws -> [CatalogExercise])?)
    public private(set) var catalog: [CatalogExercise]
    public private(set) var phase: CatalogPhase
    public private(set) var saving: Set<UUID>
    public var onSaved: ((UUID, String?) -> Void)?
    public func loadCatalog(force: Bool = false) async
    public func shown(catalogId: UUID?, copy: String?) -> Shown
    public func canEdit(_ catalogId: UUID?) -> Bool
    public func set(_ link: String?, for catalogId: UUID) async -> Outcome
}
```
`sendRaw` is rewritten on top of `sendStatus`, with the same results (existing tests stay green). No new
`PlanFetchError` case: other areas switch over it exhaustively. Status mapping: 400 `.badLink`, 401 `.unauthorized`,
403 `.forbidden`, 404 `.notFound`, any other failure `.server`.

- [ ] Client tests: the path is `/api/train/exercises/<lowercased catalog id>/video`, method PUT, operation
      `setExerciseVideo`; a link body; `removalSendsExplicitNull` (the body **string** is `{"videoUrl":null}`, not
      `{}`); every status above; a network failure is `.offline`.
- [ ] `shown` tests: last save (incl. null) > loaded catalog row (incl. null) > copy. No id → `.unlinked`. Copy
      `nil` while loading → `.loading`, after a failure → `.failed`, when loaded → `.none`. A known copy plays in every
      phase. `missingCatalogRowKeepsTheCopy`: loaded, no row for this id → `.link(copy)` and `canEdit == false`.
      With no row and no copy → `.failed`, not `.none`.
- [ ] `canEdit`: only from a catalog row or save response with `mediaEditable`; false while unknown.
- [ ] Load tests: `failedLoadCanBeRetried` (today's bug), `twoLoadsSendOneRequest`, and an older load that returns after
      a save does not overwrite the saved value.
- [ ] Save tests: success replaces the row and calls `onSaved`; `secondTapWhileSavingSendsNothing`; two different
      exercises can save at once; a failure keeps the old link; each status gives its §5.7 sentence;
      `.offline`/`.server` reload the catalog first: `timeoutThatArrivedIsSuccess`, `timeoutThatDidNotArriveFails`,
      and if the reload fails too, „A mentéshez internet kell." for offline, otherwise „Nem tudtam elmenteni. Próbáld
      újra.". `.unauthorized` uses the app's existing sign-in handling and shows the general sentence.
- [ ] `saveOutlivesItsCaller`: the work runs in the model's own task, so closing the sheet doesn't cancel it.
- [ ] KIT focused red → implement → green. Commit `feat(boop): save a technique video by catalog id (mezo-r36n9.234)`.

### Task 3: The session and the store know the video

**Files:** modify `BoopCore/Train/WorkoutSession.swift`, `Boop/Edzes/EdzesStore.swift`; tests
`WorkoutSessionTests.swift`, `ios/BoopTests/EdzesStoreTests.swift`.

**Produces:** `SessionExercise.videoURL: String?` (from `PlannedExercise.videoURL`, already mapped);
`WorkoutSession.setVideo(_ url: String?, catalogId: UUID)` (every matching row);
`WorkoutSession.currentRestEndsAt: Date?` (the technique run's end, otherwise the normal rest);
`EdzesStore.videos: TechniqueVideoModel`; `EdzesStore.init(… , saveVideo: TechniqueVideoModel.Save? = nil, …)`;
`EdzesStore.catalog` is now `videos.catalog` and `loadCatalog()` calls the model. Callers don't change.

- [ ] Session tests: built from a plan with a video; **old `workout.json` without the key decodes**; `apply(plan:)`
      updates it by row id when the plan has a catalog id (a null clears it), and keeps the old value when an older
      server sends no catalog id; both `swap` functions drop the old exercise's video, and the `PlannedExercise` one
      takes the new one; two exercises with the same name keep separate videos; `setVideo` changes only `videoURL`
      (compare step, logged sets, values, order, adjustments and both rest ends before and after).
- [ ] `apply(plan:)` gains only the `videoURL` lines. `EdzesStore.load()` still never calls it while closing, or on a
      workout the server says is finished.
- [ ] `currentRestEndsAt`: normal rest, technique rest, none.
- [ ] Store tests: `savedVideoIsInTheSavedWorkout` (restored in a new store); `saveUpdatesTodaysPlanCopy`;
      `lateSaveDoesNotTouchAClosingWorkout` (`closingSince` is checked **when the result is written**, so also test a
      save that starts before `beginClosing()` and returns after it: the session **and** the `workout.json` bytes are
      unchanged, `videos.catalog` is updated); `saveStartedInAnotherWorkoutDoesNotTouchThisOne`;
      `oldFinishedWorkoutStillLoads` (`workout-finished.json` without `videoURL`); saving a video triggers no rest-end signal and no Live Activity update;
      `catalogLoadsAfterAFirstFailure`.
      `applyVideo` must **not** go through `update(_:)`: that also calls `signalRestEnd()`. It sets the session and
      writes the file only.
- [ ] Red → implement → KIT and APP focused green. Commit `feat(boop): the running workout remembers its videos`
      (with the bd id, as every commit).

### Task 4: Playback, rest line and web rules as pure logic

**Files:** create `BoopCore/Train/TechniquePlayback.swift`, `ios/Boop/Edzes/TechniqueVideo/TechniqueWebPolicy.swift`;
tests `TechniquePlaybackTests.swift`, `ios/BoopTests/TechniqueWebPolicyTests.swift`.

**Produces:**
```swift
public enum TechniquePlayerEvent: Equatable, Sendable { case ready, youTubeError(Int), height(Double), offline, loginBlocked, outside(URL), failed }
public struct TechniquePlayback: Equatable, Sendable {
    public enum Problem: Equatable, Sendable { case offline, removed, onlyOnYouTube, cannotPlay, login }
    public enum State: Equatable, Sendable { case poster, loading(slow: Bool), playing, problem(Problem) }
    public private(set) var state: State
    public private(set) var attempt: Int          // a new value = a new web view
    public mutating func play(online: Bool); public mutating func stop()
    public mutating func slowTimer(attempt: Int)   // after 10 s; loading continues
    public mutating func handle(_ event: TechniquePlayerEvent, attempt: Int) }
public struct TechniqueRestLine: Equatable, Sendable {
    public enum Display: Equatable, Sendable { case hidden, running(Int), over }
    public mutating func observe(ends: Date?, now: Date); public func display(now: Date) -> Display }
enum TechniqueWebPolicy { enum Decision: Equatable { case allow, cancel, login, outside(URL) }
    static func decide(url: URL, mainFrame: Bool, newWindow: Bool, firstLoad: Bool, tapped: Bool) -> Decision }
```

- [ ] Playback tests: nothing is mounted in `.poster`; 100 → `.removed`; 101/150 → `.onlyOnYouTube`; 2, 5, 153 and
      others → `.cannotPlay`; offline; login; slow → ready; a retry increases `attempt`; **late events and the timer
      from an old attempt are ignored**; `stop()` always goes back to `.poster`. A problem never touches a link.
- [ ] Rest tests (fixed dates): 84 s → `running(84)`; 0 → `over`, and it stays `over`; nil before the end
      (`skippedRestIsNotOver`) → `hidden`; +15 s moves the end; a new rest replaces `over`; no rest → `hidden`.
- [ ] Policy tests: first load allowed; sub-frames of the providers allowed; `accounts.google.com` and
      instagram/facebook `/accounts/…`, `/login…`, `/challenge…` → `.login` in **any** frame and in a new window;
      `notinstagram.com/login` is not a login page; a tapped https link leaving the player → `.outside`; an untapped
      one, or a non-https one → `.cancel`.
- [ ] Red → implement → green. Commit `feat(boop): technique playback and rest line rules`.

### Task 5: The shared sheet

**Files:** create the four view files in `ios/Boop/Edzes/TechniqueVideo/`; modify `PreviewTransport.swift`; test
`ios/BoopTests/TechniqueSheetTests.swift`.

**Produces:**
```swift
struct TechniqueTarget: Equatable { let name: String; let catalogId: UUID?; let note: String?; let videoCopy: String?
                                    let stillStart: String?; let stillEnd: String? }   // captured when the sheet opens
struct TechniqueSheet: View { init(target: TechniqueTarget, videos: TechniqueVideoModel, hue: Hue,
                                   restEnds: (@MainActor () -> Date?)?, onBack: (() -> Void)?) }
extension EnvironmentValues { @Entry var techniquePlayer: TechniquePlayerFactory }     // real or stub
```
`TechniquePlayerFactory` is a struct with
`make: @MainActor (TechniqueVideoLink, @escaping (TechniquePlayerEvent) -> Void) -> AnyView`.
Layout, sizes and states follow spec §7.1 and the pictures; copy the view parts from the spike, not its demo data.
- **Web view:** per player, a fresh non-persistent store; https base URL from the bundle id + `origin`; inline;
  YouTube muted through the IFrame API; Instagram `/embed/` in an iframe with its own height (300–1100). Only messages
  from our main frame count. `dismantleUIView` stops loading, removes the handler and clears the page. Only
  `TechniqueWebPolicy` decides on navigation. No provider script or image is named outside this file.
- **Saved link that can't be parsed:** no player; outside (only if it's http/https), replace and remove stay.
- **Editor:** the paste button only fills the field; saving needs „Mentés"; „Mégse" keeps the old video. After a
  remove, „Visszavonom" (saves the old link) stays until the sheet closes, also when the undo fails, with its error.
- **Stills:** by catalog id, otherwise the caller's name lookup. The „a weben" sentence is gone.

- [ ] Tests with a stub player and a controlled model, on the view's testable state: the factory is called 0 times
      before a tap, once after, and never for two players at once; closing, replace and remove release it; every row
      of §5.7; paste alone doesn't save; a save that ends after the sheet closes shows nothing on another target;
      undo success and failure; no id and read-only; no note part in the block; and the login card has no retry.
- [ ] `PreviewTransport` answers `setExerciseVideo` (stateful, invented data), and DEBUG `-previewTechnique
      none|youtube|instagram|edit|badlink|share|removed|rest|over|loading|catalogfail|offline|slow|gone|embedoff|error|savefail|forbidden|notfound|readonly|unlinked`
      uses the **stub** player (add `-previewTechniqueLive YES` for a manual playback check). Document both in
      `ios/README.md`. Nothing of this in Release.
- [ ] Red → implement → APP focused green; `node scripts/check-ios-contract.mjs` passes (the raw call is in the
      contract). Commit `feat(boop): the Technika sheet plays and edits videos`.

### Task 6: In the player

**Files:** modify `WorkoutPlayer.swift`, `EdzesRoom.swift`; tests in `TechniqueSheetTests.swift`.

- [ ] Test `TechniqueTarget.from(exercise:catalog:photos:)`: id match over name; with the same name twice it picks the
      right row; no id → stills by name and **no** video; `showsVideoButton` is true only for `.link`.
- [ ] `WorkoutPlayer` takes `videos: TechniqueVideoModel`; its `catalog` input stays (the swap sheet uses it). Card B:
      when `showsVideoButton`, the 58 pt photo is a button with the 24 pt badge (VoiceOver „Technikavideó megnyitása",
      keep the `player.head` probe); otherwise today's plain photo. It opens `.technique(id)` and plays nothing.
- [ ] `techniqueSheet` becomes `TechniqueSheet` at `.large`. `restEnds` reads `session.currentRestEndsAt` live; the
      target is captured when the sheet opens, so it stays on its exercise if the workout moves on or the row is
      swapped away.
- [ ] `EdzesRoom` builds the store with `TechniqueVideoClient(raw: session.raw).setVideo` and adds
      `.environment(store?.videos)` outside its covers, so the block pages see the same model.
- [ ] In `EdzesRoom`, don't change `resumeAsked()`, `takeWorkout()`, `openCeremony()`, `closed(_:)`,
      `finishWorkout()`, `noteOpen`, `covered` and its `.onChange`, the `.ceremony`/`.result` covers or the DEBUG
      ceremony hook. Rerun `EdzesStoreTests`, `WorkoutClosingTests` and both `WorkoutCeremony` test files.
- [ ] Frame dumps (`-previewFrameDump`) on `$SIM_SE` with a long name, before and after: no existing control moved.
- [ ] APP focused green. Commit `feat(boop): the exercise photo opens its technique video`.

### Task 7: In the block

**Files:** modify `DayEditSheets.swift` (`DayEditSettingsSheet` only) and, for DEBUG injection only,
`EdzesTerv/PlanPreview.swift` (`.113`); tests in `TechniqueSheetTests.swift`.

- [ ] `DayEditSettingsSheet` reads `@Environment(TechniqueVideoModel.self)` as an optional. Above the „A változás a
      következő edzéstől él…" line, a „Technika" `NKSectionCard`: „Videó és képek" + the provider's name, „Még nincs
      videó", or nothing when unknown; under it „A videó rögtön mentődik, a terv mentésétől függetlenül.". Tapping it
      switches **inside the same sheet** to `TechniqueSheet` with „Beállítások" back; `catalogId` is
      `UUID(uuidString: row.catalogId)`, no rest line and no note. It loads the catalog if needed. The row is hidden
      only when no model is in the environment.
- [ ] Find every place that shows `BlockBuilderPage` (today: `EdzesRoom`, `Mezociklus/MezoDetailPage`,
      `EdzesTerv/PlanPreview`) and prove that each gets the model. `MezoDetailPage` must get it through
      `EdzesRoom`'s environment, with no edit; if it doesn't, stop and clear the file first.
- [ ] Tests: opening the video view and saving a video leave `BlockDraft` equal and not dirty; an unsaved 8→9 survives
      open → back; discarding the draft doesn't undo a video; it works with `lockedDay` set; an invalid or missing id →
      `.unlinked`.
- [ ] APP focused green. Commit `feat(boop): technique video from the block's exercise settings`.

### Task 8: Verify, review, ship

- [ ] **Backend, tests only** (read the testing references first). Keep the existing video tests and add what isn't
      covered: `testSetVideo_shouldClearVideo_whenNull` (PUT with an explicit null) and
      `testSetVideo_shouldReject_whenNotAuthorOfUserRow` (today's actual status; don't change the server). The four
      `catalogId` cases are in `.235`'s `WorkoutTodayBaselineIT`. Run the touched ITs, `WorkoutTodayBaselineIT` and
      `ArchitectureTest` with `./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest=…`. If a test finds a
      server bug: bd issue; stop only if it risks data.
- [ ] **One full round** on the finished build (checklist below), then re-check only what a fix touches.
- [ ] **Large text:** existing problems outside this work stay out: `.243` (closing screen, rest clock) and `mezo-r36n9.270`
      (long exercise names, the block's steppers). Problems in our new views are fixed.
- [ ] One fresh-context review on the most capable model; Critical/Important fixes start with a failing test; minors
      become bd issues under the epic.
- [ ] Docs: `docs/features/boop-ios.md`, the feature-index row, `docs/milestones/roadmap.md` (dated entry),
      `docs/boop-handbook/07-edzes/{03-edzeslejatszo,02-mezociklus-terv}.md`, `_jegyek.json`, `_kiadasok.json`,
      `_funkciok.json` if it lists the video, `ios/README.md`; `node scripts/gen-codemap.mjs`, and
      `node scripts/lint-docs.mjs` with 0 errors / 0 stale.
- [ ] Final gates on the final code: KIT, APP, backend tests above, contract check. Rebase → `--no-ff` merge → push →
      regenerate the code map on the merged tree → delete the branch → fast-forward the primary checkout. Watch CI; a
      red main comes first. The server behaves the same; if the push starts a deploy, check that it's green.
- [ ] **Phone: only with the owner's separate OK at that point** (not part of this plan's OK). First: the `.240.4`
      condition is met, the `.230` hold is lifted by the owner, and the order is agreed with every session that needs
      the phone. If not, finish everything else, add `allapot:elesitesre-var`, and leave the ticket open. Phone
      playback tests use public links. A test that would save needs the owner to choose an exercise and save it
      themself; we make no production write.
- [ ] **End of the series:** check `.235`, `.234`, and the owner's phone checks of `.232`/`.233` (local_79bbf44b has
      them). If this finishes last, push Notion once (`boop-notion` §2); otherwise list the waiting sources in bd.
      Tracker backup, dolt push, report with „Eltérések a tervtől" and what wasn't checked, notification.

## Unknowns and unchecked items (spec §7.1)

| Item | Simulator | Owner's phone (if an install is allowed) |
|---|---|---|
| Link form from Instagram's copy | both the post and the share form handled | **decides it:** read the pasted text. If it's the share form, tell the owner. Supporting it is a separate decision (Boop would have to open the link) |
| What happens to music, muted and with sound | can't show it | music before / during / after, both providers, both ways. A problem is **reported to the owner** (spec §5.5), not fixed with an audio session |
| VoiceOver order and labels | labels in tests and Accessibility Inspector | heard: card, sheet, editor, errors, block |
| Reduced Motion | `$SIM_BIG`, setting on: our view changes don't animate | quick look |
| Slow or no connection | stub: slow after 10 s, offline, retry, late events | real slow network, Wi-Fi off while playing and saving |
| Largest text: states not seen (empty, add, share link, removed, catalog error, offline, slow, all player errors, save errors, read-only, unlinked, rest over, block → Technika) | **all, on `$SIM_SE`** | quick look |
| Rest ends over a video (what is heard); lock, call, return; opening outside for both | the line only | yes; nothing restarts by itself |
| Sheet opening smoothly, no web view before a tap | stub call count; normal-speed look | Instruments only if it visibly stutters |

Anything not checked on a phone stays **not checked** in the report; a simulator result never replaces it.

## Kész, ha…

- [ ] **What the owner sees:** card B (nothing moves; plain photo without a video) and the sheet match §7.1 and the
      pictures; add, watch, replace, remove and undo work from the player and the block; every §5.7 state has its exact
      text; stills on/off; smallest width; no emoji, no "Mezo".
- [ ] **Safe:** matching by id only; explicit null; one save per tap; a failed save or player never changes a link;
      a closing workout is untouched; old `workout.json` restores; a kill and relaunch keep the video.
- [ ] **Workout:** opening, playing and closing change no step, set, value, rest end, notification, alarm or Live
      Activity, also at the end of a rest, in technique rests, after backgrounding and a relaunch. `.232` and `.233`
      flows re-tested.
- [ ] **Block:** unsaved edits survive, a save doesn't mark the draft as changed, discard doesn't undo it, works on a
      locked day and from every block entry point.
- [ ] **Playback:** nothing loads before a tap; one web view; closing stops the sound and releases it; login pages
      blocked; YouTube muted, with nothing over it, and starting at the saved time; outside works for both.
- [ ] **UX/UI + performance:** largest text in every state, VoiceOver labels on every new control, Reduced Motion,
      taps ≥ 44 pt, cached/known content first, the sheet opens smoothly, nothing new at launch or while lifting.
- [ ] **Parity:** every other control and field of the player, the Technika sheet (except the web line), the settings
      sheet and the swap catalog is still there.
- [ ] **Gates:** KIT, APP, backend video ITs + `WorkoutTodayBaselineIT` + `ArchitectureTest`, contract check, code
      map, docs lint 0/0, fresh review, CI green on the merge.
- [ ] **Docs and shipped:** feature doc, index, roadmap, handbook, release row; merged and pushed. Phone install and
      walk-through done with the owner's separate OK, or clearly named as the one remaining step (ticket stays open).

## Amire most adsz engedélyt (what the plan OK covers)

1. Build Tasks 1–8 **once the preconditions hold**, including merge and push to main, without asking again.
2. **Files other open work claims:** only the functions in the table, against `.15` and `.113` only
   (`EdzesStore`, `EdzesRoom`, `WorkoutPlayer`, `DayEditSettingsSheet`, DEBUG part of `PlanPreview`). Both tickets and
   their claims stay. `.235`, `.240`, `.232`, `.230`, `.248`/`.216` and `.227` are **not** covered: we agree with
   their sessions, or wait.
3. One Notion push, only if this finishes the series.

**Not covered:** a phone install (asked separately), lifting the `.230`/`.240` holds, any production data write, a
contract or server change, or changing what was approved. No new cost; no production data change.
