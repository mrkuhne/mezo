import Foundation

/// A clock time of day.
public struct SzClock: Codable, Equatable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int
    public init(_ hour: Int, _ minute: Int) { self.hour = hour; self.minute = minute }
    /// "HH:mm" → clock; nil for anything else.
    public init?(hhmm: String?) {
        guard let p = hhmm?.split(separator: ":"), p.count >= 2, let h = Int(p[0]), let m = Int(p[1]),
              (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        self.init(h, m)
    }
    var minutes: Int { hour * 60 + minute }
    init(minutes: Int) { let m = ((minutes % 1440) + 1440) % 1440; self.init(m / 60, m % 60) }
    public func adding(_ min: Int) -> SzClock { SzClock(minutes: minutes + min) }
    public var text: String { String(format: "%02d:%02d", hour, minute) }
}

/// His own choices for the two chain reminders (kept on the phone, per account).
public struct SzReminderSettings: Codable, Equatable, Hashable, Sendable {
    public var morningOn = true
    public var eveningOn = true
    /// His own time; nil follows the Rutin (wake + 10 / bed − 60).
    public var morningAt: SzClock?
    public var eveningAt: SzClock?
    public init() {}
}

/// The Reggeli/Esti lánc reminders (spec §4.7): one-time requests on a rolling seven-day horizon (a repeating clock time
/// cannot skip a done day), today's left out once the chain has nothing left to do now. Pure given the chains and the clock.
public enum HabitReminders {
    public static let horizonDays = 7
    public static let morningFallback = SzClock(6, 30)
    public static let eveningFallback = SzClock(22, 30)
    public static let morningTitle = "Indul a reggeli láncod"
    public static let eveningTitle = "Jön az esti láncod"

    /// Wake + 10 minutes and bed − 60 minutes; without a Rutin 06:30 and 22:30.
    public static func times(wake: SzClock?, bed: SzClock?) -> (morning: SzClock, evening: SzClock) {
        (wake?.adding(10) ?? morningFallback, bed?.adding(-60) ?? eveningFallback)
    }

    public struct Plan: Equatable, Sendable {
        public let id: String
        public let chainKey: String
        public let day: String
        public let hour: Int
        public let minute: Int
        public let title: String
        public let body: String
    }

    public static func plan(chains: [SzChainView], settings: SzReminderSettings, times: (morning: SzClock, evening: SzClock),
                            now: Date, calendar: Calendar) -> [Plan] {
        let today = calendar.startOfDay(for: now)
        var plans: [Plan] = []
        for c in chains where c.isActive && !c.habits.isEmpty {
            let evening = c.daypart == "EVENING"
            guard evening ? settings.eveningOn : settings.morningOn else { continue }
            let t = evening ? (settings.eveningAt ?? times.evening) : (settings.morningAt ?? times.morning)
            let nextNow = c.habits.first { $0.isPending && $0.timing == .now }
            for offset in 0..<horizonDays {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                      let fire = calendar.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: day), fire > now else { continue }
                if offset == 0, nextNow == nil { continue }
                let first = offset == 0 ? nextNow : c.habits.first
                let key = dayString(day, calendar)
                plans.append(Plan(id: "boop.szokas.\(c.key).\(key)", chainKey: c.key, day: key, hour: t.hour, minute: t.minute,
                                  title: evening ? eveningTitle : morningTitle,
                                  body: first.map { "Első: \($0.title.lowercased())" } ?? c.title))
            }
        }
        return plans
    }

    static func dayString(_ d: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
