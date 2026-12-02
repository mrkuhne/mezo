import Foundation
import Observation
import BoopCore

// Closing a workout safely (mezo-r36n9.240.3): which screen of the workout is up, what a dismissed cover may do, and
// the closing note's saves.

/// `hidden` is not „no workout": the session may well be running, minimised.
enum WorkoutPhase { case hidden, briefing, playing, ceremony, result }

/// What a cover that has just gone away asks of the room.
enum CoverClose { case ignore, hide, finish }

/// SwiftUI may tell a cover's binding late, when the next one is already up: a cover only speaks for its own phase.
/// Closing the ceremony, in any way, ends the workout.
func coverClosed(_ cover: WorkoutPhase, now: WorkoutPhase) -> CoverClose {
    guard cover == now, cover != .hidden else { return .ignore }
    return cover == .ceremony ? .finish : .hide
}

/// What is on screen. While the workout is closing only the ceremony can be: for a moment between the two covers the
/// room can be tapped, and no tap (minimise, „Folytatom", a notification) may bring the closed workout back.
func shownPhase(_ asked: WorkoutPhase, closing: Bool) -> WorkoutPhase {
    closing ? .ceremony : asked
}

/// A „back to the workout" ask (mezo-r36n9.233) with no saved workout to open is spent, so it can't open a later
/// workout's player by itself (mezo-r36n9.240.4). Only once the store is built and its folder known: before that the
/// saved workout hasn't been read, and a real ask must wait for it.
func workoutAskIsSpent(storeReady: Bool, folderKnown: Bool, hasWorkout: Bool) -> Bool {
    storeReady && folderKnown && !hasWorkout
}

/// The closing note of one workout. It keeps the workout's own ref, so a note saved just before the ceremony closes
/// still finds it, and its saves go out one after another — the last one he wrote is the one the server keeps.
@MainActor @Observable
final class ClosingNotes {
    /// The server takes 1000 characters, and it counts UTF-16 units: an emoji is two or more.
    static let limit = 1000

    /// What he saved last; empty when there is no note.
    private(set) var saved = ""

    private let ref: UUID
    private let date: String
    @ObservationIgnored private let send: (OutboxItem) async -> Void
    @ObservationIgnored private var last: Task<Void, Never>?

    init(session: WorkoutSession, date: String, send: @escaping (OutboxItem) async -> Void) {
        self.ref = session.ref
        self.date = date
        self.send = send
    }

    /// Saving again overwrites the note; an empty one clears it.
    func save(_ text: String) {
        saved = Self.clean(text)
        let payload = WorkoutNotePayload(workoutRef: ref, note: saved.isEmpty ? nil : saved)
        let item = OutboxItem.workoutWrite(.workoutNote, payload: TrainPayloadCodec.encode(payload),
                                           workoutRef: ref, date: date, capturedAt: Date())
        let previous = last
        last = Task { [send] in
            await previous?.value
            await send(item)
        }
    }

    /// Returns when every save so far has been handed over.
    func settle() async { await last?.value }

    /// No spaces around it, at most `limit` units, and never half an emoji.
    static func clean(_ text: String) -> String {
        var out = "", units = 0
        for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
            units += character.utf16.count
            guard units <= limit else { break }
            out.append(character)
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
