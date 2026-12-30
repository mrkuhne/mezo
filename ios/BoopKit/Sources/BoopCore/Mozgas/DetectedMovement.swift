import Foundation

/// A stretch Atlas noticed in the Health data and asks about once („Mozgást észleltem", mezo-r36n9.547): a detected one
/// (raised pulse, with or without steps) or a Health workout nobody logged. The guess is only preselected; nothing is saved without a tap.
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

    /// The length the sheet starts from: the server takes at most ten hours.
    public var loggedMinutes: Int { min(minutes, 600) }

    /// The measured energy, scaled to the length he sets: what the sheet says is what gets saved. Within what the server
    /// takes (1…5000): a refused answer would be lost.
    public func kcal(for minutes: Int) -> Int? {
        guard let kcal else { return nil }
        let scaled = Int((Double(kcal) * Double(minutes) / Double(self.minutes) / 10).rounded()) * 10
        return scaled < 1 ? nil : min(scaled, 5000)
    }

    /// The effort the sheet suggests until he picks one.
    public static func effort(for kind: SportKind) -> Int { kind == .walking ? 3 : 6 }

    /// „Tegnap, december 27." on the card; an older one (left on screen while offline) is only its date.
    public func shownDay(now: Date, calendar: Calendar = .current) -> String {
        let date = dateWords(calendar)
        return dayWord(now: now, calendar: calendar).map { "\($0), \(date)" } ?? date.prefix(1).uppercased() + date.dropFirst()
    }

    private func dayWord(now: Date, calendar: Calendar) -> String? {
        if isToday(now: now, calendar: calendar) { return "Ma" }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        return calendar.isDate(start, inSameDayAs: yesterday) ? "Tegnap" : nil
    }

    private func dateWords(_ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.month, .day], from: start)
        let months = ["január", "február", "március", "április", "május", "június", "július", "augusztus", "szeptember",
                      "október", "november", "december"]
        return "\(months[(c.month ?? 1) - 1]) \(c.day ?? 1)."
    }

    /// „17:10–17:52", the card's clock times.
    public func shownClock(calendar: Calendar = .current) -> String {
        func clock(_ d: Date) -> String {
            let c = calendar.dateComponents([.hour, .minute], from: d)
            return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
        }
        return "\(clock(start))–\(clock(end))"
    }

    /// „ma 17:10 és 17:52", in a notification's sentence.
    public func shownWhen(now: Date, calendar: Calendar = .current) -> String {
        let clock = shownClock(calendar: calendar).split(separator: "–")
        return "\(dayWord(now: now, calendar: calendar)?.lowercased() ?? dateWords(calendar)) \(clock[0]) és \(clock[1])"
    }

    /// „ma 17 óra 10 és 17 óra 52 között", for VoiceOver.
    public func spokenWhen(now: Date, calendar: Calendar = .current) -> String {
        "\(dayWord(now: now, calendar: calendar)?.lowercased() ?? dateWords(calendar) + ",") \(Self.spoken(start, calendar)) és \(Self.spoken(end, calendar)) között"
    }

    /// The card's three facts in words.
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
