import Foundation

// Pure builders behind the Testadatok és célok page (Boop, `mezo-r36n9.288.29`): what is missing, the three tempos, the
// goal draft, the words for the learned base, the day tiles and the gauge. No networking, no clock — dates are
// `YYYY-MM-DD` strings and `today` is passed in.

// MARK: - What is missing

public enum TDMissing: String, CaseIterable, Sendable {
    case sex, height, birthDate, activity, goal
}

/// What he still has to give. Body fat is optional and never missing. `sleep` is accepted for the page's call site but
/// the sleep goal never counts as missing: the server always answers with a default.
public func tdMissing(profile: TDProfile, hasGoal: Bool, sleep: TDSleepGoal?) -> [TDMissing] {
    var out: [TDMissing] = []
    if profile.sex == nil { out.append(.sex) }
    if profile.heightCm == nil { out.append(.height) }
    if profile.birthDate == nil { out.append(.birthDate) }
    if profile.activityLevel == nil { out.append(.activity) }
    if !hasGoal { out.append(.goal) }
    return out
}

// MARK: - Tempo and the goal draft

public enum TDTempo: CaseIterable, Hashable, Sendable {
    case kimelet, kozepes, gyors

    public var name: String {
        switch self {
        case .kimelet: "Kíméletes"
        case .kozepes: "Közepes"
        case .gyors: "Gyors"
        }
    }

    /// `ratePctPerWeek` of the body weight: cut 0.25 / 0.5 / 0.75, bulk 0.1 / 0.25 / 0.4; maintain has no pace.
    public func rate(trajectory: String) -> Double? {
        switch (trajectory, self) {
        case ("cut", .kimelet): 0.25
        case ("cut", .kozepes): 0.5
        case ("cut", .gyors): 0.75
        case ("bulk", .kimelet): 0.1
        case ("bulk", .kozepes): 0.25
        case ("bulk", .gyors): 0.4
        default: nil
        }
    }
}

/// The season draft with only his goal changed: trajectory, target weight, pace (`kgPerWeek` is dropped so the
/// percentage rules) and the sleep anchor. Everything else — gym days, sport, block, recipes, weeks — passes through.
/// No tempo on a cut / bulk means Közepes; no anchor keeps the old one.
public func tdGoalDraft(base: EvadDraft, trajectory: String, targetKg: Double?, tempo: TDTempo?,
                        anchor: EvadSleepAnchor?) -> EvadDraft {
    var d = base
    d.trajectory = trajectory
    d.kgPerWeek = nil
    if trajectory == "maintain" {
        d.targetWeightKg = nil
        d.ratePctPerWeek = nil
    } else {
        d.targetWeightKg = targetKg
        d.ratePctPerWeek = (tempo ?? .kozepes).rate(trajectory: trajectory)
    }
    if let anchor { d.sleepAnchor = anchor }
    return d
}

// MARK: - Words

public func tdStatusWord(_ status: String) -> String {
    switch status {
    case "learning": "Tanul"
    case "updated": "Frissült"
    case "stable": "Stabil"
    case "holding": "Kitart"
    default: status
    }
}

public func tdConfidenceWord(_ confidence: String) -> String {
    switch confidence {
    case "high": "Biztos"
    case "medium": "Közepesen biztos"
    case "low": "Még tanulok"
    default: confidence
    }
}

// MARK: - Dates

private enum TDDate {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    static func parse(_ s: String) -> Date? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// Whole days from `a` to `b` (b − a).
    static func days(from a: String, to b: String) -> Int? {
        guard let x = parse(a), let y = parse(b) else { return nil }
        return calendar.dateComponents([.day], from: x, to: y).day
    }

    /// 0 = Monday … 6 = Sunday.
    static func weekdayIndex(_ s: String) -> Int? {
        guard let d = parse(s) else { return nil }
        return (calendar.component(.weekday, from: d) + 5) % 7
    }
}

private let tdShortWeekdays = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
private let tdOnWeekdays = ["Hétfőn", "Kedden", "Szerdán", "Csütörtökön", "Pénteken", "Szombaton", "Vasárnap"]

// MARK: - Day tiles

public enum TDDayKind: Equatable, Sendable {
    case good, unlogged, suspicious, markedIncomplete, confirmedComplete
}

public struct TDDayTile: Equatable, Sendable, Identifiable {
    public let date: String
    /// `H` `K` `Sze` `Cs` `P` `Szo` `V`.
    public let weekday: String
    public let kcal: Int?
    public let kind: TDDayKind
    public let weighed: Bool
    /// A logged day before today and within the last 56 days — the only days the server lets him mark.
    public let markable: Bool
    public var id: String { date }
}

public func tdDayTiles(week: [TDIntakeDay], weighIns: Set<String>, today: String) -> [TDDayTile] {
    week.map { d in
        let kind: TDDayKind = switch d.status {
        case "usable": .good
        case "suspicious": .suspicious
        case "marked_incomplete": .markedIncomplete
        case "confirmed_complete": .confirmedComplete
        default: .unlogged
        }
        let ago = TDDate.days(from: d.date, to: today)
        let markable = kind != .unlogged && ago.map { $0 >= 1 && $0 <= 56 } == true
        let wd = TDDate.weekdayIndex(d.date).map { tdShortWeekdays[$0] } ?? ""
        return TDDayTile(date: d.date, weekday: wd, kcal: d.kcal, kind: kind, weighed: weighIns.contains(d.date),
                         markable: markable)
    }
}

// MARK: - Gauge

public enum TDGauge: Equatable, Sendable {
    /// A new learner: fewer than 10 usable days in 28, no week learned yet.
    case collecting(have: Int, need: Int)
    case weekly(goodDays: Int, needDays: Int, weighIns: Int, needWeighIns: Int)
}

/// The "how much is needed to learn" gauge. With no learned week yet it counts usable days toward 10; after that it is
/// the week's 4 good days and 2 weigh-ins (the card's own minimums and counts win when it is there).
public func tdGauge(week: TDWeek?, card: TDWeeklyCard?, usableLast28: Int) -> TDGauge {
    guard let week else { return .collecting(have: usableLast28, need: 10) }
    if let card {
        return .weekly(goodDays: card.usableDays, needDays: card.minUsableDays,
                       weighIns: card.weighInDays, needWeighIns: card.minWeighInDays)
    }
    return .weekly(goodDays: week.usableDays, needDays: 4, weighIns: week.weighInDays, needWeighIns: 2)
}

// MARK: - The Monday card

public func tdCardHeadline(_ card: TDWeeklyCard) -> String {
    switch card.status {
    case "holding":
        return "Múlt héten \(card.usableDays) jó nap volt — az alap kitart"
    case "updated":
        if card.stepKcal > 0 { return "Az alapod \(card.stepKcal) kcal-lal nőtt" }
        if card.stepKcal < 0 { return "Az alapod \(abs(card.stepKcal)) kcal-lal csökkent" }
        return "Az alapod nem változott: \(card.appliedBaseKcal) kcal"
    case "learning":
        return "Tanulom a szokásaidat — az alapod most \(card.appliedBaseKcal) kcal"
    default:
        return "Az alapod stabil: \(card.appliedBaseKcal) kcal"
    }
}

/// „Kedden szokatlanul keveset írtál fel. Hiányos volt?" for the first suspicious day left out; nil without one.
public func tdSuspiciousLine(_ card: TDWeeklyCard) -> String? {
    guard let d = card.excludedDays.first(where: { $0.reason == "suspicious" }),
          let i = TDDate.weekdayIndex(d.date) else { return nil }
    return "\(tdOnWeekdays[i]) szokatlanul keveset írtál fel. Hiányos volt?"
}

// MARK: - Date arithmetic

/// `date` moved by `n` days (`YYYY-MM-DD`), nil for an unreadable date.
public func tdAddDays(_ date: String, _ n: Int) -> String? {
    guard let d = TDDate.parse(date), let m = TDDate.calendar.date(byAdding: .day, value: n, to: d) else { return nil }
    let c = TDDate.calendar.dateComponents([.year, .month, .day], from: m)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}
