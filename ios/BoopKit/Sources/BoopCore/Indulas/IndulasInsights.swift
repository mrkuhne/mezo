import Foundation

// „Ezt már látom rólad" — the findings of the first run (Átépítés 30, `mezo-r36n9.421.18`, spec
// 2026-12-19-atlas-indulas §7). Pure: the nights and day rows read back from Apple Health for the import window go in,
// at most three findings come out, as numbers; the app turns them into sentences and drawings. No network, no AI,
// nothing stored. Every kind has a floor below which it is not shown, so no sentence is said without its own data.
// Wording is the app's business, but the numbers only ever say that things go together, never that one causes the other.

/// One main sleep, keyed by the day it ended.
public struct IndulasNight: Equatable, Sendable {
    public let day: String          // "yyyy-MM-dd"
    public let minutes: Int         // asleep
    public let bedMinute: Int       // minutes after local midnight, 0..<1440
    public init(day: String, minutes: Int, bedMinute: Int) { self.day = day; self.minutes = minutes; self.bedMinute = bedMinute }
}

/// One calendar day: steps, resting pulse, and whether a workout was logged.
public struct IndulasDayRow: Equatable, Sendable {
    public let day: String
    public let steps: Int?
    public let restingHr: Int?
    public let trained: Bool
    public init(day: String, steps: Int?, restingHr: Int?, trained: Bool) {
        self.day = day; self.steps = steps; self.restingHr = restingHr; self.trained = trained
    }
}

public enum IndulasFinding: Equatable, Sendable {
    case weekdayWeekend(weekdayMin: Int, weekendMin: Int, nights: Int)
    case shortSleepSteps(limitMin: Int, shortSteps: Int, otherSteps: Int, shortNights: Int, otherNights: Int)
    case afterTraining(afterMin: Int, otherMin: Int, workouts: Int)
    case bedtimeSpread(spreadMin: Int, usualMinute: Int, nights: Int)
    case restingPulse(from: Int, to: Int, series: [Double?], days: Int)
    case activeWeekday(weekday: Int, steps: Int, mean: Int)        // weekday 1 = Monday … 7 = Sunday
    case averages(sleepMin: Int, steps: Int, nights: Int, days: Int)

    /// Sleep set against movement: the „it all goes together" kinds, shown first.
    var crossArea: Bool {
        switch self { case .shortSleepSteps, .afterTraining: true; default: false }
    }

    /// The relative size of the difference, for the order among kinds of the same rank.
    var score: Double {
        switch self {
        case let .weekdayWeekend(a, b, _): Double(abs(b - a)) / Double(max(a, 1))
        case let .shortSleepSteps(_, s, o, _, _): Double(o - s) / Double(max(o, 1))
        case let .afterTraining(a, o, _): Double(abs(a - o)) / Double(max(o, 1))
        case let .bedtimeSpread(s, _, _): Double(s) / 480          // a spread of eight hours counts as 100 %
        case let .restingPulse(f, t, _, _): Double(abs(t - f)) / Double(max(f, 1))
        case let .activeWeekday(_, s, m): Double(s - m) / Double(max(m, 1))
        case .averages: 0
        }
    }
}

/// The ordered findings for the first run's „Ezt már látom rólad" page: at most three; plain averages only when nothing
/// else passes its floor; empty under seven nights or seven days of steps.
public func indulasFindings(nights: [IndulasNight], days: [IndulasDayRow], calendar: Calendar) -> [IndulasFinding] {
    let found = [weekdayWeekend(nights, calendar), shortSleepSteps(nights, days), afterTraining(nights, days, calendar),
                 bedtimeSpread(nights), restingPulse(days, calendar), activeWeekday(days, calendar)].compactMap { $0 }
    if !found.isEmpty { return indulasRank(found) }
    return averages(nights, days).map { [$0] } ?? []
}

/// Cross-area kinds first, then by the relative size of the difference; at most three.
public func indulasRank(_ findings: [IndulasFinding]) -> [IndulasFinding] {
    Array(findings.enumerated().sorted { a, b in
        if a.element.crossArea != b.element.crossArea { return a.element.crossArea }
        if a.element.score != b.element.score { return a.element.score > b.element.score }
        return a.offset < b.offset
    }.map(\.element).prefix(3))
}

// MARK: - The kinds

private func mean(_ xs: [Int]) -> Double { xs.isEmpty ? 0 : Double(xs.reduce(0, +)) / Double(xs.count) }
private func roundedMean(_ xs: [Int]) -> Int { Int(mean(xs).rounded()) }

private func date(_ day: String, _ calendar: Calendar) -> Date? {
    let p = day.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
}

/// 1 = Monday … 7 = Sunday, whatever the calendar's first weekday.
private func isoWeekday(_ day: String, _ calendar: Calendar) -> Int? {
    date(day, calendar).map { (calendar.component(.weekday, from: $0) + 5) % 7 + 1 }
}

private func weekdayWeekend(_ nights: [IndulasNight], _ calendar: Calendar) -> IndulasFinding? {
    var weekday: [Int] = [], weekend: [Int] = []
    for n in nights {
        guard let w = isoWeekday(n.day, calendar) else { continue }
        if w >= 6 { weekend.append(n.minutes) } else { weekday.append(n.minutes) }
    }
    guard weekday.count >= 10, weekend.count >= 4 else { return nil }
    let a = roundedMean(weekday), b = roundedMean(weekend)
    guard abs(b - a) >= 20 else { return nil }
    return .weekdayWeekend(weekdayMin: a, weekendMin: b, nights: weekday.count + weekend.count)
}

/// The day a night ended on is the day after it: its steps are the „next day" ones.
private func shortSleepSteps(_ nights: [IndulasNight], _ days: [IndulasDayRow]) -> IndulasFinding? {
    let steps = Dictionary(days.compactMap { d in d.steps.map { (d.day, $0) } }, uniquingKeysWith: { a, _ in a })
    let pairs = nights.compactMap { n in steps[n.day].map { (n.minutes, $0) } }
    for limit in [360, 390, 420] {
        let short = pairs.filter { $0.0 < limit }.map(\.1), other = pairs.filter { $0.0 >= limit }.map(\.1)
        guard short.count >= 8, other.count >= 8 else { continue }
        let s = roundedMean(short), o = roundedMean(other)
        guard o > 0, Double(o - s) / Double(o) >= 0.1 - 1e-9 else { return nil }
        return .shortSleepSteps(limitMin: limit, shortSteps: s, otherSteps: o, shortNights: short.count, otherNights: other.count)
    }
    return nil
}

private func afterTraining(_ nights: [IndulasNight], _ days: [IndulasDayRow], _ calendar: Calendar) -> IndulasFinding? {
    let trained = Set(days.filter(\.trained).map(\.day))
    var after: [Int] = [], other: [Int] = []
    for n in nights {
        guard let d = date(n.day, calendar), let before = calendar.date(byAdding: .day, value: -1, to: d) else { continue }
        let c = calendar.dateComponents([.year, .month, .day], from: before)
        let key = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        if trained.contains(key) { after.append(n.minutes) } else { other.append(n.minutes) }
    }
    guard after.count >= 6, other.count >= 6 else { return nil }
    let a = roundedMean(after), o = roundedMean(other)
    guard abs(a - o) >= 15 else { return nil }
    return .afterTraining(afterMin: a, otherMin: o, workouts: after.count)
}

/// On a circular clock: 23:50 and 00:20 are 30 minutes apart. The spread is the span holding the middle 80 %.
private func bedtimeSpread(_ nights: [IndulasNight]) -> IndulasFinding? {
    guard nights.count >= 14 else { return nil }
    let angles = nights.map { Double($0.bedMinute) / 1440 * 2 * .pi }
    let x = angles.map(cos).reduce(0, +), y = angles.map(sin).reduce(0, +)
    // no usual time when the bedtimes do not gather round one (two clusters, shift work): the mean would be a time
    // never used
    guard (x * x + y * y).squareRoot() / Double(nights.count) >= 0.5 else { return nil }
    var centre = atan2(y, x) / (2 * .pi) * 1440
    if centre < 0 { centre += 1440 }
    let offsets = nights.map { n -> Double in
        var d = Double(n.bedMinute) - centre
        if d > 720 { d -= 1440 } else if d <= -720 { d += 1440 }
        return d
    }.sorted()
    let last = Double(offsets.count - 1)
    let spread = offsets[Int((last * 0.9).rounded())] - offsets[Int((last * 0.1).rounded())]
    guard spread <= 240 else { return nil }   // over four hours there is no „usual" bedtime to name
    let usual = (Int((centre / 10).rounded()) * 10) % 1440
    return .bedtimeSpread(spreadMin: Int(spread.rounded()), usualMinute: usual, nights: nights.count)
}

private func restingPulse(_ days: [IndulasDayRow], _ calendar: Calendar) -> IndulasFinding? {
    let all = days.compactMap { d in date(d.day, calendar).map { (d, $0) } }.sorted { $0.1 < $1.1 }
    let read = all.compactMap { p in p.0.restingHr.map { ($0, p.1) } }
    guard let first = read.first?.1, let lastDay = read.last?.1 else { return nil }
    let middle = first.addingTimeInterval(lastDay.timeIntervalSince(first) / 2)
    let early = read.filter { $0.1 <= middle }.map(\.0), late = read.filter { $0.1 > middle }.map(\.0)
    guard early.count >= 10, late.count >= 10 else { return nil }
    let from = roundedMean(early), to = roundedMean(late)
    guard abs(to - from) >= 2 else { return nil }
    let start = all[0].1
    var buckets = Array(repeating: [Int](), count: 15)
    for (d, at) in all {
        guard let hr = d.restingHr else { continue }
        let i = (calendar.dateComponents([.day], from: start, to: at).day ?? 0) / 4
        if i < 15 { buckets[i].append(hr) }
    }
    return .restingPulse(from: from, to: to, series: buckets.map { $0.isEmpty ? nil : mean($0) }, days: all.count)
}

private func activeWeekday(_ days: [IndulasDayRow], _ calendar: Calendar) -> IndulasFinding? {
    var by: [Int: [Int]] = [:]
    var every: [Int] = []
    for d in days {
        guard let s = d.steps, let w = isoWeekday(d.day, calendar) else { continue }
        by[w, default: []].append(s); every.append(s)
    }
    guard (1...7).allSatisfy({ (by[$0]?.count ?? 0) >= 4 }) else { return nil }
    let m = roundedMean(every)
    guard let top = (1...7).max(by: { mean(by[$0]!) < mean(by[$1]!) }) else { return nil }
    let s = roundedMean(by[top]!)
    guard m > 0, Double(s) >= Double(m) * 1.15 - 1e-9 else { return nil }
    return .activeWeekday(weekday: top, steps: s, mean: m)
}

private func averages(_ nights: [IndulasNight], _ days: [IndulasDayRow]) -> IndulasFinding? {
    let steps = days.compactMap(\.steps)
    guard nights.count >= 7, steps.count >= 7 else { return nil }
    return .averages(sleepMin: roundedMean(nights.map(\.minutes)), steps: roundedMean(steps), nights: nights.count, days: steps.count)
}
