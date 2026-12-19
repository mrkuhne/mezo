import Foundation

/// The factor page's day strip as data, shared by the old chart (`KVFactorWeekChart`) and the Porcelán strip
/// (`PEtelFactorStrip`, `mezo-r36n9.421.17`): one column per loaded day with its weekday letter, its date number and
/// the factor's points that day (nil = no data), the strip's title, its average and what it says to VoiceOver.
enum KVFactorWeek {
    struct Day: Identifiable, Equatable {
        let id: String
        let label: String
        let number: String
        let value: KVFactor?
    }

    private static let names = ["V", "H", "K", "Sze", "Cs", "P", "Szo"]

    static func rows(days: [String], week: [String: [KVFactor]], key: String) -> [Day] {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        return days.map { d in
            let date = f.date(from: d) ?? Date()
            let hit = week[d]?.first { $0.key == key }
            return Day(id: d, label: names[cal.component(.weekday, from: date) - 1], number: String(cal.component(.day, from: date)),
                       value: (hit?.hasData ?? false) ? hit : nil)
        }
    }

    /// The day's points, signed and rounded; a dash without data.
    static func text(_ v: KVFactor?) -> String {
        guard let v else { return "–" }
        let p = v.points.rounded()
        return p > 0 ? "+\(Int(p))" : (p < 0 ? "−\(Int(abs(p)))" : "0")
    }

    /// The mean of the days that have data; nil when none has.
    static func average(_ visible: [Day]) -> Double? {
        let known = visible.compactMap(\.value)
        return known.isEmpty ? nil : known.map(\.points).reduce(0, +) / Double(known.count)
    }

    static func averageText(_ avg: Double) -> String {
        "átlag \(avg > 0 ? "+" : avg < 0 ? "−" : "")\(String(format: "%.1f", abs(avg)).replacingOccurrences(of: ".", with: ","))"
    }

    /// „Az elmúlt 7 nap" at the newest week, otherwise the dates the clear seven span.
    static func rangeTitle(_ v: [Day], newest: String?) -> String {
        guard let first = v.first, let last = v.last else { return "Az elmúlt 7 nap" }
        if last.id == newest { return "Az elmúlt 7 nap" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let m = DateFormatter(); m.locale = Locale(identifier: "hu_HU"); m.dateFormat = "MMM d."
        guard let a = f.date(from: first.id), let b = f.date(from: last.id) else { return "Az elmúlt 7 nap" }
        return "\(m.string(from: a)) – \(m.string(from: b))"
    }

    static func spoken(_ visible: [Day], title: String) -> String {
        title + ": " + visible.map { "\($0.label) \($0.number): \($0.value == nil ? "nincs adat" : text($0.value) + " pont")" }
            .joined(separator: ", ")
    }
}
