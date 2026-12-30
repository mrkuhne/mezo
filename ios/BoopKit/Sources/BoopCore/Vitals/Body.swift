import Foundation

// The Test tab's readings (spec §5.7, `mezo-r36n9.288.7`): measurements taken now and then (body composition,
// VO₂max), the length of the nights, the weight against the season's course, and the one summary both the Test tab
// and Ma's Egészségfigyelő show. All pure; a missing value is nil, never 0.

// MARK: - Days as numbers

/// Days since 1970-01-01 of a `yyyy-MM-dd` string (calendar arithmetic without time zones).
public func vitalsDayNumber(_ day: String) -> Int? {
    let p = day.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    var c = DateComponents(); c.year = p[0]; c.month = p[1]; c.day = p[2]
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
    guard let d = cal.date(from: c) else { return nil }
    return Int((d.timeIntervalSince1970 / 86_400).rounded(.down))
}

/// The `yyyy-MM-dd` string of a day number.
public func vitalsDay(_ number: Int) -> String {
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
    let c = cal.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(number) * 86_400))
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

// MARK: - Measurements taken now and then

/// Values measured irregularly: the scale's body fat and lean mass, the watch's VO₂max estimate.
public enum SparseKind: String, CaseIterable, Sendable {
    case bodyFat, leanMass, vo2max

    public var polarity: Polarity {
        switch self {
        case .bodyFat: .higherWorse
        case .leanMass, .vo2max: .higherBetter
        }
    }
    /// After this many days the last value is old: shown grey with its age, not counted in the summary.
    public var staleAfterDays: Int { self == .vo2max ? 21 : 7 }
    /// How far back the card looks.
    public static let windowDays = 90
    /// Measurements needed before a usual range is drawn.
    public static let needed = 5
}

public struct BodyMeasurement: Sendable, Equatable {
    public let date: String
    public let value: Double
    public init(date: String, value: Double) { self.date = date; self.value = value }
}

public struct SparseReading: Sendable, Equatable {
    public let kind: SparseKind
    public let latest: Double?
    /// Days since the latest measurement.
    public let ageDays: Int?
    /// One value per measured day in the window, oldest first.
    public let series: [Double]
    public let normal: ClosedRange<Double>?
    public let calibrating: VitalReading.Calibrating?

    public init(kind: SparseKind, latest: Double?, ageDays: Int?, series: [Double], normal: ClosedRange<Double>?,
                calibrating: VitalReading.Calibrating?) {
        self.kind = kind; self.latest = latest; self.ageDays = ageDays; self.series = series; self.normal = normal
        self.calibrating = calibrating
    }

    /// Measured recently enough to count.
    public var fresh: Bool { (ageDays ?? .max) <= kind.staleAfterDays }

    public var status: VitalStatus {
        guard let latest else { return .missing }
        guard let normal else { return .calibrating }
        if normal.contains(latest) { return .inRange }
        let above = latest > normal.upperBound
        return (kind.polarity == .higherBetter) == above ? .better : .worse
    }
}

/// The reading of one sparse value: same-day measurements averaged, only the last 90 days, the usual range from the
/// measurements before the latest (20th–80th percentile, from five of them).
public func sparseReading(_ kind: SparseKind, _ measurements: [BodyMeasurement], today: String) -> SparseReading {
    guard let todayNo = vitalsDayNumber(today) else {
        return SparseReading(kind: kind, latest: nil, ageDays: nil, series: [], normal: nil, calibrating: nil)
    }
    let byDay = Dictionary(grouping: measurements.filter {
        guard let n = vitalsDayNumber($0.date) else { return false }
        return n <= todayNo && n > todayNo - SparseKind.windowDays
    }, by: \.date)
    let days = byDay.keys.sorted()
    let series = days.map { d in byDay[d]!.map(\.value).reduce(0, +) / Double(byDay[d]!.count) }
    let earlier = series.dropLast().sorted()
    let normal: ClosedRange<Double>? = earlier.count >= SparseKind.needed
        ? percentile(earlier, 0.2)...percentile(earlier, 0.8) : nil
    return SparseReading(kind: kind, latest: series.last,
                         ageDays: days.last.flatMap(vitalsDayNumber).map { todayNo - $0 },
                         series: series, normal: normal,
                         calibrating: normal == nil && !series.isEmpty ? .init(have: earlier.count, need: SparseKind.needed) : nil)
}

/// VO₂max measurements out of Health's daily rows.
public func vo2Measurements(_ days: [DayTotals]) -> [BodyMeasurement] {
    days.compactMap { d in d.vo2max.map { BodyMeasurement(date: d.date, value: $0) } }.sorted { $0.date < $1.date }
}

// MARK: - Sleep length

/// One night's asleep minutes, keyed by the wake day.
public struct NightMinutes: Sendable, Equatable {
    public let date: String
    public let minutes: Int
    public init(date: String, minutes: Int) { self.date = date; self.minutes = minutes }
}

public enum SleepStatus: Sendable, Equatable { case inRange, shorter, longer, calibrating, missing }

public struct SleepReading: Sendable, Equatable {
    /// Last night's asleep minutes; nil = no night yet.
    public let lastNight: Int?
    /// The last 14 nights (minutes), oldest first, nil gaps; the last slot is last night.
    public let nights: [Double?]
    public let normal: ClosedRange<Double>?
    public let calibrating: VitalReading.Calibrating?

    public init(lastNight: Int?, nights: [Double?], normal: ClosedRange<Double>?, calibrating: VitalReading.Calibrating?) {
        self.lastNight = lastNight; self.nights = nights; self.normal = normal; self.calibrating = calibrating
    }

    public var status: SleepStatus {
        guard let lastNight else { return .missing }
        guard let normal else { return .calibrating }
        let v = Double(lastNight)
        if normal.contains(v) { return .inRange }
        return v < normal.lowerBound ? .shorter : .longer
    }
}

/// Health's nights (any order) → the sleep reading. The server's last night (the brief's, which includes a night
/// logged by hand) replaces Health's for today. The usual range comes from the 30 nights before last night.
public func sleepReading(nights: [NightMinutes], serverLastNight: Int?, today: String, shown: Int = 14) -> SleepReading {
    guard let todayNo = vitalsDayNumber(today) else { return SleepReading(lastNight: nil, nights: [], normal: nil, calibrating: nil) }
    var byDay: [Int: Int] = [:]
    for n in nights { if let d = vitalsDayNumber(n.date), d <= todayNo, d > todayNo - 31, n.minutes > 0 { byDay[d] = n.minutes } }
    if let serverLastNight, serverLastNight > 0 { byDay[todayNo] = serverLastNight }
    let last = byDay[todayNo]
    let earlier = byDay.filter { $0.key < todayNo }.map { Double($0.value) }.sorted()
    let normal: ClosedRange<Double>? = earlier.count >= vitalsDaysNeeded ? percentile(earlier, 0.2)...percentile(earlier, 0.8) : nil
    let shownNights: [Double?] = ((todayNo - shown + 1)...todayNo).map { byDay[$0].map(Double.init) }
    return SleepReading(lastNight: last, nights: shownNights, normal: normal,
                        calibrating: normal == nil ? .init(have: earlier.count, need: vitalsDaysNeeded) : nil)
}

// MARK: - Weight

public enum WeightVerdict: Sendable, Equatable { case better, worse, neutral }

/// The weekly pace against the season's course (owner 2026-12-07): toward the goal is better, away is worse; a
/// pace under 0.05 kg a week, holding, or no season stays neutral.
public func weightVerdict(course: SulyCourse, kgPerWeek: Double?) -> WeightVerdict {
    guard let r = kgPerWeek, abs(r) >= 0.05 else { return .neutral }
    switch course {
    case .cut: return r < 0 ? .better : .worse
    case .bulk: return r > 0 ? .better : .worse
    case .maintain: return .neutral
    }
}

public struct WeightReading: Sendable, Equatable {
    public let trendKg: Double?
    public let kgPerWeek: Double?
    public let verdict: WeightVerdict
    public let course: SulyCourse
    public let hasSeason: Bool
    public let targetKg: Double?
    /// The trend of the last 30 days, oldest first.
    public let series: [Double]
    public let lastWeighInDaysAgo: Int?
    /// What the scale said on the latest weigh-in day (that day's mean) — not the trend.
    public let latestKg: Double?

    public init(trendKg: Double?, kgPerWeek: Double?, verdict: WeightVerdict, course: SulyCourse, hasSeason: Bool,
                targetKg: Double?, series: [Double], lastWeighInDaysAgo: Int?, latestKg: Double? = nil) {
        self.trendKg = trendKg; self.kgPerWeek = kgPerWeek; self.verdict = verdict; self.course = course
        self.hasSeason = hasSeason; self.targetKg = targetKg; self.series = series; self.lastWeighInDaysAgo = lastWeighInDaysAgo
        self.latestKg = latestKg
    }
}

public func weightReading(_ snapshot: SulySnapshot?, today: String) -> WeightReading {
    let season = snapshot?.season
    let course = SulyCourse(trajectory: season?.head.trajectory)
    let trend = snapshot?.trend
    let rate = trend.flatMap { $0.last4wRateKgPerWeek ?? $0.weeklyRateKgPerWeek }
    let todayNo = vitalsDayNumber(today) ?? 0
    let series = (trend?.ewmaSeries ?? []).filter { (vitalsDayNumber($0.date) ?? .min) > todayNo - 30 }
        .sorted { $0.date < $1.date }.map(\.trendKg)
    let lastLog = snapshot?.logs.compactMap { vitalsDayNumber($0.date) }.max()
    let lastDayKgs = lastLog.map { day in (snapshot?.logs ?? []).filter { vitalsDayNumber($0.date) == day }.map(\.kg) } ?? []
    let latestKg = lastDayKgs.isEmpty ? nil : lastDayKgs.reduce(0, +) / Double(lastDayKgs.count)
    return WeightReading(trendKg: trend?.latestTrendKg ?? season?.weight.trendKg, kgPerWeek: rate,
                         verdict: weightVerdict(course: course, kgPerWeek: rate), course: course, hasSeason: season != nil,
                         targetKg: season?.weight.targetKg, series: series, lastWeighInDaysAgo: lastLog.map { todayNo - $0 }, latestKg: latestKg)
}

// MARK: - The summary (Test hero and Ma's Egészségfigyelő)

public enum BodyItem: Sendable, Equatable, Hashable {
    case vital(VitalKind), sleep, sparse(SparseKind)

    public var name: String {
        switch self {
        case .vital(let k):
            switch k {
            case .restingHr: "Nyugalmi pulzus"
            case .hrv: "HRV"
            case .respRate: "Légzésszám"
            case .spo2: "Véroxigén"
            case .wristTemp: "Csuklóhőmérséklet"
            case .steps: "Lépés"
            case .activeKcal: "Aktív energia"
            }
        case .sleep: "Alvás"
        case .sparse(let k):
            switch k {
            case .bodyFat: "Testzsír"
            case .leanMass: "Izomtömeg"
            case .vo2max: "VO₂max"
            }
        }
    }

    /// `night`: the pulse is the night's (`VitalReading.night`).
    func name(night: Bool) -> String { night && self == .vital(.restingHr) ? "Éjszakai pulzus" : name }
}

public enum BodyDirection: Sendable, Equatable {
    case higher, lower, shorter
    var word: String { switch self { case .higher: "magasabb"; case .lower: "alacsonyabb"; case .shorter: "rövidebb" } }
}

public struct BodyFlag: Sendable, Equatable {
    public let item: BodyItem
    public let direction: BodyDirection
    private let night: Bool
    public init(item: BodyItem, direction: BodyDirection, night: Bool = false) { self.item = item; self.direction = direction; self.night = night }
    public var name: String { item.name(night: night) }
}

public struct BodySummary: Sendable, Equatable {
    /// Values with a fresh verdict today.
    public let checked: Int
    /// …of which in your usual range or better.
    public let normal: Int
    /// The ones off in the worse direction, in display order.
    public let off: [BodyFlag]
    /// Two or more of the strain signals together, each far outside the usual range (resting HR up, HRV down,
    /// breathing up, wrist temperature off).
    public let meaningful: Bool
}

/// Every fresh verdict: the five overnight values, last night's length, the sparse values measured recently. nil when
/// none could be judged (no Health, still learning, nothing today).
public func bodySummary(vitals: [VitalKind: VitalReading], sleep: SleepReading?, sparse: [SparseKind: SparseReading]) -> BodySummary? {
    var checked = 0, normal = 0, strain = 0
    var off: [BodyFlag] = []
    func dir(_ v: Double?, _ n: ClosedRange<Double>?) -> BodyDirection { (v ?? 0) > (n?.upperBound ?? .infinity) ? .higher : .lower }
    for k in VitalKind.watched {
        guard let r = vitals[k] else { continue }
        switch r.status {
        case .inRange, .better: checked += 1; normal += 1
        case .worse:
            checked += 1
            let d = dir(r.today, r.normal)
            off.append(BodyFlag(item: .vital(k), direction: d, night: r.night))
            if strainSignal(k, d), clearlyOff(r.today, r.normal) { strain += 1 }
        case .calibrating, .missing: break
        }
    }
    if let sleep {
        switch sleep.status {
        case .inRange, .longer: checked += 1; normal += 1
        case .shorter: checked += 1; off.append(BodyFlag(item: .sleep, direction: .shorter))
        case .calibrating, .missing: break
        }
    }
    for k in SparseKind.allCases {
        guard let r = sparse[k], r.fresh else { continue }
        switch r.status {
        case .inRange, .better: checked += 1; normal += 1
        case .worse: checked += 1; off.append(BodyFlag(item: .sparse(k), direction: dir(r.latest, r.normal)))
        case .calibrating, .missing: break
        }
    }
    guard checked > 0 else { return nil }
    return BodySummary(checked: checked, normal: normal, off: off, meaningful: strain >= 2)
}

/// The strain directions: resting HR up, HRV down, breathing up, wrist temperature either way.
private func strainSignal(_ k: VitalKind, _ d: BodyDirection) -> Bool {
    switch (k, d) {
    case (.restingHr, .higher), (.hrv, .lower), (.respRate, .higher), (.wristTemp, _): true
    default: false
    }
}

/// Far outside the usual range: at least half the band's width past its edge. A 20th–80th band alone is left by a
/// one-sided value on one ordinary day in five, so the "fatigue / illness" sentence would show about one day in four;
/// this margin (≈ the 5th/95th percentile of a normal spread) keeps it for real outliers.
private func clearlyOff(_ v: Double?, _ n: ClosedRange<Double>?) -> Bool {
    guard let v, let n else { return false }
    let margin = (n.upperBound - n.lowerBound) / 2
    return v > n.upperBound + margin || v < n.lowerBound - margin
}

/// The summary's words: a headline naming what is off (or that all is normal), and one quiet sentence.
public func bodySummaryText(_ s: BodySummary) -> (headline: String, sentence: String) {
    guard !s.off.isEmpty else {
        return ("Minden a megszokott tartományban", "\(s.normal) mért érték, mind a saját szokásos sávodban.")
    }
    let names = s.off.prefix(3).map { "\($0.name) \($0.direction.word)" }
    let more = s.off.count > 3 ? " és még \(s.off.count - 3)" : ""
    let headline = names.joined(separator: ", ") + more + " a szokásosnál"
    let sentence = s.meaningful
        ? "Ez gyakran fáradtság, kevés alvás vagy készülő betegség jele. Pihenj többet, és figyeld a következő napokat."
        : "\(s.normal) / \(s.checked) érték a saját szokásos sávodban."
    return (headline, sentence)
}
