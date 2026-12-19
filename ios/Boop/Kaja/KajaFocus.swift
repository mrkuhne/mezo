import Foundation

/// **„Csak ami számít"** on the Porcelán Étel page (owner, 2026-12-19; row 12, `mezo-r36n9.421.17`): of the goals
/// only what asks for attention, of the factors the two that gave the most and the two that took the most. The whole
/// lists stay on their own pages. Pure, so the page and its tests share one rule.
enum KajaFocus {
    // MARK: Goals

    struct Goals: Equatable {
        /// What asks for attention, the most urgent first, at most the card's limit.
        let shown: [KVGoal]
        /// How many more ask for attention than the card shows.
        let hidden: Int
        /// How many goals with data are fine.
        let fine: Int
        /// Every goal the day has data for.
        let total: Int

        /// The card's closing line: what it does not show. nil when everything is on the card.
        var foot: String? {
            if total == 0 { return "Ehhez a naphoz még nincs adat" }
            if shown.isEmpty { return "Mind \(KajaFocus.article(fine)) \(fine) cél rendben" }
            if hidden > 0 { return "Még \(hidden) cél figyelmet kér" + (fine > 0 ? " · \(fine) rendben" : "") }
            return fine > 0 ? "A többi \(fine) cél rendben" : nil
        }
    }

    /// „a" or „az" before a number read aloud: „az" before egy, öt, ötven, ötszáz, ezer („az 5 cél", „a 6 cél").
    static func article(_ n: Int) -> String {
        let digits = String(abs(n))
        if digits.first == "5" { return "az" }
        if digits.first == "1", digits.count == 1 || digits.count == 4 { return "az" }
        return "a"
    }

    /// How much of a target the day should have by now: nothing before 07:00, all of it from 21:00, and all of it
    /// on a past day.
    static func dayShare(isToday: Bool, nowHour: Double?) -> Double {
        guard isToday, let nowHour else { return 1 }
        return min(max((nowHour - 7) / 14, 0), 1)
    }

    /// A limit he ran past always asks for attention; a target does when it stands under three quarters of what the
    /// day should have by now (never in the first quarter of the day). Limits first (the furthest past leads), then the targets (the furthest behind leads).
    static func goals(_ goals: [KVGoal], isToday: Bool, nowHour: Double?, limit: Int = 3) -> Goals {
        let known = goals.filter { $0.value != nil && $0.goal > 0 }
        func part(_ g: KVGoal) -> Double { (g.value ?? 0) / g.goal }
        // the first quarter of the day (until 10:30) asks for nothing: a morning is never „behind"
        let share = dayShare(isToday: isToday, nowHour: nowHour)
        let need = share < 0.25 ? 0 : 0.75 * share
        let over = known.filter { $0.kind == .limit && part($0) > 1 }.sorted { part($0) > part($1) }
        let behind = known.filter { $0.kind == .target && part($0) < need }.sorted { part($0) < part($1) }
        let asking = over + behind
        return Goals(shown: Array(asking.prefix(limit)), hidden: max(asking.count - limit, 0),
                     fine: known.count - asking.count, total: known.count)
    }

    // MARK: Factors

    struct Factors: Equatable {
        let gave: [KVFactor]
        let took: [KVFactor]
    }

    /// The factors that gave the most points and the ones that took the most, `each` of both at most. A factor with
    /// no data or no points is in neither.
    static func factors(_ all: [KVFactor], each: Int = 2) -> Factors {
        let known = all.filter(\.hasData)
        return Factors(gave: Array(known.filter { $0.points > 0 }.sorted { $0.points > $1.points }.prefix(each)),
                       took: Array(known.filter { $0.points < 0 }.sorted { $0.points < $1.points }.prefix(each)))
    }
}
