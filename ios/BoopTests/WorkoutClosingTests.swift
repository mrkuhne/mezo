import Foundation
import Testing
import BoopCore
@testable import Boop

/// Closing a workout safely (mezo-r36n9.240.3): the covers, the Lock Screen while the ceremony is open, the note.
@MainActor
@Suite(.serialized)
struct WorkoutClosingTests {
    func session(sets: Int = 1) -> WorkoutSession {
        let planned = (0..<sets).map { _ in PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2) }
        let e = PlannedExercise(id: UUID(), name: "Fekvenyomás", muscle: "chest", type: .compound, sets: planned,
                                warmupCount: 0, workingCount: sets, repMin: 6, repMax: 10, targetRIR: 2, anchorKg: 80)
        return WorkoutSession(TodayWorkout(exercises: [e]))
    }

    func note(_ item: OutboxItem) -> WorkoutNotePayload? {
        try? JSONDecoder().decode(WorkoutNotePayload.self, from: item.payload)
    }

    // MARK: - Finishing from the Lock Screen

    @Test func theLastSetFromTheLockScreenEndsInFinish() {      // R6
        var s = session()
        let now = Date()
        #expect(WorkoutLiveActions.apply(.logSet, to: &s, now: now).count == 1)
        guard case .debrief = s.step else { Issue.record("expected the questions, got \(s.step)"); return }
        #expect(s.finishExercise(ExerciseFeedback()) == .finish)
        #expect(s.step == .finish)
    }

    @Test func lockScreenDoesNothingWhileClosing() async {
        let before = WorkoutLiveActions.liveStore
        defer { WorkoutLiveActions.liveStore = before }
        let store = EdzesStore(client: nil, cache: nil)
        store.update(session(sets: 2))                   // ended early from the menu: a set is still open
        store.beginClosing()
        let closing = store.session
        WorkoutLiveActions.liveStore = store
        await WorkoutLiveActions.run(.logSet)
        #expect(store.session == closing)
        #expect(store.session?.loggedSets.isEmpty == true)
    }

    // MARK: - The covers

    @Test func aClosedCoverOnlyActsOnItsOwnPhase() {
        let own: [(WorkoutPhase, CoverClose)] = [(.briefing, .hide), (.playing, .hide), (.ceremony, .finish), (.result, .hide)]
        let phases: [WorkoutPhase] = [.hidden, .briefing, .playing, .ceremony, .result]
        for (cover, expected) in own {
            for now in phases {
                #expect(coverClosed(cover, now: now) == (now == cover ? expected : .ignore), "\(cover) while \(now)")
            }
        }
    }

    @Test func onlyTheCeremonyIsUpWhileClosing() {
        // A tap between the two covers (minimise, „Folytatom", a notification) must not bring the closed workout back.
        for asked: WorkoutPhase in [.hidden, .briefing, .playing, .ceremony, .result] {
            #expect(shownPhase(asked, closing: true) == .ceremony)
            #expect(shownPhase(asked, closing: false) == asked)
        }
    }

    // MARK: - The note

    final class Sent { var items: [OutboxItem] = [] }

    @Test func noteHasNoExercise() async throws {
        let s = session(), sent = Sent()
        let notes = ClosingNotes(session: s, date: "2026-12-01") { sent.items.append($0) }
        notes.save("  Jó volt.  ")
        #expect(notes.saved == "Jó volt.")
        await notes.settle()
        let item = try #require(sent.items.first)
        #expect(sent.items.count == 1)
        #expect(item.kind == .workoutNote && item.groupRef == s.ref && item.date == "2026-12-01")
        #expect(note(item) == WorkoutNotePayload(workoutRef: s.ref, exerciseId: nil, note: "Jó volt."))
    }

    @Test func savesGoOutInOrder() async {
        let sent = Sent()
        let notes = ClosingNotes(session: session(), date: "2026-12-01") { item in
            if self.note(item)?.note == "a" { try? await Task.sleep(for: .milliseconds(80)) }
            sent.items.append(item)
        }
        notes.save("a")
        notes.save("b")
        await notes.settle()
        #expect(sent.items.map { note($0)?.note } == ["a", "b"])
        #expect(Set(sent.items.map(\.id)).count == 2)
        #expect(notes.saved == "b")
    }

    @Test func emptyClears() async throws {
        let sent = Sent()
        let notes = ClosingNotes(session: session(), date: "2026-12-01") { sent.items.append($0) }
        notes.save("valami")
        notes.save("  \n ")
        await notes.settle()
        #expect(notes.saved == "")
        let last = try #require(sent.items.last.flatMap(note))
        #expect(sent.items.count == 2 && last.note == nil)
    }

    @Test func worksAfterEndWorkout() async throws {
        let store = EdzesStore(client: nil, cache: nil)
        store.update(session())
        let s = try #require(store.session), sent = Sent()
        let notes = ClosingNotes(session: s, date: "2026-12-01") { item in
            await Task.yield()
            sent.items.append(item)
        }
        notes.save("a végén")
        store.endWorkout()
        await notes.settle()
        #expect(sent.items.first.flatMap(note)?.workoutRef == s.ref)
    }

    @Test func noteIsCutAt1000Units() {
        #expect(ClosingNotes.clean(String(repeating: "a", count: 1200)).utf16.count == 1000)
        let letters = String(repeating: "a", count: 999)
        #expect(ClosingNotes.clean(letters + "💪") == letters)
        #expect(ClosingNotes.clean(letters + "b") == letters + "b")
        #expect(ClosingNotes.clean("  rövid \n") == "rövid")
    }
}
