import Foundation

/// The measured values the new Ma page, the score pages and (S5) the Test tab read against **your own** normal
/// (spec §6 "baseline-relative semantic colour", `mezo-r36n9.288.3`). Computed on the phone from Apple Health's daily
/// rows — no server call, works offline.
public enum VitalKind: String, CaseIterable, Sendable {
    case restingHr, hrv, respRate, spo2, wristTemp, steps, activeKcal

    public var polarity: Polarity {
        switch self {
        case .restingHr, .respRate: .higherWorse
        case .hrv, .spo2, .steps, .activeKcal: .higherBetter
        case .wristTemp: .neutral
        }
    }

    /// Overnight values belong to the night: before the watch has written today's, last night's row counts.
    var overnight: Bool { self == .hrv || self == .respRate || self == .spo2 || self == .wristTemp || self == .restingHr }

    /// The five the Egészségfigyelő watches.
    public static let watched: [VitalKind] = [.restingHr, .hrv, .respRate, .spo2, .wristTemp]

    func value(_ d: DayTotals) -> Double? {
        switch self {
        case .restingHr: d.restingHr.map(Double.init)
        case .hrv: d.hrvMs
        case .respRate: d.respRate
        case .spo2: d.spo2Pct
        case .wristTemp: d.wristTempC
        case .steps: d.steps.map(Double.init)
        case .activeKcal: d.activeKcal.map(Double.init)
        }
    }
}

public enum Polarity: Sendable { case higherBetter, higherWorse, neutral }

public enum VitalStatus: Sendable, Equatable { case inRange, better, worse, calibrating, missing }

public struct VitalReading: Sendable, Equatable {
    public struct Calibrating: Sendable, Equatable {
        public let have: Int; public let need: Int
        public init(have: Int, need: Int) { self.have = have; self.need = need }
    }

    public let kind: VitalKind
    /// Today's value (overnight values: last night's when today has none yet); nil = missing, never 0.
    public let today: Double?
    /// The window's days, oldest first, gaps nil.
    public let series: [Double?]
    /// Your usual range: the 20th–80th percentile of the earlier days; nil while calibrating.
    public let normal: ClosedRange<Double>?
    public let calibrating: Calibrating?
    /// The median of the earlier days (your typical value); nil while calibrating. Wrist temperature is shown against it.
    public let baseline: Double?
    /// The pulse is the night's (a ring writes no resting pulse, `mezo-r36n9.529`): every value here is, never mixed.
    public let night: Bool

    public init(kind: VitalKind, today: Double?, series: [Double?], normal: ClosedRange<Double>?, calibrating: Calibrating?,
                baseline: Double? = nil, night: Bool = false) {
        self.kind = kind; self.today = today; self.series = series; self.normal = normal; self.calibrating = calibrating
        self.baseline = baseline; self.night = night
    }

    public var name: String { BodyItem.vital(kind).name(night: night) }

    /// Today's value minus your typical one (wrist temperature: „+0,3 °C"); nil when either is missing.
    public var deviation: Double? {
        guard let today, let baseline else { return nil }
        return today - baseline
    }

    public var status: VitalStatus {
        guard normal != nil || calibrating == nil else { return .calibrating }
        guard let today else { return .missing }
        guard let normal else { return .calibrating }
        if normal.contains(today) { return .inRange }
        let above = today > normal.upperBound
        switch kind.polarity {
        case .higherBetter: return above ? .better : .worse
        case .higherWorse: return above ? .worse : .better
        case .neutral: return .worse
        }
    }
}

/// Days needed before a usual range is drawn.
public let vitalsDaysNeeded = 7

/// Linear-interpolated percentile of sorted values (p in 0…1).
public func percentile(_ sorted: [Double], _ p: Double) -> Double {
    guard sorted.count > 1 else { return sorted.first ?? 0 }
    let pos = p * Double(sorted.count - 1)
    let lo = Int(pos.rounded(.down)), hi = Int(pos.rounded(.up))
    return sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - Double(lo))
}

/// Every vital's reading from Health's daily rows (any order); `today` is the local day string (yyyy-MM-dd). Only the
/// last `window` days count (the owner's call 2026-12-07: your usual range is the last 30 days).
/// `nightPulses`: wake day → the night's pulse; it stands in for the resting pulse by the server's rule (`PulseBasis`).
public func vitalReadings(_ days: [DayTotals], nightPulses: [String: Int] = [:], today: String, window: Int = 30) -> [VitalKind: VitalReading] {
    let first = vitalsDayNumber(today).map { vitalsDay($0 - (window - 1)) } ?? ""
    var rows = days
    let known = Set(days.map(\.date))
    rows += nightPulses.keys.filter { !known.contains($0) }.map { DayTotals(date: $0) }   // a night with nothing else that day
    let sorted = rows.filter { $0.date <= today && $0.date >= first }.sorted { $0.date < $1.date }
    let lastResting = sorted.last { $0.restingHr != nil }?.date, lastNight = sorted.last { nightPulses[$0.date] != nil }?.date
    let night = lastNight.map { $0 > lastResting ?? "" } ?? false
    var out: [VitalKind: VitalReading] = [:]
    for kind in VitalKind.allCases {
        let byNight = night && kind == .restingHr
        let series = sorted.map { byNight ? nightPulses[$0.date].map(Double.init) : kind.value($0) }
        // which index holds "today's" value
        var idx: Int? = nil
        if let last = sorted.indices.last, sorted[last].date == today, series[last] != nil {
            idx = last
        } else if kind.overnight, let last = sorted.indices.last {
            // last night's row: today without a value yet, or the newest row is yesterday's
            let candidate = sorted[last].date == today ? last - 1 : last
            if candidate >= 0, series[candidate] != nil, isYesterday(sorted[candidate].date, of: today) { idx = candidate }
        }
        let earlierEnd = idx ?? (sorted.last?.date == today ? sorted.count - 1 : sorted.count)
        let earlier = series.prefix(max(earlierEnd, 0)).compactMap { $0 }.sorted()
        let normal: ClosedRange<Double>? = earlier.count >= vitalsDaysNeeded
            ? percentile(earlier, 0.2)...percentile(earlier, 0.8) : nil
        let calibrating = normal == nil ? VitalReading.Calibrating(have: earlier.count, need: vitalsDaysNeeded) : nil
        out[kind] = VitalReading(kind: kind, today: idx.flatMap { series[$0] }, series: series, normal: normal,
                                 calibrating: calibrating, baseline: normal == nil ? nil : percentile(earlier, 0.5), night: byNight)
    }
    return out
}

private func isYesterday(_ day: String, of today: String) -> Bool {
    let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: day), let t = f.date(from: today) else { return false }
    return t.timeIntervalSince(d) == 86_400
}
