import Foundation

/// How good a day's meal split is (spec §5.7): protein in at least three feedings, three hours between meals, a meal
/// 1–3 h before and within 2 h after training, the last one at least two hours before bed.
public struct MealVerdict: Equatable, Sendable {
    public enum Level: Equatable, Sendable { case optimal, acceptable, poor }
    public let level: Level
    public let reason: String

    public var label: String {
        switch level { case .optimal: "Optimális"; case .acceptable: "Elfogadható"; case .poor: "Nem ideális" }
    }

    /// - Parameters: every time is minutes after midnight; `sessions` are (start, end).
    public static func rate(meals: [Int], wake: Int, bed: Int, sessions: [(Int, Int)]) -> MealVerdict {
        let m = meals.sorted()
        let bedtime = bed < wake ? bed + 1440 : bed
        if m.count < 3 {
            return MealVerdict(level: .poor, reason: "Két étkezésbe nehéz elosztani a fehérjét: az izom legalább három adagból épít jól.")
        }
        var reasons: [String] = []
        if let last = m.last, bedtime - last < 120 {
            reasons.append("Az utolsó étkezés két órán belül van a lefekvéshez; a teli gyomor rontja az alvást.")
        }
        if zip(m, m.dropFirst()).contains(where: { $1 - $0 < 180 }) {
            reasons.append("Két étkezés között kevesebb mint 3 óra van; így az egyik adag fehérje kevésbé hasznosul.")
        }
        for (start, end) in sessions {
            if !m.contains(where: { (start - 180...start - 60).contains($0) }) {
                reasons.append("Edzés előtt 1–3 órával nincs étkezés, így üresebben edzel.")
            }
            if !m.contains(where: { (end...end + 120).contains($0) }) {
                reasons.append("Edzés után két órán belül nincs étkezés; ott hasznosul a legjobban a fehérje és a szénhidrát.")
            }
        }
        guard let first = reasons.first else {
            return MealVerdict(level: .optimal, reason: "A fehérje jól oszlik el, és az edzésed köré is jut étel.")
        }
        return MealVerdict(level: reasons.count >= 3 ? .poor : .acceptable, reason: first)
    }

    /// The best split for that many meals: breakfast soon after waking, a meal 1,5 h before and 45 min after each
    /// session, the rest spread into the longest gaps.
    public static func best(count: Int, wake: Int, bed: Int, sessions: [(Int, Int)]) -> [Int] {
        let bedtime = bed < wake ? bed + 1440 : bed
        let latest = bedtime - 150
        var m = [wake + 30]
        for (start, end) in sessions.sorted(by: { $0.0 < $1.0 }) {
            for t in [start - 90, min(end + 45, latest)] where m.allSatisfy({ abs($0 - t) >= 180 }) && t > wake + 30 { m.append(t) }
        }
        if sessions.isEmpty || latest - (m.max() ?? 0) >= 360 { m.append(latest) }
        m.sort()
        while m.count > max(count, 1) {
            let gaps = (1..<m.count).map { ($0, m[$0] - m[$0 - 1]) }
            guard let drop = gaps.min(by: { $0.1 < $1.1 })?.0 else { break }
            m.remove(at: drop)
        }
        while m.count < count {
            let gaps = (1..<m.count).map { ($0, m[$0] - m[$0 - 1]) }
            guard let widest = gaps.max(by: { $0.1 < $1.1 }) else { m.append(min(m[0] + 300, latest)); continue }
            m.insert((m[widest.0 - 1] + widest.1 / 2) / 15 * 15, at: widest.0)
        }
        return m
    }
}

/// How a day's supplement amount splits into doses and which meal slots they sit on (ruling R5).
public enum SupplementDosing {
    /// Equal doses, none above `cap` grams: 20 g at a 5 g cap is 4 × 5 g.
    public static func doses(gramsPerDay: Double, cap: Double) -> [Double] {
        guard gramsPerDay > 0, cap > 0 else { return [] }
        let n = Int((gramsPerDay / cap).rounded(.up))
        return Array(repeating: gramsPerDay / Double(n), count: n)
    }

    /// The supplement stack's slot keys for that many doses, spread over the day's meals.
    public static func slots(count: Int, meals: Int) -> [String] {
        let day = meals >= 4 ? ["breakfast", "lunch", "post_workout", "dinner", "evening", "bedtime"]
                             : ["breakfast", "lunch", "dinner", "evening", "bedtime"]
        switch count {
        case ...0: return []
        case 1: return ["breakfast"]
        case 2: return ["breakfast", "dinner"]
        default: return Array(day.prefix(count))
        }
    }
}
