import Foundation
import BoopAPI

/// One night ready to send, with the asleep intervals of the winning session (for the sleeping heart
/// rate, which needs a Health statistics query and so is filled in by `HealthSync`).
public struct NightDraft: Sendable {
    public var night: Components.Schemas.SleepNightIn
    public let asleep: [DateInterval]
}

/// Apple Health sleep samples → one night per wake day (Boop S2 mezo-r36n9.2, B1 mezo-r36n9.11).
///
/// - Samples of each source are split into sessions where asleep samples are > 90 min apart.
/// - A session that began at 10:00 or later and ended on the same day is a daytime sleep, not a night
///   (owner, 2027-01-02, mezo-r36n9.618): `buildDaytimeSleeps` keeps those apart.
/// - Several apps writing the same sleep: the best source wins — Apple Watch (Apple's own bundle on a Watch) → ring
///   apps (Oura, Ultrahuman, RingConn) → Sleep Cycle → any other app; between equals the one with the most staged
///   minutes (deep + REM + core), then the longest.
/// - Several sleeps that ended on the same day: the longest is the night, whichever app saw it. A doze the Watch saw at
///   nine does not push out the night of the ring.
/// - `externalId` is per night (`hk-night-<wake day>`) so a re-sync or a source change never
///   duplicates a night on the server; `sourceApp` names the winning source.
public func buildNightDrafts(_ samples: [SleepSample], calendar: Calendar) -> [NightDraft] {
    let best = nights(among: sessions(bySource: samples), calendar)
    return best.keys.sorted().map { day in
        let s = best[day]!
        return NightDraft(night: s.night(day: day, calendar: calendar), asleep: s.asleepIntervals)
    }
}

/// The sleeps that are no night, oldest first. Two apps writing the same one count once, by the nights' own order of
/// sources; a few minutes of dozing and a piece of a night another app split are left out.
public func buildDaytimeSleeps(_ samples: [SleepSample], calendar: Calendar) -> [Components.Schemas.DaytimeSleepIn] {
    let all = sessions(bySource: samples)
    let nights = nights(among: all, calendar).values
    let daytime = all.filter { s in
        s.isDaytime(calendar) && s.asleep >= shortestDaytimeSleepMin && !nights.contains(where: s.overlaps)
    }
    return eachOnce(daytime).sorted { $0.bed < $1.bed }.map { s in
        .init(date: dayString(s.bed, calendar), start: hhmm(s.bed, calendar), end: hhmm(s.wake, calendar),
              asleepMin: s.asleep, sourceApp: s.app)
    }
}

/// The night of every wake day.
private func nights(among all: [SleepSession], _ calendar: Calendar) -> [String: SleepSession] {
    Dictionary(grouping: all.filter { !$0.isDaytime(calendar) }, by: { dayString($0.wake, calendar) })
        .compactMapValues { eachOnce($0).max { $0.asleep < $1.asleep } }
}

/// Of the sessions that overlap (the same sleep, seen by several apps) only the best one.
private func eachOnce(_ sessions: [SleepSession]) -> [SleepSession] {
    var kept: [SleepSession] = []
    for s in sessions.sorted(by: { $0.beats($1) || (!$1.beats($0) && $0.bed < $1.bed) })
    where !kept.contains(where: s.overlaps) { kept.append(s) }
    return kept
}

/// The nights without the sleeping heart rate (see `buildNightDrafts`).
public func buildNights(_ samples: [SleepSample], calendar: Calendar) -> [Components.Schemas.SleepNightIn] {
    buildNightDrafts(samples, calendar: calendar).map(\.night)
}

/// Source priority of one sample (lower wins): 0 Apple Watch, 1 ring app, 2 Sleep Cycle, 3 anything else.
func sourceRank(_ s: SleepSample) -> Int {
    let bundle = s.bundle.lowercased(), name = s.source.lowercased(), device = (s.device ?? "").lowercased()
    if bundle.hasPrefix("com.apple.health") && device.contains("watch") { return 0 }
    if ["oura", "ultrahuman", "ringconn"].contains(where: { bundle.contains($0) || name.contains($0) }) { return 1 }
    if bundle.contains("sleepcycle") || name.contains("sleep cycle") || name.contains("sleepcycle") { return 2 }
    return 3
}

private let shortestDaytimeSleepMin = 15
private let asleepStages: Set<SleepSample.Stage> = [.core, .deep, .rem, .asleepUnspecified]

private struct SleepSession {
    let samples: [SleepSample]          // every sample of the source inside [bed, wake]
    let bed: Date
    let wake: Date

    /// Seconds per stage, every moment counted once. A ring app writes a night again before it takes its first version
    /// back; summing both made a night nearly twice as long (mezo-r36n9.574). Where versions differ, sleep wins over
    /// awake and the more specific stage over the plain one.
    let seconds: [SleepSample.Stage: Double]

    init(samples: [SleepSample], bed: Date, wake: Date) {
        self.samples = samples
        self.bed = bed
        self.wake = wake
        var free = [DateInterval(start: bed, end: max(bed, wake))]
        var seconds: [SleepSample.Stage: Double] = [:]
        for stage in [SleepSample.Stage.deep, .rem, .core, .asleepUnspecified, .awake] {
            for sample in samples where sample.stage == stage {
                var left: [DateInterval] = []
                for gap in free {
                    let from = max(gap.start, sample.start), to = min(gap.end, sample.end)
                    guard from < to else { left.append(gap); continue }
                    seconds[stage, default: 0] += to.timeIntervalSince(from)
                    if gap.start < from { left.append(DateInterval(start: gap.start, end: from)) }
                    if to < gap.end { left.append(DateInterval(start: to, end: gap.end)) }
                }
                free = left
            }
        }
        self.seconds = seconds
    }

    func minutes(_ stages: Set<SleepSample.Stage>) -> Int {
        Int((stages.reduce(0.0) { $0 + (seconds[$1] ?? 0) } / 60).rounded())
    }
    var staged: Int { minutes([.deep, .rem, .core]) }
    var asleep: Int { minutes(asleepStages) }
    /// The best (lowest) source rank among the session's samples.
    var rank: Int { samples.map(sourceRank).min() ?? 3 }
    func beats(_ other: SleepSession) -> Bool {
        if rank != other.rank { return rank < other.rank }
        return staged != other.staged ? staged > other.staged : asleep > other.asleep
    }

    /// The server's `DaytimeSleepService` has the same rule. A sleep begun before 10:00 is the end of a night.
    func isDaytime(_ calendar: Calendar) -> Bool {
        calendar.component(.hour, from: bed) >= 10 && calendar.isDate(bed, inSameDayAs: wake)
    }
    func overlaps(_ other: SleepSession) -> Bool { bed < other.wake && other.bed < wake }
    var app: String? { samples.first.map { String($0.source.prefix(80)) } }

    /// The asleep stretches inside [bed, wake], overlaps merged (the sleeping-HR query covers these).
    var asleepIntervals: [DateInterval] {
        let parts = samples.filter { asleepStages.contains($0.stage) }.map(clipped)
            .filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        var out: [DateInterval] = []
        for p in parts {
            if let last = out.last, p.start <= last.end {
                out[out.count - 1] = DateInterval(start: last.start, end: max(last.end, p.end))
            } else {
                out.append(p)
            }
        }
        return out
    }

    private func clipped(_ s: SleepSample) -> DateInterval {
        let a = max(s.start, bed), b = min(s.end, wake)
        return DateInterval(start: a, end: max(a, b))
    }

    func night(day: String, calendar: Calendar) -> Components.Schemas.SleepNightIn {
        let inBed = samples.filter { $0.stage == .inBed }
        let inBedMin: Int? = inBed.isEmpty ? nil : Int((min(inBed.map(\.start).min()!, bed)
            .distance(to: max(inBed.map(\.end).max()!, wake)) / 60).rounded())
        return .init(
            externalId: "hk-night-\(day)", date: day,
            bedtime: hhmm(bed, calendar), wakeup: hhmm(wake, calendar),
            durationH: (Double(asleep) / 60 * 100).rounded() / 100,
            inBedMin: inBedMin, awakeMin: minutes([.awake]),
            lightMin: minutes([.core, .asleepUnspecified]), remMin: minutes([.rem]), deepMin: minutes([.deep]),
            hypnogram: hypnogram(), sourceApp: app)
    }

    /// One letter per bucket from bedtime: the stage covering most of the bucket (D deep, R REM,
    /// L core/unspecified, A awake or nothing recorded). At most 200 letters (contract limit).
    private func hypnogram() -> Components.Schemas.Hypnogram? {
        let total = bed.distance(to: wake) / 60
        guard total >= 5 else { return nil }
        var bucket = 5
        while total / Double(bucket) > 200 { bucket += 5 }
        let count = Int((total / Double(bucket)).rounded(.up))
        var letters = ""
        for i in 0..<count {
            let a = bed.addingTimeInterval(Double(i * bucket) * 60)
            let b = min(wake, a.addingTimeInterval(Double(bucket) * 60))
            var cover: [Character: Double] = [:]
            for s in samples {
                let overlap = min(s.end, b).timeIntervalSince(max(s.start, a))
                guard overlap > 0, let ch = letter(s.stage) else { continue }
                cover[ch, default: 0] += overlap
            }
            letters.append(cover.max { $0.value < $1.value }?.key ?? "A")
        }
        return .init(bucketMin: bucket, stages: letters)
    }

    private func letter(_ s: SleepSample.Stage) -> Character? {
        switch s { case .deep: "D"; case .rem: "R"; case .core, .asleepUnspecified: "L"; case .awake: "A"; case .inBed: nil }
    }
}

private func sessions(bySource samples: [SleepSample]) -> [SleepSession] {
    Dictionary(grouping: samples, by: \.source).values.flatMap(sessions(of:))
}

private func sessions(of list: [SleepSample]) -> [SleepSession] {
    let asleep = list.filter { asleepStages.contains($0.stage) }.sorted { $0.start < $1.start }
    var groups: [[SleepSample]] = []
    for s in asleep {
        if let last = groups.last?.map(\.end).max(), s.start.timeIntervalSince(last) <= 90 * 60 {
            groups[groups.count - 1].append(s)
        } else {
            groups.append([s])
        }
    }
    return groups.map { g in
        let bed = g.map(\.start).min()!, wake = g.map(\.end).max()!
        let inside = list.filter { $0.end > bed && $0.start < wake }
        return SleepSession(samples: inside, bed: bed, wake: wake)
    }
}

func dayString(_ d: Date, _ calendar: Calendar) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
}

private func hhmm(_ d: Date, _ calendar: Calendar) -> String {
    let c = calendar.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour!, c.minute!)
}
