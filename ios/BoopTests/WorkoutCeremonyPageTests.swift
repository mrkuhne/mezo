import SwiftUI
import Testing
import UIKit
import BoopCore
import BoopDesign
@testable import Boop

/// The page of the workout close and its note (mezo-r36n9.240.7), in a real full-screen cover. Closing the
/// ceremony ends the workout, so closing the note sheet must never close the ceremony. Its buttons are pressed the way
/// VoiceOver presses them.
@MainActor
@Suite(.serialized, AccessibilityAutomation())
struct WorkoutCeremonyPageTests {
    /// What the room does with the ceremony's cover, by the same rule (`coverClosed`).
    @MainActor @Observable final class Room {
        let store = EdzesStore(client: nil, cache: nil)
        let closedAt = Date()
        let review: Bool
        let withNote: Bool
        var phase = WorkoutPhase.ceremony
        var notes: ClosingNotes?
        var noteOpen = false
        var energy: WorkoutEnergy?
        var done = 0
        var finishes = 0
        var sent: [WorkoutNotePayload] = []

        init(review: Bool = false, withNote: Bool? = nil) {
            self.review = review
            self.withNote = withNote ?? !review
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
            if withNote {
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
            finishes += 1                                             // every call, also one with nothing to finish
            notes = nil
            guard store.session != nil else { phase = .hidden; return }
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

    /// The room with its ceremony on screen.
    @MainActor final class Screen {
        let room: Room, window: UIWindow, root: UIViewController
        private(set) var cover: UIViewController
        private let previousKey: UIWindow?

        /// With the page's first moment (when the way out does nothing) already over; or right as it opens.
        init(_ room: Room, settled: Bool = true) async throws {
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            self.room = room
            previousKey = scene.keyWindow
            window = UIWindow(windowScene: scene)
            root = UIHostingController(rootView: Host(room: room))
            cover = root
            window.rootViewController = root
            window.makeKeyAndVisible()
            do {
                let root = root
                await wait { root.presentedViewController?.isBeingPresented == false }
                cover = try #require(root.presentedViewController, "the ceremony must be up")
                guard settled else { return }
                try await see(room.review ? "Vissza" : "Vissza a mai napra")
                // The way out shows 0.3 s before the moment ends, and does nothing for 0.6 s after it.
                try await Task.sleep(for: .milliseconds(1200))
            } catch {
                close()
                throw error
            }
        }

        func close() { window.isHidden = true; window.rootViewController = nil; previousKey?.makeKey() }
        var ceremonyIsUp: Bool { root.presentedViewController === cover && !cover.isBeingDismissed }
        var sheet: UIViewController? { cover.presentedViewController }
        var field: UITextView? { sheet.flatMap { find(UITextView.self, in: $0.view) } }

        func label(_ text: String) -> Bool { label { $0 == text } }
        func label(_ matches: (String) -> Bool) -> Bool { element(matches) != nil }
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
            try await press { $0.hasPrefix("Hogy ment?, ") }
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
        try await screen.see("Vissza a mai napra")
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
        #expect(notes.saved == "a végén" && screen.room.sent.isEmpty) // the same turn: nothing was handed over yet
        screen.room.finish()
        #expect(screen.room.store.session == nil)
        await notes.settle()
        #expect(screen.room.sent == [WorkoutNotePayload(workoutRef: ref, exerciseId: nil, note: "a végén")])
    }

    @Test func reviewHasNoNote() async throws {
        let screen = try await Screen(Room(review: true, withNote: true))   // even if there were one
        defer { screen.close() }
        try await screen.see("Vissza")
        #expect(!screen.label("Vissza a mai napra"))
        #expect(!screen.label { $0.hasPrefix("Hogy ment?") })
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
        try? await Task.sleep(for: .milliseconds(600))                // the old page has no more to say
        screen.room.noteOpen = true                                   // the worst case: the old sheet left it on
        await Task.yield()
        #expect(screen.room.noteOpen)
        screen.room.begin()
        await wait { screen.root.presentedViewController?.isBeingPresented == false }
        _ = try #require(screen.root.presentedViewController)
        await wait { !screen.room.noteOpen }
        #expect(!screen.room.noteOpen && screen.room.finishes == 1)
    }

    /// The way out arrives with the end of the opening moment: a tap meant to finish that must not end the workout.
    @Test func aQuickTapAsThePageSettlesStaysOnThePage() async throws {
        let screen = try await Screen(Room(), settled: false)
        defer { screen.close() }
        for _ in 0..<800 where !screen.label("Vissza a mai napra") { try? await Task.sleep(for: .milliseconds(10)) }
        try await screen.press("Vissza a mai napra")
        try? await Task.sleep(for: .milliseconds(1200))
        #expect(screen.ceremonyIsUp && screen.room.finishes == 0 && screen.room.done == 0)
        try await screen.press("Vissza a mai napra")
        await wait { screen.root.presentedViewController == nil }
        #expect(screen.room.finishes == 1 && screen.room.done == 1)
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
        try await screen.see("Hát, 1 szett")
        #expect(!screen.label { $0.contains("kilokalória") })
        screen.room.energy = WorkoutEnergy(kcal: 380, source: .estimate)
        await wait { screen.label { $0.hasPrefix("kb. 380 kilokalória, ") } }
        #expect(screen.label { $0.hasPrefix("kb. 380 kilokalória, ") })
        screen.room.energy = WorkoutEnergy(kcal: 412, source: .watch)
        await wait { screen.label { $0.hasPrefix("412 kilokalória, ") } }
        #expect(screen.label { $0.hasPrefix("412 kilokalória, ") })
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

/// SwiftUI only builds its accessibility elements when something reads them, and there is no public switch for that:
/// test automation is on while the suite runs. The switch is a setting of the **simulator** that outlives the test
/// process, so what was there before is put back, also after a failure. After a crash the next run does it, from the
/// value kept in the test host's defaults. Test target and simulator only. Suites that use it take turns: they share the
/// switch and the screen.
struct AccessibilityAutomation: SuiteTrait, TestScoping {
    struct Unavailable: Error {}
    private static let key = "boopTests.automationBefore"
    private static let turn = Turn()

    private actor Turn {
        private var taken = false
        private var waiting: [CheckedContinuation<Void, Never>] = []
        func take() async {
            if taken { await withCheckedContinuation { waiting.append($0) } } else { taken = true }
        }
        func pass() {
            if waiting.isEmpty { taken = false } else { waiting.removeFirst().resume() }
        }
    }

    func provideScope(for test: Test, testCase: Test.Case?, performing run: @Sendable () async throws -> Void) async throws {
        #if targetEnvironment(simulator)
        typealias Get = @convention(c) () -> Int32
        typealias Set = @convention(c) (Int32) -> Void
        guard let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let get = dlsym(lib, "_AXSAutomationEnabled").map({ unsafeBitCast($0, to: Get.self) }),
              let set = dlsym(lib, "_AXSSetAutomationEnabled").map({ unsafeBitCast($0, to: Set.self) })
        else { throw Unavailable() }
        await Self.turn.take()
        let defaults = UserDefaults.standard
        let before = (defaults.object(forKey: Self.key) as? Int).map(Int32.init) ?? get()
        defaults.set(Int(before), forKey: Self.key)
        set(1)
        let result: Result<Void, any Error>
        do { try await run(); result = .success(()) } catch { result = .failure(error) }
        set(before)
        if get() == before { defaults.removeObject(forKey: Self.key) } else { Issue.record("the switch was not restored") }
        await Self.turn.pass()
        try result.get()
        #else
        throw Unavailable()
        #endif
    }
}

@MainActor
enum Accessibility {
    static func elements(in object: NSObject) -> [NSObject] {
        if object.isAccessibilityElement { return [object] }
        if (object as? UIView)?.isHidden == true || object.accessibilityElementsHidden { return [] }
        if let inside = object.accessibilityElements, !inside.isEmpty {
            return inside.compactMap { $0 as? NSObject }.flatMap { elements(in: $0) }
        }
        return ((object as? UIView)?.subviews ?? []).flatMap { elements(in: $0) }
    }
}
