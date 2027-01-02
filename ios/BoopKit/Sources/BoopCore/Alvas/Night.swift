import Foundation
import BoopAPI

/// One logged night (`mezo-r36n9.595`): the sleep page's plain mirror of the server's `BoopNightRow`.
/// Optional = the device or the hand entry did not say.
public struct Night: Sendable, Equatable, Identifiable {
    /// The day of waking, `yyyy-MM-dd`.
    public let date: String
    /// `HH:mm`; nil when the night was logged without times.
    public let bedtime: String?, wakeup: String?
    /// Minutes asleep.
    public let totalMin: Int
    public let inBedMin: Int?, deepMin: Int?, remMin: Int?, lightMin: Int?, awakeMin: Int?
    /// The night's own average pulse.
    public let sleepingHr: Int?
    /// 0 awake · 1 REM · 2 light · 3 deep, in order; empty for a night logged by hand.
    public let hypnogram: [Brief.Segment]
    public var id: String { date }

    public init(date: String, bedtime: String? = nil, wakeup: String? = nil, totalMin: Int, inBedMin: Int? = nil,
                deepMin: Int? = nil, remMin: Int? = nil, lightMin: Int? = nil, awakeMin: Int? = nil, sleepingHr: Int? = nil,
                hypnogram: [Brief.Segment] = []) {
        self.date = date; self.bedtime = bedtime; self.wakeup = wakeup; self.totalMin = totalMin; self.inBedMin = inBedMin
        self.deepMin = deepMin; self.remMin = remMin; self.lightMin = lightMin; self.awakeMin = awakeMin
        self.sleepingHr = sleepingHr; self.hypnogram = hypnogram
    }

    /// The brief's own copy of last night: what the page shows until (or without) the nights' answer.
    public init(_ s: Brief.Sleep, date: String) {
        self.init(date: date, bedtime: s.bedtime, wakeup: s.wakeup, totalMin: s.totalMin, deepMin: s.deepMin, remMin: s.remMin,
                  lightMin: s.lightMin, awakeMin: s.awakeMin, sleepingHr: s.sleepingHr, hypnogram: s.hypnogram)
    }

    /// Minutes from lying down to getting up, when both clock times are known.
    public var spanMin: Int? {
        guard let b = bedtime.flatMap(clockMinutes), let w = wakeup.flatMap(clockMinutes) else { return nil }
        let d = (w - b + 1440) % 1440
        return d == 0 ? nil : d
    }

    /// Minutes in each stage (awake, REM, light, deep): the device's own sums, or the steps' where it sent none.
    /// Nil when the night has no stages at all, or only „asleep", which a device without stages sends as light sleep.
    public var stageMinutes: [Int]? {
        let own = [awakeMin, remMin, lightMin, deepMin]
        // a night's awake minutes alone say nothing about its stages
        if (deepMin ?? 0) > 0 || (remMin ?? 0) > 0 { return own.map { $0 ?? 0 } }
        guard hypnogram.contains(where: { ($0.stage == 1 || $0.stage == 3) && $0.minutes > 0 }) else { return nil }
        let sums = Dictionary(grouping: hypnogram, by: \.stage).mapValues { $0.map(\.minutes).reduce(0, +) }
        return (0..<4).map { sums[$0] ?? 0 }
    }
}

/// A sleep of the day, apart from the nights and from everything counted of them (`mezo-r36n9.618`).
public struct DaytimeSleep: Sendable, Equatable, Identifiable {
    /// `yyyy-MM-dd`; it began and ended on this day.
    public let date: String
    /// `HH:mm`.
    public let start: String, end: String
    /// Minutes asleep.
    public let totalMin: Int
    public var id: String { "\(date)|\(start)" }
    public init(date: String, start: String, end: String, totalMin: Int) {
        self.date = date; self.start = start; self.end = end; self.totalMin = totalMin
    }
}

/// Atlas's written evaluation of the night.
public struct NightReview: Sendable, Equatable {
    public let headline: String
    public let paragraphs: [String]
    /// The one thing to do this evening.
    public let tonight: String?
    /// False for the short rule words that stand in until the model's own are written.
    public let aiWords: Bool
    public init(headline: String, paragraphs: [String], tonight: String? = nil, aiWords: Bool = true) {
        self.headline = headline; self.paragraphs = paragraphs; self.tonight = tonight; self.aiWords = aiWords
    }
}

/// The sleep page's read: the nights up to a day, and the evaluation of that day's night.
public struct NightPage: Sendable, Equatable {
    public let date: String
    /// Oldest first; a day without a night is left out.
    public let nights: [Night]
    /// Oldest first.
    public let daytime: [DaytimeSleep]
    public let review: NightReview?
    /// What happened before he went to bed; nil when the night has no bedtime.
    public let before: NightBefore?
    /// The evaluation is being written. `review` holds the short rule words meanwhile, or the model's earlier words
    /// when only the evening or tonight's bedtime changed since (`review.aiWords`).
    public let writing: Bool

    public init(date: String, nights: [Night], daytime: [DaytimeSleep] = [], review: NightReview? = nil, before: NightBefore? = nil,
                writing: Bool = false) {
        self.date = date; self.nights = nights; self.daytime = daytime; self.review = review; self.before = before; self.writing = writing
    }

    /// The night he woke from on the page's day.
    public var night: Night? { nights.last { $0.date == date } }
}

extension NightPage {
    init(_ p: Components.Schemas.BoopNight) {
        self.init(date: p.date,
                  nights: p.nights.map { n in
                      Night(date: n.date, bedtime: n.bedtime, wakeup: n.wakeup, totalMin: n.totalMin, inBedMin: n.inBedMin,
                            deepMin: n.deepMin, remMin: n.remMin, lightMin: n.lightMin, awakeMin: n.awakeMin,
                            sleepingHr: n.sleepingHr,
                            hypnogram: n.hypnogram.map { Brief.Segment(stage: $0.stage, minutes: $0.minutes) })
                  },
                  daytime: (p.daytime ?? []).map { DaytimeSleep(date: $0.date, start: $0.start, end: $0.end, totalMin: $0.totalMin) },
                  review: p.review.map { r in
                      NightReview(headline: unparted(r.value1.headline), paragraphs: r.value1.paragraphs.map(unparted), tonight: r.value1.tonight.map(unparted),
                                  aiWords: r.value1.aiWords)
                  },
                  before: p.before.map { b in
                      NightBefore(says: unparted(b.value1.says), items: b.value1.items.map {
                          .init(kind: $0.kind, time: $0.time, title: $0.title, text: unparted($0.text), notable: $0.notable)
                      }, notSeen: b.value1.notSeen)
                  },
                  // an unknown state reads as ready: what there is, is shown
                  writing: p.reviewState == "writing")
    }
}

/// „23:05" → minutes since midnight; nil when it is no clock time.
public func clockMinutes(_ hhmm: String) -> Int? {
    let p = hhmm.split(separator: ":")
    guard p.count >= 2, let h = Int(p[0]), let m = Int(p[1]), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
    return h * 60 + m
}
