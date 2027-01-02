import SwiftUI
import BoopCore
import BoopDesign

/// Sport → „Sport rögzítése" (`mezo-r36n9.203`, spec §5.6): after a session the watch recorded, the time, length and
/// kcal come pre-filled from Apple Health („Az órádról") and he marks only the effort (+ sets and shoulder for
/// volleyball); without a watch he picks the sport and the length. Saved on the phone first (`OutboxKind.sportSession`)
/// and sent when the net allows; the room shows it as done at once.
///
/// The same sheet corrects a logged session from the Napló (`mezo-r36n9.205`): pre-filled, „Alkalom javítása", the
/// correction and the delete go straight to the server (they need the net; the sheet stays open on failure).
struct SportLogSheet: View {
    let tonight: SportTonight?
    let saved: (SportSessionPayload) -> Void
    let editing: SportSessionRecord?
    let update: ((SportSessionEdit) async throws -> Void)?
    let remove: (() async throws -> Void)?
    @State var confirmDelete = false
    @Environment(\.dismiss) var dismiss
    @Environment(RitmusEnvironment.self) var ritmus: RitmusEnvironment?
    @Environment(\.dynamicTypeSize) var typeSize
    @State var kind: SportKind
    @State var minutes: Int
    @State var rpe: Int
    @State var sets = 5
    @State var shoulder = 6
    @State var note = ""
    @State var busy = false
    @State var problem: String?
    /// S6: the „+" sheet's quick entry also asks „Mikor?" (a session from earlier today or yesterday) — only while no
    /// Watch workout fills the time in.
    var withWhen = false
    @State var when: WhenChoice = .previewDefault
    /// The movement Atlas noticed and he now names (`mezo-r36n9.547`): its own start and length, both his to correct.
    var detected: DetectedMovement?
    @State var startedAt = Date()
    /// The planned session this log is for (the day card's check): named on the sheet, and the log lands on its day.
    var plannedFor: SportLogDay?
    /// His own pick; until then the suggested effort follows the kind.
    @State var effortPicked = false

    init(detected: DetectedMovement, saved: @escaping (SportSessionPayload) -> Void) {
        tonight = nil; self.saved = saved; editing = nil; update = nil; remove = nil
        self.detected = detected
        _kind = State(initialValue: detected.guess)
        _minutes = State(initialValue: detected.loggedMinutes)
        _startedAt = State(initialValue: detected.start)
        _rpe = State(initialValue: DetectedMovement.effort(for: detected.guess))
    }

    init(tonight: SportTonight?, lastRpe: Int, withWhen: Bool = false, plannedFor: SportLogDay? = nil,
         saved: @escaping (SportSessionPayload) -> Void) {
        self.plannedFor = plannedFor
        self.tonight = tonight; self.saved = saved; editing = nil; update = nil; remove = nil
        self.withWhen = withWhen
        _kind = State(initialValue: plannedFor?.kind ?? tonight?.sportKind ?? .volleyball)
        _minutes = State(initialValue: tonight?.health?.minutes ?? plannedFor?.minutes ?? tonight?.durationMin ?? 90)
        _rpe = State(initialValue: (1...10).contains(lastRpe) ? lastRpe : 6)
    }

    init(editing record: SportSessionRecord, update: @escaping (SportSessionEdit) async throws -> Void,
         remove: @escaping () async throws -> Void) {
        tonight = nil; saved = { _ in }; editing = record; self.update = update; self.remove = remove
        _kind = State(initialValue: record.kind)
        _minutes = State(initialValue: record.duration.map { max(1, $0) } ?? 60)
        _rpe = State(initialValue: record.rpe.map { min(10, max(1, Int($0.rounded()))) } ?? 6)
        _sets = State(initialValue: record.setsPlayed ?? 5)
        _shoulder = State(initialValue: record.shoulderStrain.map { min(10, max(1, $0)) } ?? 6)
        _note = State(initialValue: record.notes ?? "")
    }

    /// The watch's workout, when tonight has one — and only for a session not logged yet (never when correcting).
    var health: SportHealthWorkout? { editing != nil || tonight?.moment == "DONE" ? nil : tonight?.health }

    /// The face is in `PSportSheets.swift`; the state and the save are here.
    var body: some View {
        porcelain
    }

    var title: String {
        if editing != nil { return "Alkalom javítása" }
        if detected != nil { return "Mi volt ez?" }
        guard let h = health else { return "Mit sportoltál?" }
        if plannedFor != nil { return kind.name }
        return "\(kind.name) · ma\(sportStartClock(h).map { " \($0)" } ?? "")"
    }

    func save() async {
        if let editing, let update {
            busy = true
            defer { busy = false }
            do {
                try await update(SportSessionEdit.of(editing, kind: kind, minutes: minutes, rpe: rpe, sets: sets,
                                                     shoulder: shoulder, note: note))
            } catch {
                problem = Self.failure(error, "javításhoz")
            }
            return
        }
        guard let ritmus else { problem = "Most nem tudom eltenni."; return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        var payload = payload(today: ritmus.day(of: now), now: now)
        if let detected {
            payload.kcalOverride = detected.kcal(for: minutes)
            payload = Self.dated(payload, day: ritmus.day(of: startedAt), moment: startedAt)
        } else if withWhen, health == nil {
            let moment = whenResolved(when, now: now, calendar: .current)
            payload = Self.dated(payload, day: ritmus.day(of: moment), moment: moment)
        }
        do {
            try await ritmus.captureSport(payload)
            saved(payload)
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}

extension SportLogSheet {
    /// What he sees on the sheet, for the planned day or for now. A past day's session without a time stays without one.
    func payload(today: String, now: Date) -> SportSessionPayload {
        let h = health
        let day = plannedFor?.date ?? today
        return SportSessionPayload(
            sport: kind.rawValue, date: day,
            time: h.flatMap { sportStartClock($0) } ?? plannedFor?.time ?? tonight?.time ?? (day == today ? clockLabel(now) : nil),
            durationMinutes: h?.minutes ?? minutes,
            setsPlayed: kind.hasSetsAndShoulder ? sets : nil, rpe: Double(rpe),
            shoulderStrain: kind.hasSetsAndShoulder ? shoulder : nil,
            notes: note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : note,
            kcalOverride: h?.kcal)
    }

    /// The session moved to the „Mikor?" choice: its day and its clock time reach the server unchanged.
    static func dated(_ payload: SportSessionPayload, day: String, moment: Date) -> SportSessionPayload {
        var p = payload
        p.date = day
        p.time = clockLabel(moment)
        return p
    }

    func delete() async {
        guard let remove else { return }
        busy = true
        defer { busy = false }
        do { try await remove() } catch { problem = Self.failure(error, "törléshez") }
    }

    static func failure(_ error: Error, _ what: String) -> String {
        if let e = error as? PlanFetchError, e == .offline { return "Nincs net — a \(what) kapcsolat kell. Próbáld újra, ha van net." }
        return "Most nem sikerült — próbáld újra."
    }
}
/// Sport → „Ma kihagyom" (spec §5.6): eight reasons; illness or injury does not count as a skip, and the gym follows.
struct SportSkipSheet: View {
    let tonight: SportTonight?
    /// The session's day when it is not today (nil = today).
    var date: String?
    let skip: (SportSkipReason) async throws -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var reason: SportSkipReason = .TIRED
    @State var busy = false
    @State var problem: String?
    @Environment(\.dismiss) var dismiss

    /// The face is in `PSportSheets.swift`.
    var body: some View {
        porcelain
    }

    var kind: SportKind { tonight?.sportKind ?? .other }

    static func title(date: String?, kind: SportKind) -> String {
        "Kihagyod a \(date.map(hetDayAdjective) ?? "mai") \(sportAccusative(kind))?"
    }
    static func line(date: String?, time: String?) -> String {
        [date.map { hetDayLine($0, today: "") } ?? "Ma", time.map(hetClock)].compactMap { $0 }.joined(separator: " · ")
    }

    func send() async {
        busy = true
        defer { busy = false }
        do {
            try await skip(reason)
        } catch let e as PlanFetchError where e == .offline {
            problem = "Nincs net — a kihagyáshoz kapcsolat kell. Próbáld újra, ha van net."
        } catch {
            problem = "Most nem sikerült — próbáld újra."
        }
    }
}
