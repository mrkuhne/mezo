import Foundation

// The sleep page's charts as numbers (`mezo-r36n9.595`): pure, so a chart's scale is tested, not looked at.

/// The clock axis under one night: whole hours between lying down and getting up.
public struct NightAxis: Sendable, Equatable {
    public struct Tick: Sendable, Equatable {
        /// 0 = lying down, 1 = getting up.
        public let at: Double
        public let label: String
    }
    /// Whole hours far enough from both ends for the bed and wake times to stand there, at an even step that keeps them
    /// apart, and as near the middle as that step allows.
    public static func ticks(bedtime: String, minutes: Int, most: Int = 3) -> [Tick] {
        guard let start = clockMinutes(bedtime), minutes > 0 else { return [] }
        func at(_ h: Int) -> Double { Double(h - start) / Double(minutes) }
        let hours = stride(from: (start / 60 + 1) * 60, to: start + minutes, by: 60).filter { at($0) > 0.22 && at($0) < 0.78 }
        guard !hours.isEmpty else { return [] }
        var step = 1
        while Double(step * 60) / Double(minutes) < 0.2 || (hours.count + step - 1) / step > most { step += 1 }
        let sets = (0..<min(step, hours.count)).map { from in stride(from: from, to: hours.count, by: step).map { hours[$0] } }
        // the fullest set, then the one that stands most in the middle
        let best = sets.min { a, b in
            func off(_ s: [Int]) -> Double { abs(s.map(at).reduce(0, +) / Double(s.count) - 0.5) }
            return a.count != b.count ? a.count > b.count : off(a) < off(b)
        }
        return (best ?? []).map { Tick(at: at($0), label: String(format: "%02d:00", $0 / 60 % 24)) }
    }
}

/// The last nights by day, for a chart with one place for every day: a day without a night keeps its place, empty.
public struct NightDay: Sendable, Equatable, Identifiable {
    public let date: String
    public let night: Night?
    public var id: String { date }
    public init(date: String, night: Night?) { self.date = date; self.night = night }
}

public func nightDays(_ nights: [Night], endingOn day: String, count: Int) -> [NightDay] {
    let byDay = Dictionary(nights.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
    guard let end = nightDate(day) else { return [] }
    return (0..<count).reversed().compactMap { back in
        nightCalendar.date(byAdding: .day, value: -back, to: end).map { d in
            let key = nightKey(d)
            return NightDay(date: key, night: byDay[key])
        }
    }
}

/// Average minutes asleep over the days that have a night; nil under three nights, where an average says nothing.
public func averageSleep(_ days: [NightDay]) -> Int? {
    let known = days.compactMap { $0.night?.totalMin }
    guard known.count >= 3 else { return nil }
    return Int((Double(known.reduce(0, +)) / Double(known.count)).rounded())
}

/// Bed and wake times on one evening-to-morning scale: minutes after noon, so 23:00 and 00:40 stand 100 apart.
public struct NightRhythm: Sendable, Equatable {
    /// Whole hours (minutes after noon) at the top and the bottom of the chart.
    public let top: Int, bottom: Int
    /// Average time of lying down, `HH:mm`; nil under three nights.
    public let averageBed: String?

    public static func afterNoon(_ hhmm: String) -> Int? { clockMinutes(hhmm).map { ($0 - 720 + 1440) % 1440 } }

    /// Nil when no day has both times.
    public init?(_ days: [NightDay], target: String?) {
        let spans = days.compactMap { d -> (Int, Int)? in
            guard let b = d.night?.bedtime.flatMap(Self.afterNoon), let n = d.night?.spanMin else { return nil }
            return (b, b + n)
        }
        guard let first = (spans.map(\.0) + (target.flatMap(Self.afterNoon).map { [$0] } ?? [])).min(),
              let last = spans.map(\.1).max() else { return nil }
        top = first / 60 * 60
        bottom = (last + 59) / 60 * 60
        averageBed = spans.count >= 3 ? {
            let t = (spans.map(\.0).reduce(0, +) / spans.count + 720) % 1440
            return String(format: "%02d:%02d", t / 60, t % 60)
        }() : nil
    }

    /// Hour marks for the side of the chart, about four of them.
    public var marks: [(at: Double, label: String)] {
        let hours = (bottom - top) / 60
        guard hours > 0 else { return [] }
        let step = max(1, Int((Double(hours) / 4).rounded(.up)))
        return stride(from: 0, through: hours, by: step).map { h in
            (Double(h) / Double(hours), String(format: "%02d:00", (top / 60 + h + 12) % 24))
        }
    }

    public func fraction(_ afterNoon: Int) -> Double { Double(afterNoon - top) / Double(max(bottom - top, 1)) }
}

/// The night's pulse, one point for every five minutes of it.
public struct NightPulse: Sendable, Equatable {
    public struct Point: Sendable, Equatable {
        /// 0 = lying down, 1 = getting up.
        public let at: Double
        public let bpm: Double
        public init(at: Double, bpm: Double) { self.at = at; self.bpm = bpm }
    }
    public let points: [Point]
    public let average: Int
    public var lowest: Point? { points.min { $0.bpm < $1.bpm } }
    public var highest: Point? { points.max { $0.bpm < $1.bpm } }

    /// What the chart stands on: its lowest and highest value, and two to four round numbers between them.
    public struct Scale: Sendable, Equatable {
        public let low, high: Double
        public let ticks: [Int]
    }
    /// From the night's lowest to its highest; a flat night gets 12 beats with the line in the middle.
    public var scale: Scale {
        let lo = lowest?.bpm ?? 0, hi = highest?.bpm ?? 0, spare = max(0, 12 - (hi - lo)) / 2
        let low = lo - spare, high = hi + spare
        func round(_ step: Int) -> [Int] {
            let s = Double(step)
            return Array(stride(from: Int((low / s).rounded(.up)) * step, through: Int((high / s).rounded(.down)) * step, by: step))
        }
        return Scale(low: low, high: high, ticks: [5, 10, 20].lazy.map(round).first { $0.count <= 4 } ?? round(40))
    }

    /// Nil under an hour's worth of points: a few of them draw a curve that never was.
    public init?(_ points: [Point]) {
        guard points.count >= 12 else { return nil }
        self.points = points
        average = Int((points.map(\.bpm).reduce(0, +) / Double(points.count)).rounded())
    }

    /// The night's Health buckets on its own axis: their averages, and the one lowest and one highest reading of the night
    /// as points of their own, so the curve's two ends are what was measured.
    public init?(_ buckets: [HeartRateBucket], from: Date, to: Date) {
        let length = to.timeIntervalSince(from)
        guard length > 0 else { return nil }
        func at(_ b: HeartRateBucket, _ part: Double) -> Double {
            (b.start.timeIntervalSince(from) + b.end.timeIntervalSince(b.start) * part) / length
        }
        let inside = buckets.filter { (0...1).contains(at($0, 0.5)) }.sorted { $0.start < $1.start }
        guard let curve = NightPulse(inside.map { Point(at: at($0, 0.5), bpm: $0.avg) }),
              let least = inside.min(by: { $0.min < $1.min }), let most = inside.max(by: { $0.max < $1.max }) else { return nil }
        var all = curve.points
        if least.min < curve.lowest?.bpm ?? 0 { all.append(Point(at: max(at(least, 0.25), 0), bpm: least.min)) }
        if most.max > curve.highest?.bpm ?? 0 { all.append(Point(at: min(at(most, 0.75), 1), bpm: most.max)) }
        points = all.sorted { $0.at < $1.at }
        average = curve.average
    }
}

/// When the night began and ended on the phone's clock, each on its own day (the night of a clock change is an hour
/// longer or shorter than its two clock times say); nil without both times.
public func nightInterval(_ night: Night, calendar: Calendar) -> DateInterval? {
    guard let bed = night.bedtime.flatMap(clockMinutes), let wake = night.wakeup.flatMap(clockMinutes), bed != wake else { return nil }
    let p = night.date.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    var greg = Calendar(identifier: .gregorian)
    greg.timeZone = calendar.timeZone
    func at(_ day: Int, _ minutes: Int) -> Date? {
        greg.date(from: DateComponents(year: p[0], month: p[1], day: day, hour: minutes / 60, minute: minutes % 60))
    }
    guard let start = at(bed > wake ? p[2] - 1 : p[2], bed), let end = at(p[2], wake), start < end else { return nil }
    return DateInterval(start: start, end: end)
}

private let nightCalendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return c
}()
private func nightDate(_ day: String) -> Date? {
    let p = day.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return nightCalendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
}
private func nightKey(_ d: Date) -> String {
    let c = nightCalendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}
