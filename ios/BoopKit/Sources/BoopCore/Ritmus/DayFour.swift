import Foundation

/// The Napló's „Mai négy" (mezo-r36n9.340 spec §5.6): the day's four check-in moments side by side — done (its time and
/// energy), missed (with a catch-up inside the 7-day window), the current one, or still ahead.
public enum DayFour {
    public enum State: Equatable, Sendable {
        case done(time: Date, energy: Int?)
        case missed(catchUp: Bool)
        /// Opens later today: „10:00-tól".
        case upcoming(opensAt: String)
        /// The moment whose window is open now.
        case now
    }

    public struct Moment: Equatable, Sendable, Identifiable {
        public let slot: String
        public let title: String
        public let state: State
        public var id: String { slot }
    }

    /// The catch-up window, in days back (as the Napló's other catch-ups).
    public static let catchUpDays = 7
    /// The evening close opens at 18:00 (as the Napló's close button).
    public static let eveningFrom = 18 * 60

    private static let moments: [(slot: String, title: String, opens: Int, label: String)] = [
        ("06:30", "Reggel", 0, ""), ("10:00", "Délben", 10 * 60, "10:00-tól"),
        ("14:00", "Délután", 14 * 60 + 31, "14:30 után"), ("20:00", "Este", eveningFrom, "18:00-tól"),
    ]

    public static func build(date: String, today: String, checkIns: [LedgerCheckIn], closed: Bool, now: Date,
                             calendar: Calendar) -> [Moment] {
        let c = calendar.dateComponents([.hour, .minute], from: now)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let current: String? = date != today ? nil
            : minutes >= eveningFrom ? "20:00" : CheckInMoment.moment(at: now, calendar: calendar).slotId
        let daysBack = daysBetween(date, today, calendar: calendar)
        return moments.map { m in
            let done = checkIns.filter { $0.slot == m.slot }.max { $0.capturedAt < $1.capturedAt }
            let state: State
            if m.slot == "20:00", closed || done != nil {
                state = .done(time: done?.capturedAt ?? now, energy: done?.values["energy"])
            } else if let done {
                state = .done(time: done.capturedAt, energy: done.values["energy"])
            } else if date > today {
                state = .upcoming(opensAt: m.label)
            } else if date < today {
                state = .missed(catchUp: (daysBack ?? .max) <= catchUpDays)
            } else if m.slot == current {
                state = .now
            } else if minutes >= m.opens || (m.slot != "20:00" && current == "20:00") {
                state = .missed(catchUp: true)
            } else {
                state = .upcoming(opensAt: m.label)
            }
            return Moment(slot: m.slot, title: m.title, state: state)
        }
    }

    static func daysBetween(_ a: String, _ b: String, calendar: Calendar) -> Int? {
        func noon(_ s: String) -> Date? {
            let p = s.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3 else { return nil }
            return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
        }
        guard let x = noon(a), let y = noon(b) else { return nil }
        return calendar.dateComponents([.day], from: x, to: y).day
    }
}
