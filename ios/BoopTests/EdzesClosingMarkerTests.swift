import Foundation
import Testing
import BoopCore
@testable import Boop

/// A closing workout stays closed (mezo-r36n9.240.4): the ceremony's state lived only in the store, so an app killed —
/// or a room rebuilt — before the page closed brought back a closed workout that could be continued, took a fresh plan
/// and ended later than it did. The store writes a small marker beside `workout.json` the moment the page opens.
@MainActor
struct EdzesClosingMarkerTests {
    let folder = URL.temporaryDirectory.appendingPathComponent("closing-\(UUID().uuidString)", isDirectory: true)
    let opened = Date(timeIntervalSince1970: 1_764_600_000)

    func store(at now: Date) -> EdzesStore {
        EdzesStore(client: nil, cache: nil, folder: folder, clock: { now })
    }

    func session() -> WorkoutSession {
        let exercise = PlannedExercise(id: UUID(), name: "Evezés", muscle: "back", type: .compound,
                                       sets: [PrescribedSet(kind: .working, targetKg: 60, targetReps: 10),
                                              PrescribedSet(kind: .working, targetKg: 60, targetReps: 10)],
                                       warmupCount: 0, workingCount: 2, repMin: 8, repMax: 12, targetRIR: 2)
        var s = WorkoutSession(TodayWorkout(exercises: [exercise]), startedAt: opened.addingTimeInterval(-3600))
        _ = s.log(kg: 60, reps: 10, rir: nil, now: opened.addingTimeInterval(-60))
        return s
    }

    /// A store with a running workout whose page has just opened.
    func closing() throws -> (EdzesStore, WorkoutSession) {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let first = store(at: opened)
        let s = session()
        first.update(s)
        first.beginClosing()
        return (first, s)
    }

    var markerFile: URL { EdzesStore.closingFile(in: folder) }
    var sessionFile: URL { EdzesStore.sessionFile(in: folder) }

    @Test func aKilledCeremonyEndsWithTheTimeItsPageOpened() throws {
        let (_, s) = try closing()
        #expect(FileManager.default.fileExists(atPath: markerFile.path))

        let reopened = store(at: opened.addingTimeInterval(5 * 3600))   // hours later, offline or not
        #expect(reopened.session == nil && reopened.closingSince == nil)
        #expect(reopened.finished?.finishedAt == opened)
        #expect(reopened.finished?.session.ref == s.ref)
        #expect(reopened.finished?.session.loggedSets.count == 1)
        #expect(!FileManager.default.fileExists(atPath: sessionFile.path))
        #expect(!FileManager.default.fileExists(atPath: markerFile.path))
    }

    /// The folder can arrive after the store is built (sign-in lands a render later): the marker is read then.
    @Test func aStoreAttachedLaterAlsoEndsIt() throws {
        let (_, s) = try closing()
        let late = EdzesStore(client: nil, cache: nil, folder: nil, clock: { opened.addingTimeInterval(60) })
        #expect(late.session == nil)
        late.attach(folder: folder)
        #expect(late.session == nil && late.finished?.finishedAt == opened && late.finished?.session.ref == s.ref)
    }

    @Test func withoutAMarkerTheWorkoutStillRuns() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let s = session()
        store(at: opened).update(s)
        let reopened = store(at: opened.addingTimeInterval(60))
        #expect(reopened.session?.ref == s.ref && reopened.closingSince == nil && reopened.finished == nil)
    }

    @Test func aDamagedMarkerChangesNothing() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let s = session()
        store(at: opened).update(s)
        try Data("not json".utf8).write(to: markerFile)
        let reopened = store(at: opened.addingTimeInterval(60))
        #expect(reopened.session?.ref == s.ref && reopened.closingSince == nil)
        #expect(try Data(contentsOf: markerFile) == Data("not json".utf8), "a check only: nothing is removed")
    }

    /// A marker left from another workout must never close a later one.
    @Test func anotherWorkoutsMarkerChangesNothing() throws {
        let (first, _) = try closing()
        first.endWorkout()
        let other = EdzesStore.ClosingMarker(workoutRef: UUID(), closedAt: opened)
        let next = session()
        store(at: opened).update(next)
        try JSONEncoder().encode(other).write(to: markerFile)
        let reopened = store(at: opened.addingTimeInterval(60))
        #expect(reopened.session?.ref == next.ref && reopened.closingSince == nil)
        // The next page overwrites it with its own.
        reopened.beginClosing()
        #expect(EdzesStore.readClosing(in: folder, for: next)?.closedAt == opened.addingTimeInterval(60))
    }

    @Test func endingTheWorkoutRemovesTheMarker() throws {
        let (first, _) = try closing()
        first.endWorkout()
        #expect(!FileManager.default.fileExists(atPath: markerFile.path))
        #expect(first.finished?.finishedAt == opened)
    }

    /// The Lock Screen card of a killed app: a closing workout takes no set and nothing is queued.
    @Test func theLockScreenCardDoesNothingWhileClosing() async throws {
        let (_, s) = try closing()
        let before = try Data(contentsOf: sessionFile)
        let outbox = Outbox(directory: folder.appendingPathComponent("outbox"), sender: Silent())
        await WorkoutLiveActions.runOnFile(.logSet, file: sessionFile, outbox: outbox, now: opened.addingTimeInterval(30))
        #expect(try Data(contentsOf: sessionFile) == before)
        #expect(await outbox.pending.isEmpty)
        #expect(try JSONDecoder().decode(WorkoutSession.self, from: before).ref == s.ref)
    }

    /// Another workout's marker leaves the card working as before.
    @Test func theLockScreenCardStillWorksWithAStaleMarker() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store(at: opened).update(session())
        try JSONEncoder().encode(EdzesStore.ClosingMarker(workoutRef: UUID(), closedAt: opened)).write(to: markerFile)
        let outbox = Outbox(directory: folder.appendingPathComponent("outbox"), sender: Silent())
        await WorkoutLiveActions.runOnFile(.logSet, file: sessionFile, outbox: outbox, now: opened.addingTimeInterval(30))
        let saved = try JSONDecoder().decode(WorkoutSession.self, from: Data(contentsOf: sessionFile))
        #expect(saved.loggedSets.count == 2)
        #expect(await outbox.pending.map(\.kind) == [.workoutSet])
    }
}

extension EdzesClosingMarkerTests {
    /// No marker at all: the card logs the set as today.
    @Test func theLockScreenCardWorksWithoutAMarker() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store(at: opened).update(session())
        let outbox = Outbox(directory: folder.appendingPathComponent("outbox"), sender: Silent())
        await WorkoutLiveActions.runOnFile(.logSet, file: sessionFile, outbox: outbox, now: opened.addingTimeInterval(30))
        let saved = try JSONDecoder().decode(WorkoutSession.self, from: Data(contentsOf: sessionFile))
        #expect(saved.loggedSets.count == 2)
        #expect(await outbox.pending.map(\.kind) == [.workoutSet])
    }

    /// After the relaunch that ended the closing workout, a later workout's card works.
    @Test func aLaterWorkoutsCardWorksAfterTheRelaunch() async throws {
        _ = try closing()
        let reopened = store(at: opened.addingTimeInterval(3600))
        #expect(reopened.session == nil)
        let later = session()
        reopened.update(later)
        let outbox = Outbox(directory: folder.appendingPathComponent("outbox"), sender: Silent())
        await WorkoutLiveActions.runOnFile(.logSet, file: sessionFile, outbox: outbox, now: opened.addingTimeInterval(3630))
        let saved = try JSONDecoder().decode(WorkoutSession.self, from: Data(contentsOf: sessionFile))
        #expect(saved.ref == later.ref && saved.loggedSets.count == 2)
        #expect(await outbox.pending.map(\.kind) == [.workoutSet])
    }
}

/// A „back to the workout" ask with no saved workout to open is spent once the saved workout has been read, so it can't
/// open a later workout's player by itself. While the store isn't built or the folder isn't known yet it waits: on a
/// cold launch the room's first render comes before the store reads `workout.json`.
struct WorkoutAskTests {
    @Test func anAskWithNothingToOpenIsSpent() {
        #expect(workoutAskIsSpent(storeReady: true, folderKnown: true, hasWorkout: false))
    }

    @Test func anAskWaitsUntilTheSavedWorkoutIsRead() {
        #expect(!workoutAskIsSpent(storeReady: false, folderKnown: true, hasWorkout: false))
        #expect(!workoutAskIsSpent(storeReady: true, folderKnown: false, hasWorkout: false))
        #expect(!workoutAskIsSpent(storeReady: false, folderKnown: false, hasWorkout: false))
    }

    @Test func anAskForARunningWorkoutIsNeverSpentHere() {
        #expect(!workoutAskIsSpent(storeReady: true, folderKnown: true, hasWorkout: true))
    }
}

private struct Silent: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .offline }
}
