import Foundation
import Observation
import BoopCore

/// What the check-in summary shows (mezo-r36n9.340 spec §5.4, §5.7), worked out once from the saved check-in, the
/// day, the week before it and the server extras. The view only draws it.
@MainActor @Observable
final class CheckinSummaryModel {
    /// One row of *Amit most kiszámoltunk*.
    struct StatRow: Equatable, Identifiable {
        enum Tone: Equatable { case terheles, forma, item(String) }
        let id: String
        let title: String
        let value: String
        let note: String
        let tone: Tone
    }

    enum InfoCard: Equatable, Identifiable {
        case computed([StatRow])
        case learning(LearningCard)
        case suggestion(CheckinSuggestion)

        var id: String {
            switch self {
            case .computed: "computed"
            case .learning: "learning"
            case .suggestion: "suggestion"
            }
        }
    }

    let mood: CheckinMood
    let why: String
    /// Reggel · Délben · Délután · Este.
    let fourDone: [Bool]
    /// The check-in just saved completed the day's four.
    let celebrate: Bool
    /// "DÉLBEN · 12:40".
    let overline: String
    /// The chart pager's pages (`CheckinSeries.pagerOrder`).
    let series: [ItemSeries]
    private(set) var extras = SummaryExtras()
    /// Open capacity proposals of the week (from the capacity store), filtered for today by `suggestion`.
    var proposals: [KapacitasProposal] = []
    /// A readiness choice is on its way.
    private(set) var choosing = false

    @ObservationIgnored private let env: RitmusEnvironment
    @ObservationIgnored private let date: String
    @ObservationIgnored private let week: [String: [LedgerCheckIn]]
    private var stats: [StatRow]

    static let slots = ["06:30", "10:00", "14:00"]

    init(env: RitmusEnvironment, checkIn: LedgerCheckIn, date: String, brief: Brief?) {
        self.env = env
        self.date = date
        let day = env.ledger.ledger(for: date)
        let week = env.weekCheckIns(endingBefore: date)
        var averages: [String: Double] = [:]
        for key in checkIn.values.keys { averages[key] = CheckinSeries.weekAverage(key, week: week) }
        let painIntensity = checkIn.pain == true ? checkIn.painIntensity : nil
        mood = CheckinMood.pick(values: checkIn.values, painIntensity: painIntensity, slot: checkIn.slot)
        why = CheckinMood.why(mood: mood, values: checkIn.values, painIntensity: painIntensity,
                              painRegions: checkIn.painRegions, cravingKinds: checkIn.cravingKinds, weekAverage: averages)
        let done = Self.slots.map { slot in day.checkIns.contains { $0.slot == slot } }
            + [day.close != nil || day.checkIns.contains { $0.slot == "20:00" }]
        fourDone = done
        let before = day.checkIns.filter { $0.id != checkIn.id }
        let doneBefore = Self.slots.map { slot in before.contains { $0.slot == slot } } + [done[3]]
        celebrate = done.allSatisfy { $0 } && !doneBefore.allSatisfy { $0 }
        let name = CheckinDone.slotName(checkIn.slot).uppercased()
        overline = "\(name) · \(CheckinFlow.clock(checkIn.capturedAt, env.calendar))"
        series = CheckinSeries.pagerOrder.map {
            CheckinSeries.build(key: $0, today: day.checkIns, week: week, calendar: env.calendar)
        }
        let all = week.merging([date: day.checkIns]) { a, _ in a }
        self.week = all
        stats = Self.stats(brief: brief?.date == date ? brief : nil, week: all)
    }

    /// The brief re-read after this check-in reached the server: the score now holds the answers (`mezo-r36n9.288.21`).
    func briefChanged(_ brief: Brief?) {
        guard let brief, brief.date == date else { return }
        stats = Self.stats(brief: brief, week: week)
    }

    /// The pager's cards; an empty one drops out (none left → no pager).
    var infoCards: [InfoCard] {
        var cards: [InfoCard] = []
        if !stats.isEmpty { cards.append(.computed(stats)) }
        if let l = CheckinInsights.learning(from: extras.patterns) { cards.append(.learning(l)) }
        if let s = CheckinInsights.suggestion(readiness: extras.readiness, proposals: proposals, today: date) {
            cards.append(.suggestion(s))
        }
        return cards
    }

    func load() async { extras = await env.summaryExtras(date: date) }

    /// *Kérem* / *Marad* on „Könnyebb edzés ma": the training's own day choice.
    func choose(lighter: Bool) async {
        guard !choosing else { return }
        choosing = true
        defer { choosing = false }
        if let r = await env.chooseReadiness(lighter ? "LIGHTEN" : "KEEP", date: date) { extras.readiness = r }
    }

    // MARK: - Amit most kiszámoltunk

    private static let itemTitles: [String: String] = [
        "energy": "Energia", "mood": "Hangulat", "stress": "Feszültség", "body": "Fizikai fáradtság",
        "mental": "Fejtisztaság", "motivation": "Motiváció", "hunger": "Éhség", "craving": "Sóvárgás",
        "digestion": "Emésztés", "connection": "Kapcsolódás",
    ]

    /// Only real figures: today's load band from the brief, the Regeneráció score with what the morning check-in did to it, the item that moved most this week.
    static func stats(brief: Brief?, week: [String: [LedgerCheckIn]]) -> [StatRow] {
        var rows: [StatRow] = []
        if let t = brief?.terheles, let lo = t.targetMin, let hi = t.targetMax {
            rows.append(StatRow(id: "terheles", title: "Mai terhelés-keret", value: "\(lo)–\(hi)",
                                note: t.score.map { "eddig \($0)" } ?? "ma még nincs terhelés", tone: .terheles))
        }
        if let m = brief?.metric(.forma), let score = m.score {
            let points = brief?.regeneracio?.contributors.first { $0.key == "checkin" }?.points
            let moved = points.map { p in
                p == 0 ? "A reggeli válaszaid nem mozdították"
                    : "A reggeli válaszaid \(abs(p)) ponttal vitték \(p > 0 ? "feljebb" : "lejjebb")"
            }
            rows.append(StatRow(id: "forma", title: "Regeneráció", value: "\(score)", note: moved ?? m.caption ?? m.headline, tone: .forma))
        }
        if let moved = CheckinInsights.mostMoved(week: week) {
            let latest = week.keys.sorted().last.flatMap { d in week[d]?.compactMap { $0.values[moved.key] }.last }
            rows.append(StatRow(id: "moved", title: itemTitles[moved.key] ?? moved.key, value: latest.map(String.init) ?? "",
                                note: moved.sentence, tone: .item(moved.key)))
        }
        return rows
    }
}
