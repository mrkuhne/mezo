import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The words of a session move

func moveButtonTitle(_ time: String) -> String { "Áttolom \(time)-\(timeSuffix(time))" }
func movedToast(_ time: String) -> String { "Áttettem \(time)-\(timeSuffix(time))" }
func undoneToast(_ time: String) -> String { "Visszatettem \(time)-\(timeSuffix(time))" }
func undoTitle(_ time: String) -> String { "Vissza \(time)-\(timeSuffix(time))" }

/// After a move: nil = it worked; otherwise what to tell.
func moveProblemToast(_ p: MorningProblem?) -> String? {
    switch p {
    case nil: nil
    case .noSession?: "Ma nincs edzés, amit áttehetnék"
    case .offline?: "Most nem érem el a szervert, próbáld újra"
    default: "Most nem sikerült áttenni"
    }
}

// MARK: - Moving the session (shared by the Mozgás path card and the A napod sheet)

/// Moves today's session, then tells: the problem, or "Áttettem HH:mm-ra" with an undo that puts it back.
@MainActor
func moveSession(_ store: MorningStore, to time: String, planned: String?,
                 toast: @escaping (String) -> Void, undoToast: @escaping (String, @escaping () -> Void) -> Void) async {
    guard !store.moving else { return }      // one move or undo at a time, whichever path asked
    await store.moveSession(to: time)
    if let problem = moveProblemToast(store.problem) { toast(problem); return }
    undoToast(movedToast(time)) { Task { @MainActor in await undoSessionMove(store, planned: planned, toast: toast) } }
}

/// Puts the session back to its planned time and says so (or that it did not work).
@MainActor
func undoSessionMove(_ store: MorningStore, planned: String?, toast: (String) -> Void) async {
    guard !store.moving else { return }
    await store.undoMove()
    if store.problem != nil { toast(SessionText.undoFailed) } else if let planned { toast(undoneToast(planned)) }
}

enum SessionText {
    static let undo = "Visszavonom"
    static let undoFailed = "Most nem sikerült visszatenni"
    static let start = "Indítom"
    static let done = "Megvolt"
}

// MARK: - The session card on the Mozgás path

/// Today's session hanging off the path (spec §5.1a, Mozgás): the exercises as a plain list, the conflict in
/// Boop's words and "Áttolom HH:mm-ra" → move, toast with undo, the brief reloads. Without a conflict: start (S4).
struct SessionCard: View {
    let session: Brief.Session
    let conflict: Brief.Conflict?
    let store: MorningStore
    let toast: (String) -> Void
    let undoToast: (String, @escaping () -> Void) -> Void
    @State private var busy = false

    private var moved: Bool { sessionMoved(planned: session.plannedTime, time: session.time) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !session.exercises.isEmpty {
                // A plain list, not a sideways row: this card is glass, and a swipe row never sits inside a card
                // (owner, 2026-11-28, mezo-r36n9.223).
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(session.exercises.enumerated()), id: \.offset) { _, e in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            NKGlyph("dumbbell-ink", VK.fg.opacity(0.7), size: 14).accessibilityHidden(true)
                            Text(e.name).nkFont(14, .medium).foregroundStyle(VK.fg)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text("\(e.sets) sorozat").nkFont(11, .medium, design: .monospaced).foregroundStyle(VK.fg.opacity(0.6))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if let conflict, !moved, !store.conflictKept {
                Text(conflict.text).nkFont(13.5).foregroundStyle(VK.fg.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                // the station line above already says how long and how many exercises
                Spacer(minLength: 0)
                if moved, let planned = session.plannedTime {
                    smallPill(undoTitle(planned), primary: false) { undo(to: planned) }
                } else if let conflict, !store.conflictKept {
                    smallPill(moveButtonTitle(conflict.suggestedTime), primary: true) { move(to: conflict.suggestedTime) }
                } else if session.done {
                    // A done session is not started again (owner, 2026-11-23: the card still said „Indítom").
                    smallPill(SessionText.done, primary: false) { toast("A mai edzés megvolt.") }
                } else {
                    smallPill(SessionText.start, primary: true) { toast(soonToast("Edzés")) }
                }
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading).nkGlass(20)
    }

    private func move(to time: String) {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            await moveSession(store, to: time, planned: session.plannedTime, toast: toast, undoToast: undoToast)
            busy = false
        }
    }

    private func undo(to planned: String?) {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            await undoSessionMove(store, planned: planned, toast: toast)
            busy = false
        }
    }

    private func smallPill(_ title: String, primary: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).nkFont(13.5, .semibold).foregroundStyle(primary ? NK.ground : VK.fg).lineLimit(1).fixedSize()
                .padding(.horizontal, 13).padding(.vertical, 8)
                .background(Capsule().fill(primary ? VK.fg : VK.fg.opacity(0.14)))
                .opacity(busy || store.moving ? 0.6 : 1)
        }
        .buttonStyle(PCPlain(primary ? .primary : .tap))
        .disabled(busy || store.moving)
    }
}
