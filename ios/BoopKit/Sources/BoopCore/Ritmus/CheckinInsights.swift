import Foundation

/// A live Boop hypothesis as the summary needs it (`GET /api/companion/pattern`, `PatternResponse`).
public struct PatternLite: Codable, Equatable, Sendable {
    public struct TestPlan: Codable, Equatable, Sendable {
        public let seriesA: String
        public let seriesB: String
        public let minN: Int
        public init(seriesA: String, seriesB: String, minN: Int) { self.seriesA = seriesA; self.seriesB = seriesB; self.minN = minN }
    }

    public let id: String
    public let title: String
    public let status: String
    public let evidenceHits: Int
    public let evidenceMisses: Int
    public let testPlan: TestPlan?

    public init(id: String, title: String, status: String, evidenceHits: Int, evidenceMisses: Int, testPlan: TestPlan?) {
        self.id = id; self.title = title; self.status = status
        self.evidenceHits = evidenceHits; self.evidenceMisses = evidenceMisses; self.testPlan = testPlan
    }
}

/// Today's training readiness (`GET /api/train/readiness/today`).
public struct ReadinessLite: Codable, Equatable, Sendable {
    public struct Reason: Codable, Equatable, Sendable {
        public let item: String
        public let value: Int
        public init(item: String, value: Int) { self.item = item; self.value = value }
    }

    public let suggest: Bool
    /// OFFER | LIGHTENED | KEPT | NONE
    public let state: String
    public let reasons: [Reason]
    public init(suggest: Bool, state: String, reasons: [Reason]) { self.suggest = suggest; self.state = state; self.reasons = reasons }
}

/// *Boop tanul rólad*: progress toward a finding.
public struct LearningCard: Equatable, Sendable {
    public let title: String
    public let done: Int
    public let needed: Int
    public var ready: Bool { done >= needed }
}

/// *Javaslat*: one open proposal relevant today.
public enum CheckinSuggestion: Equatable, Sendable {
    /// Training readiness offers a lighter session; the reasons are the morning answers behind it.
    case lighten([ReadinessLite.Reason])
    case capacity(KapacitasProposal)
}

/// The summary's info pager cards (mezo-r36n9.340 spec §5.4): only real figures, never a made-up finding.
public enum CheckinInsights {
    private static let labels: [String: String] = [
        "energy": "energiád", "mood": "hangulatod", "stress": "feszültséged", "body": "fizikai fáradtságod",
        "mental": "fejtisztaságod", "motivation": "motivációd", "hunger": "éhséged", "craving": "sóvárgásod",
        "digestion": "emésztésed", "connection": "kapcsolódásod", "rested": "kipihentséged", "soreness": "izomlázad",
    ]

    /// The item that moved the same way on the most days in a row up to the latest (≥ 3 days with an answer, ≥ 2 moves
    /// in a row), e.g. „A feszültséged 3 napja csökken". Association language only. `week` by date (`yyyy-MM-dd`), the
    /// latest days last when sorted.
    public static func mostMoved(week: [String: [LedgerCheckIn]]) -> (key: String, sentence: String)? {
        let dates = week.keys.sorted()
        var best: (key: String, run: Int, up: Bool)?
        for key in CheckinSeries.pagerOrder + ["digestion", "connection"] {
            let daily: [Double] = dates.compactMap { d in
                let vs = (week[d] ?? []).compactMap { CheckinSeries.value(key, $0) }
                return vs.isEmpty ? nil : Double(vs.reduce(0, +)) / Double(vs.count)
            }
            guard daily.count >= CheckinSeries.weekMinDays else { continue }
            var run = 0
            var up: Bool?
            for i in stride(from: daily.count - 1, to: 0, by: -1) {
                let d = daily[i] - daily[i - 1]
                guard d != 0, up == nil || up == (d > 0) else { break }
                up = d > 0
                run += 1
            }
            if let up, run >= 2, run > (best?.run ?? 0) { best = (key, run, up) }
        }
        guard let best, let label = labels[best.key] else { return nil }
        return (best.key, "A \(label) \(best.run + 1) napja \(best.up ? "nő" : "csökken").")
    }

    /// The live hypothesis that reads a check-in series and is closest to its gate (not yet reached); titles that are
    /// not Hungarian are skipped.
    public static func learning(from patterns: [PatternLite]) -> LearningCard? {
        patterns.compactMap { p -> LearningCard? in
            guard ["proposed", "monitoring"].contains(p.status), let plan = p.testPlan, plan.minN > 0,
                  plan.seriesA.hasPrefix("checkin-") || plan.seriesB.hasPrefix("checkin-"), isHungarian(p.title)
            else { return nil }
            let done = min(p.evidenceHits + p.evidenceMisses, plan.minN)
            guard done < plan.minN else { return nil }
            return LearningCard(title: p.title, done: done, needed: plan.minN)
        }
        .max { Double($0.done) / Double($0.needed) < Double($1.done) / Double($1.needed) }
    }

    /// Readiness first (an open offer, not yet chosen), else the first open capacity proposal for `today`.
    public static func suggestion(readiness: ReadinessLite?, proposals: [KapacitasProposal], today: String) -> CheckinSuggestion? {
        if let r = readiness, r.suggest, r.state == "OFFER" { return .lighten(r.reasons) }
        if let p = proposals.first(where: { $0.status == "open" && $0.day == today }) { return .capacity(p) }
        return nil
    }

    static func isHungarian(_ s: String) -> Bool {
        let accents = CharacterSet(charactersIn: "áéíóöőúüűÁÉÍÓÖŐÚÜŰ")
        if s.unicodeScalars.contains(where: accents.contains) { return true }
        let words = Set(s.lowercased().split { !$0.isLetter }.map(String.init))
        return !words.isDisjoint(with: ["az", "van", "ha", "nem", "mint", "nap", "napon", "egy", "vagy"])
    }
}
