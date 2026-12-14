import Foundation

// mezo-r36n9.480: Keretem's day — what the planned day earns (the night judge pays it), yesterday's credit and the
// week toward its bonus. Status and state travel as plain strings: a key the server adds later is hidden.

public struct CreditDayItem: Codable, Sendable, Equatable {
    public let key: String
    public let tenths: Int
    /// done | open | none (not part of the day)
    public let status: String
    public let detail: String
}

public struct CreditWeekDay: Codable, Sendable, Equatable {
    public let date: String
    /// perfect | short | neutral | today | ahead
    public let state: String
}

public struct CreditDay: Codable, Sendable, Equatable {
    public let date: String
    public let todayTenths: Int
    public let maxTenths: Int
    public let yesterdayTenths: Int
    public let neutral: Bool
    public let items: [CreditDayItem]
    public let week: [CreditWeekDay]
    public let weekPerfectDays: Int
    public let weekNeededDays: Int
    public let weekBonusTenths: Int
    public let weekNeutralDays: Int
}

/// The words Keretem's day card shows, as pure functions (the view only lays them out).
public enum KeretemNapLabels {
    public struct Row: Sendable, Equatable, Identifiable {
        public let key: String
        public let title: String
        public let detail: String
        public let tenths: Int
        public let status: String
        public var id: String { key }
    }

    static func title(for key: String) -> String? {
        switch key {
        case "chain-morning": "Reggeli lánc"
        case "chain-evening": "Esti lánc"
        case "checkins": "Check-in"
        case "food": "Étel a célon"
        case "training": "Tervezett edzés"
        default: nil
        }
    }

    /// The day's rows in the server's order; an unknown key is hidden, the perfect day has its own line.
    public static func rows(_ d: CreditDay) -> [Row] {
        d.items.compactMap { i in
            guard let title = title(for: i.key) else { return nil }
            let detail = i.key == "chain-evening" && i.status == "open" ? "ma este, lefekvésig" : i.detail
            return Row(key: i.key, title: title, detail: detail, tenths: i.tenths, status: i.status)
        }
    }

    public static func perfectDay(_ d: CreditDay) -> Row? {
        d.items.first { $0.key == "perfect-day" }.map {
            Row(key: $0.key, title: "Tökéletes nap", detail: $0.detail, tenths: $0.tenths, status: $0.status)
        }
    }

    /// One VoiceOver sentence per row: „Check-in, 2 / 4 megvan, még nyitott, plusz 0,2 kredit”.
    public static func spoken(_ r: Row) -> String {
        let state: String
        switch r.status {
        case "done": state = r.detail == "kész" ? "kész" : "\(r.detail), kész"
        case "open": state = "\(r.detail), még nyitott"
        default: state = "\(r.detail), ma nem számít"
        }
        return "\(r.title), \(state), plusz \(creditText(r.tenths)) kredit"
    }

    /// The week's line under the strip: the perfect days in bold, then what is still needed for the bonus.
    public static func weekLine(_ d: CreditDay) -> (bold: String, rest: String) {
        let bold = "\(d.weekPerfectDays) tökéletes nap"
        let bonus = "+" + creditText(d.weekBonusTenths)
        if d.weekPerfectDays >= d.weekNeededDays {
            return (bold, " · megvan, hétfőn jön a \(bonus) kredit")
        }
        let missing = d.weekNeededDays - d.weekPerfectDays
        let left = d.week.filter { $0.state == "today" || $0.state == "ahead" }.count
        if missing > left {
            return (bold, " · ezen a héten már nem jön össze a \(bonus)")
        }
        return (bold, " · még \(missing) kell a heti \(bonus) kredithez")
    }

    public static func neutralNote(_ d: CreditDay) -> String? {
        switch d.weekNeutralDays {
        case 0: nil
        case 1: "Egy kímélő nap nem számít bele."
        default: "\(d.weekNeutralDays) kímélő nap nem számít bele."
        }
    }
}
