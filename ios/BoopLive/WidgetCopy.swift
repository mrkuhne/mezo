import Foundation

// The words of the widgets and of the workout card (rebuild row 31, `mezo-r36n9.421.77`).

enum WidgetCopy {
    static let stale = "Nyisd meg az Atlast a mai tervhez"
    static let empty = "Mára nincs több teendő"
    /// The day's state on the Mai nap widget (`mezo-r36n9.635.2`): the evening close is done, or still ahead.
    static let dayClosed = "A mai nap lezárva"
    static let closedMark = "Lezárt nap"
    static let openMark = "Zárás hátravan"

    static func clock(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// „holnap 7:30 · Vitamin": tomorrow's first thing under the empty day.
    static func tomorrow(at: Date, title: String) -> String { "holnap \(clock(at)) · \(title)" }
}

/// What the workout card says and which buttons it offers, from its state alone.
extension WorkoutActivityAttributes.ContentState {
    /// What the buttons under the card are.
    enum Buttons: Equatable {
        /// Resting before a plain set: „+15 mp" and „Tovább".
        case rest
        /// Resting inside a technique set: „Tovább" only.
        case next
        /// A set that can be logged from here: „Kész · 80 kg × 8".
        case log(String)
        case none
    }

    /// The countdown runs. A stale card's rest has run out.
    func resting(stale: Bool) -> Bool { restEndsAt != nil && !stale }
    /// The rest ran out with nobody touching the phone: the next set is up.
    func restOver(stale: Bool) -> Bool { phase == .rest && stale }

    func subline(stale: Bool) -> String {
        let set = "\(setIndex). sorozat a \(setCount)-ből"
        switch phase {
        case .rest: return restOver(stale: stale) ? set : "Következik: \(set)"
        case .set: return set
        case .technique: return "Technikás sorozat — az Atlasban folytatod"
        case .debrief: return "Három gyors kérdés az Atlasban"
        }
    }

    /// „80 kg × 8", „12 ism." or nothing (a technique set, the questions).
    var target: String? {
        guard phase == .set || phase == .rest, let reps = targetReps else { return nil }
        guard let kg = targetKg else { return "\(reps) ism." }
        return "\(Self.kg(kg)) kg × \(reps)"
    }

    static func kg(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }

    func buttons(stale: Bool) -> Buttons {
        let resting = resting(stale: stale)
        if phase == .rest && resting { return .rest }
        if phase == .technique && resting { return .next }
        if (phase == .set || restOver(stale: stale)) && canLogHere, let target { return .log(target) }
        return .none
    }

    /// The header for VoiceOver: „Edzés, 7 sorozat kész a 16-ból".
    var progressSpoken: String { "Edzés, \(done) sorozat kész a \(total)-ból" }
}
