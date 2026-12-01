import SwiftUI
import Testing
import UIKit
import BoopCore
import BoopDesign
@testable import Boop

/// The second step of the workout close and its note (mezo-r36n9.240.7), in a real full-screen cover. Closing the
/// ceremony ends the workout, so closing the note sheet must never close the ceremony. Its buttons are pressed the way
/// VoiceOver presses them.
@MainActor
@Suite(.serialized)
struct WorkoutCeremonyPageTests {
    /// What the room does with the ceremony's cover, by the same rule (`coverClosed`).
    @MainActor @Observable final class Room {
        let store = EdzesStore(client: nil, cache: nil)
        let closedAt = Date()
        let review: Bool
        var phase = WorkoutPhase.ceremony
        var notes: ClosingNotes?
        var noteOpen = false
        var energy: WorkoutEnergy?
        var done = 0
        var finishes = 0
        var sent: [WorkoutNotePayload] = []

        init(review: Bool = false) {
            self.review = review
            begin()
        }

        /// A finished workout, with its own note, and its ceremony on top.
        func begin() {
            let exercise = PlannedExercise(id: UUID(), name: "Evezés", muscle: "back", type: .compound,
                                           sets: [PrescribedSet(kind: .working, targetKg: 60, targetReps: 10)],
                                           warmupCount: 0, workingCount: 1, repMin: 8, repMax: 12, targetRIR: 2)
            var session = WorkoutSession(TodayWorkout(exercises: [exercise]), startedAt: closedAt.addingTimeInterval(-3600))
            _ = session.log(kg: 60, reps: 10, rir: nil, now: closedAt)
            store.update(session)
            if !review {
                notes = ClosingNotes(session: session, date: "2026-12-01") { [weak self] item in
                    await Task.yield()
                    guard let note = try? JSONDecoder().decode(WorkoutNotePayload.self, from: item.payload) else { return }
                    self?.sent.append(note)
                }
            }
            phase = .ceremony
        }

        func closed() { if coverClosed(.ceremony, now: phase) == .finish { finish() } }
        func finish() {
            notes = nil
            guard store.session != nil else { phase = .hidden; return }
            finishes += 1
            store.endWorkout()
            phase = .hidden
        }
    }

    struct Host: View {
        @Bindable var room: Room
        var body: some View {
            // The room is redrawn when the sheet opens, as the real one is.
            ZStack { Color.black; Text(room.noteOpen ? "nyitva" : "zárva") }
                .fullScreenCover(isPresented: Binding(get: { room.phase == .ceremony && room.store.session != nil },
                                                      set: { if !$0 { room.closed() } })) {
                    if let session = room.store.session {
                        WorkoutCeremony(session: session, hue: .mozgas, energy: room.energy, closedAt: room.closedAt,
                                        review: room.review, notes: room.notes, noteOpen: $room.noteOpen,
                                        onDone: { room.done += 1; room.finish() })
                    }
                }
        }
    }

    /// The room with its ceremony on screen, on step two.
    @MainActor final class Screen {
        let room: Room, window: UIWindow, root: UIViewController
        private(set) var cover: UIViewController

        init(_ room: Room) async throws {
            Accessibility.on()
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            self.room = room
            window = UIWindow(windowScene: scene)
            root = UIHostingController(rootView: Host(room: room))
            cover = root
            window.rootViewController = root
            window.makeKeyAndVisible()
            let root = root
            await wait { root.presentedViewController?.isBeingPresented == false }
            cover = try #require(root.presentedViewController, "the ceremony must be up")
            try await press("Részletek")
            try await see("Vissza az értékeléshez")
        }

        func close() { window.isHidden = true; window.rootViewController = nil }
        var ceremonyIsUp: Bool { root.presentedViewController === cover && !cover.isBeingDismissed }
        var sheet: UIViewController? { cover.presentedViewController }
        var field: UITextView? { sheet.flatMap { find(UITextView.self, in: $0.view) } }

        func label(_ text: String) -> Bool { element { $0 == text } != nil }
        private func element(_ matches: (String) -> Bool) -> NSObject? {
            let top: UIViewController = sheet ?? (cover === root ? root : cover)
            return Accessibility.elements(in: top.view).first { matches($0.accessibilityLabel ?? "") }
        }
        func see(_ text: String) async throws {
            await wait { self.label(text) }
            try #require(label(text), "\(text) must be on the page")
        }
        func press(_ text: String) async throws { try await press { $0 == text } }
        func press(_ matches: @escaping (String) -> Bool) async throws {
            await wait { self.element(matches) != nil }
            let button = try #require(element(matches), "the button must be on the page")
            #expect(button.accessibilityActivate())
        }

        func openNote() async throws {
            try await press { $0.hasPrefix("Hogy ment?") }
            await wait { self.field != nil && self.sheet?.isBeingPresented == false }
            _ = try #require(field, "the note sheet must open with its field")
        }
        func type(_ text: String) async throws {
            let field = try #require(field)
            field.selectAll(nil)
            if text.isEmpty { field.deleteBackward() } else { field.insertText(text) }
            await wait { field.text == text }
        }
        func sheetGone() async {
            await wait { self.sheet == nil }
            #expect(sheet == nil, "the note sheet must be closed")
            // A late word from the sheet would come now.
            try? await Task.sleep(for: .milliseconds(600))
        }
        func dismiss(_ page: UIViewController) async {
            await withCheckedContinuation { done in page.dismiss(animated: false) { done.resume() } }
        }
    }

    @Test func closingTheNoteKeepsTheCeremony() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }

        try await screen.openNote()
        #expect(screen.room.noteOpen, "the room must know: nothing may open over the sheet")
        let sheet = try #require(screen.sheet)
        #expect(sheet.sheetPresentationController != nil)
        await screen.dismiss(sheet)
        await screen.sheetGone()
        #expect(screen.ceremonyIsUp && screen.room.done == 0 && screen.room.finishes == 0)
        #expect(!screen.room.noteOpen)

        try await screen.openNote()
        try await screen.type("Jól ment.")
        try await screen.press("Mentem")
        await screen.sheetGone()
        #expect(screen.ceremonyIsUp && screen.room.done == 0 && screen.room.finishes == 0)
        #expect(!screen.room.noteOpen)
        #expect(screen.room.store.session != nil)
        try await screen.see("Vissza az értékeléshez")                // still on step two
    }

    @Test func unsavedNoteIsDropped() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        try await screen.openNote()
        try await screen.type("félbehagyott")
        await screen.dismiss(try #require(screen.sheet))
        await screen.sheetGone()
        #expect(screen.room.notes?.saved == "")
        try await screen.see("Hogy ment?, Írd ide, ha van mit.")
        try await screen.openNote()
        #expect(screen.field?.text == "")
        await screen.room.notes?.settle()
        #expect(screen.room.sent.isEmpty)
    }

    @Test func savedNoteIsOnTheRowAndCanBeChanged() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        let notes = try #require(screen.room.notes)
        var before = ""
        for text in ["a", "b", ""] {
            try await screen.openNote()
            #expect(screen.field?.text == before, "the sheet opens with what he saved last")
            try await screen.type(text)
            try await screen.press("Mentem")
            await screen.sheetGone()
            try await screen.see("Hogy ment?, " + (text.isEmpty ? "Írd ide, ha van mit." : text))
            before = text
        }
        await notes.settle()
        #expect(screen.room.sent.map(\.note) == ["a", "b", nil])
        #expect(Set(screen.room.sent.map(\.workoutRef)) == [try #require(screen.room.store.session).ref])
        #expect(screen.ceremonyIsUp && screen.room.finishes == 0)
    }

    /// The field itself stops at the server's limit (UTF-16 units), and typing a space is still possible.
    @Test func theFieldStopsAtTheLimit() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        try await screen.openNote()
        try await screen.type("szünet ")
        #expect(screen.field?.text == "szünet ")
        let field = try #require(screen.field)
        field.selectAll(nil)
        field.insertText(String(repeating: "a", count: 999) + "💪")
        await wait { field.text.utf16.count == 999 }
        #expect(field.text == String(repeating: "a", count: 999))
    }

    /// Leaving right after saving must not lose the note: it has the workout's ref from before the session was cleared.
    @Test func aNoteSavedJustBeforeLeavingIsSent() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        let notes = try #require(screen.room.notes), ref = try #require(screen.room.store.session).ref
        try await screen.openNote()
        try await screen.type("a végén")
        try await screen.press("Mentem")
        screen.room.finish()                                          // the same turn: nothing was handed over yet
        #expect(screen.room.store.session == nil)
        await notes.settle()
        #expect(screen.room.sent == [WorkoutNotePayload(workoutRef: ref, exerciseId: nil, note: "a végén")])
    }

    @Test func reviewHasNoNote() async throws {
        let screen = try await Screen(Room(review: true))
        defer { screen.close() }
        try await screen.see("Vissza")
        #expect(!screen.label("Vissza a mai napra"))
        #expect(!screen.label("Hogy ment?, Írd ide, ha van mit."))
        try await screen.press("Vissza")
        await wait { screen.root.presentedViewController == nil }
        #expect(screen.room.done == 1)
    }

    @Test func systemDismissFinishesOnce() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        await screen.dismiss(screen.cover)
        await wait { screen.room.finishes > 0 }
        try? await Task.sleep(for: .milliseconds(600))
        #expect(screen.room.finishes == 1 && screen.room.done == 0)
        #expect(screen.room.phase == .hidden && screen.root.presentedViewController == nil)
    }

    /// The system can close the ceremony with the note sheet still open: the next ceremony starts with it closed, or
    /// the room would believe something is open over it.
    @Test func theNextCeremonyStartsWithTheNoteClosed() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        try await screen.openNote()
        #expect(screen.room.noteOpen)
        await screen.dismiss(screen.root)                             // the ceremony and the sheet on it, together
        await wait { screen.room.finishes > 0 && screen.root.presentedViewController == nil }
        #expect(screen.room.finishes == 1)
        screen.room.noteOpen = true                                   // the worst case: the old sheet left it on
        screen.room.begin()
        await wait { screen.root.presentedViewController?.isBeingPresented == false }
        _ = try #require(screen.root.presentedViewController)
        await wait { !screen.room.noteOpen }
        #expect(!screen.room.noteOpen && screen.room.finishes == 1)
    }

    @Test func theWayOutFinishesOnce() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        try await screen.press("Vissza a mai napra")
        await wait { screen.root.presentedViewController == nil }
        try? await Task.sleep(for: .milliseconds(600))
        #expect(screen.room.finishes == 1 && screen.room.done == 1)
    }

    /// One element each, with everything on it; the kcal may come late, and nothing is guessed before.
    @Test func eachPartIsOneElement() async throws {
        let screen = try await Screen(Room())
        defer { screen.close() }
        try await screen.see("hát, 1 szett")
        #expect(!screen.label("Körülbelül 380 kilokalória, becslés"))
        screen.room.energy = WorkoutEnergy(kcal: 380, source: .estimate)
        try await screen.see("Körülbelül 380 kilokalória, becslés")
        screen.room.energy = WorkoutEnergy(kcal: 412, source: .watch)
        try await screen.see("412 kilokalória, az órád mérte")
    }
}

@MainActor
private func wait(_ condition: () -> Bool) async {
    for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
}

@MainActor
private func find<V: UIView>(_ type: V.Type, in view: UIView) -> V? {
    if let hit = view as? V { return hit }
    for sub in view.subviews { if let hit = find(type, in: sub) { return hit } }
    return nil
}

/// SwiftUI only builds its accessibility elements when something reads them: test automation is switched on for that.
@MainActor
private enum Accessibility {
    static func on() {
        guard let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let set = dlsym(lib, "_AXSSetAutomationEnabled") else { return }
        unsafeBitCast(set, to: (@convention(c) (Int32) -> Void).self)(1)
    }

    static func elements(in object: NSObject) -> [NSObject] {
        if object.isAccessibilityElement { return [object] }
        if (object as? UIView)?.isHidden == true || object.accessibilityElementsHidden { return [] }
        if let inside = object.accessibilityElements, !inside.isEmpty {
            return inside.compactMap { $0 as? NSObject }.flatMap { elements(in: $0) }
        }
        return ((object as? UIView)?.subviews ?? []).flatMap { elements(in: $0) }
    }
}
