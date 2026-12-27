import Foundation

/// A stretch Atlas noticed in the Health data and asks about once („Mozgást észleltem", mezo-r36n9.547): a detected one
/// (pulse and steps) or a Health workout nobody logged. The guess is only preselected; nothing is saved without a tap.
public struct DetectedMovement: Equatable, Identifiable, Sendable {
    public var start: Date
    public var end: Date
    public var guess: SportKind
    public var avgHr: Int?
    public var kcal: Int?
    public var id: Date { start }
    var interval: DateInterval { DateInterval(start: start, end: max(start, end)) }

    public init(start: Date, end: Date, guess: SportKind, avgHr: Int? = nil, kcal: Int? = nil) {
        self.start = start; self.end = end; self.guess = guess; self.avgHr = avgHr; self.kcal = kcal
    }

    public var minutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }

    /// The measured energy, scaled to the length he sets: what the sheet says is what gets saved.
    public func kcal(for minutes: Int) -> Int? {
        kcal.map { Int((Double($0) * Double(minutes) / Double(self.minutes) / 10).rounded()) * 10 }
    }

    /// The effort the sheet suggests until he picks one.
    public static func effort(for kind: SportKind) -> Int { kind == .walking ? 3 : 6 }

    /// „ma 17 óra 10 és 17 óra 52 között", for VoiceOver.
    public func spokenWhen(now: Date, calendar: Calendar = .current) -> String {
        "\(isToday(now: now, calendar: calendar) ? "ma" : "tegnap") \(Self.spoken(start, calendar)) és \(Self.spoken(end, calendar)) között"
    }

    /// The card's three pills in words.
    public var spokenFacts: String {
        ([ "\(minutes) perc" ] + [avgHr.map { "átlagpulzus \($0)" }, kcal.map { "\($0) kilokalória" }].compactMap { $0 })
            .joined(separator: ", ")
    }

    public func isToday(now: Date, calendar: Calendar = .current) -> Bool { calendar.isDate(start, inSameDayAs: now) }

    private static func spoken(_ d: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return c.minute == 0 ? "\(c.hour ?? 0) óra" : "\(c.hour ?? 0) óra \(c.minute ?? 0)"
    }
}
