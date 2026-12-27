import SwiftUI
import BoopCore
import BoopDesign

/// The payoff after a check-in (mezo-r36n9.340 spec §5.4, §5.7 — the approved spike): Boop acting out the mood the
/// answers add up to on the Ma page's top band, with the four moments and the time; Boop's line when it arrives; the
/// chart pager (opens on Energia; tap a dot → that check-in's answers and what the watch said); the info pager;
/// "Mondj hozzá egy mondatot" (voice or typed — the check-in's note) and *Kész*.
@MainActor enum CheckinDone {

    // MARK: - Hero: Boop's mood

    /// The Monday of the check-in's week (the capacity store's key).
    static func monday(_ env: RitmusEnvironment, date: String) -> String {
        var cal = env.calendar
        cal.firstWeekday = 2
        guard let d = env.dayDate(date), let start = cal.dateInterval(of: .weekOfYear, for: d)?.start else { return date }
        return env.day(of: start)
    }

    static func dots(_ day: DayLedger, calendar: Calendar) -> [String: [CheckinChartDot]] {
        var out: [String: [CheckinChartDot]] = [:]
        for c in day.checkIns.sorted(by: { $0.capturedAt < $1.capturedAt }) {
            let hour = EnergyCurveGeometry.hour(of: c.capturedAt, calendar: calendar)
            for (key, v) in c.values { out[key, default: []].append(CheckinChartDot(id: c.id, hour: hour, value: v)) }
        }
        return out
    }

    // MARK: - Copy

    /// Every item's label as its question screen shows it (energy … the day's balance).
    static let itemLabels: [String: String] = Dictionary(uniqueKeysWithValues:
        ["energy", "mood", "stress", "body", "mental", "motivation", "hunger", "craving", "digestion", "connection", "rested",
         "soreness", "pain", "day"].compactMap { k in CheckInQuestions.question(for: k).map { (k, $0.label) } })
    static var coreLabels: [String: String] { itemLabels }
    static let coreOrder = ["energy", "mood", "stress", "body", "mental"]

    /// The asked items in ask order (rows from the web carry none: their answered items), the question of the day as
    /// "A nap kérdése"; an asked item without an answer is "—".
    static func answers(_ c: LedgerCheckIn) -> [CheckInDetailAnswer] {
        var keys = c.askedItems
        if keys.isEmpty {
            keys = coreOrder.filter { c.values[$0] != nil } + c.values.keys.filter { !coreOrder.contains($0) }.sorted()
            if c.pain != nil { keys.append("pain") }
        }
        return keys.map { key in
            let value: String? = key == "pain"
                ? (c.pain == false ? "Nem" : c.painIntensity.map(String.init))
                : c.values[key].map(String.init)
            let chosen = key == "pain" ? (c.pain == true ? c.painRegions : []) : key == "craving" ? c.cravingKinds : []
            let labels = optionLabels(key)
            let detail = chosen.isEmpty ? nil : chosen.map { labels[$0] ?? $0 }.joined(separator: ", ")
            return CheckInDetailAnswer(label: itemLabels[key] ?? key, value: value, detail: detail)
        }
    }

    /// The Hungarian labels of an item's chips (pain regions, craving kinds).
    private static func optionLabels(_ key: String) -> [String: String] {
        guard let q = CheckInQuestions.question(for: key) else { return [:] }
        return Dictionary(uniqueKeysWithValues: q.options.map { ($0.id, $0.label) })
    }

    /// What the watch said at that check-in (any dot: its own snapshot); steps grouped like everywhere in Boop.
    static func figures(_ c: LedgerCheckIn) -> CheckInSnapshotFigures {
        guard let s = c.snapshot else { return CheckInSnapshotFigures() }
        return CheckInSnapshotFigures(hr: s.hrBpm, hrv: s.hrvMs, hrvUsual: s.hrvUsualMs, steps: s.steps.map(grouped),
                                      sleepMinutes: s.sleepMinutes)
    }

    /// The slot's moment name: "Reggel", "Délben", "Délután"; the evening slot "Este".
    static func slotName(_ slot: String) -> String {
        if let m = CheckInMoment.allCases.first(where: { $0.slotId == slot }) { return CheckinFlow.momentName(m) }
        return slot == "20:00" ? "Este" : slot
    }
}
