import Foundation

/// One minute of Apple Health: steps, the pulse if there was a reading, active energy.
public struct MovementMinute: Equatable, Sendable {
    public var start: Date
    public var steps: Double
    public var hr: Double?
    public var kcal: Double
    public init(start: Date, steps: Double, hr: Double?, kcal: Double) {
        self.start = start; self.steps = steps; self.hr = hr; self.kcal = kcal
    }
}

/// The rule behind „Mozgást észleltem" (`mezo-r36n9.547`, spec §2). Pure: the same input always gives the same question.
/// It would rather miss a movement than ask about one that was not there.
public enum MovementDetector {
    static let minMinutes = 10
    static let raisedPercent = 40
    static let bridge: TimeInterval = 3 * 60
    static let settle: TimeInterval = 20 * 60
    /// Slower than this is pottering about, not a walk.
    static let minSteps = 40.0
    static let runSteps = 140.0
    /// A ring reads the pulse about every five minutes: a reading stands for the minutes this near to it.
    static let pulseReach: TimeInterval = 5 * 60

    // Raised pulse alone (skiing, cycling, rowing: hardly a step). Replayed on six real days, 2026-12-30: 11 of 13 long
    // workouts found, no question without a workout (`mezo-r36n9.587`).
    static let slot: TimeInterval = 5 * 60
    static let pulseMinutes = 20
    static let pulseBridge: TimeInterval = 10 * 60
    /// No calm reading after it for this long: the ring was off or out of reach, it is taken as over.
    static let pulseWait: TimeInterval = 2 * 3600

    /// What makes a pulse „raised" for him.
    public struct Body: Equatable, Sendable {
        public var age: Int?
        public var restingHr: Int?
        public init(age: Int?, restingHr: Int?) { self.age = age; self.restingHr = restingHr }

        /// `pulses`: the week's resting pulses, or the night ones for a ring; their median counts.
        public init(birthDate: String?, pulses: [Int?], on now: Date, calendar: Calendar) {
            let p = (birthDate ?? "").prefix(10).split(separator: "-").compactMap { Int($0) }
            if p.count == 3 {
                let t = calendar.dateComponents([.year, .month, .day], from: now)
                let had = (t.month ?? 0, t.day ?? 0) >= (p[1], p[2])
                age = (t.year ?? 0) - p[0] - (had ? 0 : 1)
            }
            let known = pulses.compactMap { $0 }.sorted()
            restingHr = known.isEmpty ? nil : known[known.count / 2]
        }

        /// Resting pulse + `percent` of the way to the age-based maximum.
        func raised(_ hr: Double, percent: Int) -> Bool? {
            guard let age, let restingHr, (10...110).contains(age), 220 - age > restingHr else { return nil }
            return (hr - Double(restingHr)) * 100 >= Double((220 - age - restingHr) * percent)
        }
    }

    /// Every movement of yesterday and today worth a question, in the order of the days.
    /// - blocks: the server's reconciled days; its `health` blocks are workouts nobody logged.
    /// - busy: sessions the server does not know yet (running, or still queued on the phone).
    public static func waiting(minutes: [MovementMinute], body: Body, blocks: [MovementBlock], busy: [DateInterval],
                            sleep: [DateInterval], answered: [DateInterval], now: Date, calendar: Calendar) -> [DetectedMovement] {
        let today = calendar.startOfDay(for: now)
        return all(minutes: minutes, body: body, blocks: blocks, busy: busy, sleep: sleep, answered: answered, now: now,
                   from: calendar.date(byAdding: .day, value: -1, to: today) ?? today).sorted { $0.start < $1.start }
    }

    /// Every movement since `from` that would be worth a question (`waiting` asks them; the calibration counts them).
    static func all(minutes: [MovementMinute], body: Body, blocks: [MovementBlock], busy: [DateInterval], sleep: [DateInterval],
                    answered: [DateInterval], now: Date, from earliest: Date, percent: Int = raisedPercent) -> [DetectedMovement] {
        let spans = blocks.compactMap { b in interval(b).map { (block: b, span: $0) } }
        let logged = spans.filter { $0.block.kind != .health }.map(\.span) + busy + sleep
        let imported = spans.filter { $0.block.kind == .health }
        let workouts = imported
            .filter { $0.span.duration >= Double(minMinutes) * 60 && !isStroll($0.block, body: body, percent: percent) }
            .map { DetectedMovement(start: $0.span.start, end: $0.span.end, guess: kind(ofActivity: $0.block.activity),
                                    avgHr: $0.block.avgHr, kcal: $0.block.energy?.kcal) }
        /// Nothing known in its time, and he has not answered it.
        func free(_ m: DetectedMovement) -> Bool {
            m.start >= earliest && !logged.contains { overlap($0, m.interval) > 0 }
                && !answered.contains { same($0, m.interval) }
        }
        let walks = stretches(minutes, body: body, percent: percent)
            .filter { m in free(m) && !imported.contains { overlap($0.span, m.interval) > 0 } }
        // The ring's own calm stroll inside a long stretch explains only its own minutes, not the whole.
        let pulses = raisedPulse(minutes, body: body, percent: percent).filter { p in
            free(p.movement) && !imported.contains {
                let shared = overlap($0.span, p.movement.interval)
                return isStroll($0.block, body: body, percent: percent) ? shared * 2 >= p.movement.interval.duration : shared > 0
            }
        }
        // One question for one time: the walk's where walking fills it, else the whole stretch's (also while it still runs).
        .filter { p in walks.reduce(0) { $0 + overlap($1.interval, p.movement.interval) } * 2 < p.movement.interval.duration }
        let detected = walks.filter { w in !pulses.contains { overlap($0.movement.interval, w.interval) > 0 } }
            + pulses.filter { $0.closed || now.timeIntervalSince($0.movement.end) >= pulseWait }.map(\.movement)

        return (workouts.filter(free) + detected).filter { now.timeIntervalSince($0.end) >= settle }
    }

    /// A ring files every short, calm walk as a workout by itself. Without a sport's name it needs the same raised pulse as
    /// a detected one; an unknown pulse, age or resting pulse does not silence it.
    private static func isStroll(_ b: MovementBlock, body: Body, percent: Int) -> Bool {
        // the name itself, not the kind it becomes: strength training has no kind here, but it is a sport
        guard ["walking", "other", nil].contains(b.activity), let hr = b.avgHr else { return false }
        return body.raised(Double(hr), percent: percent) == false
    }

    static func kind(ofActivity name: String?) -> SportKind {
        switch name {
        case "cycling": .bike
        case "swimming": .swim
        case "hiking": .hike
        case "soccer": .football
        default: SportKind(wire: name)
        }
    }

    static func interval(_ b: MovementBlock) -> DateInterval? {
        guard let start = b.startAt else { return nil }
        let end = b.endAt ?? start.addingTimeInterval(Double(b.minutes) * 60)
        return DateInterval(start: start, end: max(start, end))
    }

    /// The same movement seen twice: a later reading or the ring's own workout shifts its ends.
    static func same(_ a: DateInterval, _ b: DateInterval) -> Bool { overlap(a, b) * 2 >= min(a.duration, b.duration) }

    private static func overlap(_ a: DateInterval, _ b: DateInterval) -> TimeInterval {
        a.intersection(with: b)?.duration ?? 0
    }

    /// Runs of minutes with a raised pulse **and** steps, short breaks bridged.
    private static func stretches(_ raw: [MovementMinute], body: Body, percent: Int) -> [DetectedMovement] {
        let minutes = raw.sorted { $0.start < $1.start }
        let readings = minutes.compactMap { m in m.hr.map { (at: m.start, hr: $0) } }
        var runs: [[MovementMinute]] = []
        var next = 0   // first reading at or after the minute
        for m in minutes {
            while next < readings.count, readings[next].at < m.start { next += 1 }
            guard m.steps >= minSteps else { continue }
            let near = [next - 1, next].filter(readings.indices.contains).map { readings[$0] }
                .min { abs($0.at.timeIntervalSince(m.start)) < abs($1.at.timeIntervalSince(m.start)) }
            guard let near, abs(near.at.timeIntervalSince(m.start)) <= pulseReach, body.raised(near.hr, percent: percent) == true else { continue }
            if let last = runs.last?.last, m.start.timeIntervalSince(last.start) - 60 <= bridge {
                runs[runs.count - 1].append(m)
            } else {
                runs.append([m])
            }
        }
        return runs.filter { $0.count >= minMinutes }.map { run in
            let start = run[0].start, end = run[run.count - 1].start.addingTimeInterval(60)
            let all = minutes.filter { $0.start >= start && $0.start < end }
            let pace = run.reduce(0) { $0 + $1.steps } / Double(run.count)
            return DetectedMovement(start: start, end: end, guess: pace >= runSteps ? .running : .walking,
                                    avgHr: average(all).map { Int($0.rounded()) }, kcal: energy(all))
        }
    }

    /// Runs of five-minute pulse averages above the bar, whatever the steps say. `closed`: a later reading shows it is over
    /// (the pulse arrives in batches, so the newest reading may be the middle of the movement).
    private static func raisedPulse(_ minutes: [MovementMinute], body: Body, percent: Int) -> [(movement: DetectedMovement, closed: Bool)] {
        let read = minutes.filter { $0.hr != nil }
        guard let newest = read.map(\.start).max() else { return [] }
        let slots = Dictionary(grouping: read) { ($0.start.timeIntervalSinceReferenceDate / slot).rounded(.down) * slot }
            .filter { _, m in body.raised(average(m)!, percent: percent) == true }
            .keys.sorted().map { Date(timeIntervalSinceReferenceDate: $0) }
        var runs: [[Date]] = []
        for s in slots {
            if let last = runs.last?.last, s.timeIntervalSince(last) - slot <= pulseBridge { runs[runs.count - 1].append(s) } else { runs.append([s]) }
        }
        return runs.compactMap { run in
            let span = DateInterval(start: run[0], end: run[run.count - 1].addingTimeInterval(slot))
            guard span.duration >= Double(pulseMinutes) * 60, Double(run.count) * slot * 2 >= span.duration else { return nil }
            let all = minutes.filter { $0.start >= span.start && $0.start < span.end }
            return (DetectedMovement(start: span.start, end: span.end, guess: .other, avgHr: average(all).map { Int($0.rounded()) }, kcal: energy(all)),
                    newest >= span.end.addingTimeInterval(pulseBridge + slot))
        }
    }

    private static func average(_ minutes: [MovementMinute]) -> Double? {
        let pulses = minutes.compactMap(\.hr)
        return pulses.isEmpty ? nil : pulses.reduce(0, +) / Double(pulses.count)
    }

    private static func energy(_ minutes: [MovementMinute]) -> Int? {
        let kcal = minutes.reduce(0) { $0 + $1.kcal }
        return kcal < 1 ? nil : Int(kcal.rounded())
    }
}
