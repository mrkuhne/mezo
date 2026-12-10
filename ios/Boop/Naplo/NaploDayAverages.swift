import Foundation
import BoopCore

/// „A napod átlaga" (owner spike round 3, decision #222): per answer, the day's average over its check-ins, each of the
/// four moments' own value, and the average of the previous seven days to compare with.
struct NaploDayAverage: Equatable, Identifiable {
    let id: String              // the answer's key: energy, mood, stress, body
    let title: String
    let higherIsWorse: Bool
    /// Reggel, Délben, Délután, Este — the newest answer in that moment's slot, nil when not given.
    let moments: [Int?]
    let day: Double?
    let week: Double?

    /// The comparison line, or nil when either side is missing: „magasabb a heti 5,8‑es átlagodnál".
    var versusWeek: (text: String, good: Bool)? {
        guard let day, let week else { return nil }
        let diff = day - week
        let good = higherIsWorse ? diff <= 0 : diff >= 0
        let w = naploOneDecimal(week)
        if abs(diff) < 0.3 { return ("mint a heti \(w)\u{2011}es átlagod", true) }
        return ("\(diff > 0 ? "magasabb" : "alacsonyabb") a heti \(w)\u{2011}es átlagodnál", good)
    }
}

enum NaploDayAverages {
    static let slots = ["06:30", "10:00", "14:00", "20:00"]
    static let answers: [(key: String, title: String, worse: Bool)] = [
        ("energy", "Energia", false), ("mood", "Hangulat", false), ("stress", "Feszültség", true), ("body", "Test", false),
    ]

    /// The day's averages; answers with no value today are left out. `previous` holds the seven days before it.
    static func build(day: [LedgerCheckIn], previous: [[LedgerCheckIn]]) -> [NaploDayAverage] {
        answers.compactMap { a in
            let moments = slots.map { slot in
                day.filter { $0.slot == slot }.max { $0.capturedAt < $1.capturedAt }?.values[a.key]
            }
            let todays = day.compactMap { $0.values[a.key] }
            guard !todays.isEmpty else { return nil }
            let weeks = previous.flatMap { $0 }.compactMap { $0.values[a.key] }
            return NaploDayAverage(id: a.key, title: a.title, higherIsWorse: a.worse, moments: moments,
                                   day: mean(todays), week: weeks.isEmpty ? nil : mean(weeks))
        }
    }

    private static func mean(_ v: [Int]) -> Double { Double(v.reduce(0, +)) / Double(v.count) }
}

/// „6,5" — one decimal, Hungarian comma.
func naploOneDecimal(_ v: Double) -> String {
    let f = NumberFormatter()
    f.locale = Locale(identifier: "hu_HU"); f.minimumFractionDigits = 1; f.maximumFractionDigits = 1
    return f.string(from: NSNumber(value: v)) ?? String(v)
}

extension NaploDayAverages {
    /// The seven `yyyy-MM-dd` days before `day` (UTC calendar, so no daylight-saving edge).
    static func previousDays(_ day: String) -> [String] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return [] }
        return (1...7).compactMap { n in
            cal.date(byAdding: .day, value: -n, to: d).map {
                let c = cal.dateComponents([.year, .month, .day], from: $0)
                return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            }
        }
    }
}
