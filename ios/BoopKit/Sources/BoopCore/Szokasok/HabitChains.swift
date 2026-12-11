import Foundation

public enum SzTiming: String, Codable, Hashable, Sendable {
    /// Decided as soon as it happens (a tick, a weight, a breakfast).
    case now
    /// Decided at night (koffein-határ, konyha zárva) — never blocks „Most jön".
    case endOfDay
    /// Decided by the next morning's sleep (lefekvés időben).
    case nextMorning

    public static func of(metric: String) -> SzTiming {
        switch metric {
        case "no_stim_after", "last_meal_before": .endOfDay
        case "bedtime_next_day": .nextMorning
        default: .now
        }
    }
}

public enum SzHue: String, Codable, Sendable { case morning, evening }

/// One habit as Ma, the room and the reminders show it: the definition and today's state together.
public struct SzHabitView: Codable, Hashable, Sendable, Identifiable {
    public var id: String { key }
    public var key: String
    public var defId: String
    public var title: String
    public var position: Int
    public var derived: Bool
    public var metric: String
    public var status: SzStatus
    public var hint: String?
    public var anchorKey: String?
    public var anchorCopy: String?
    public var celebration: String?
    public var strengthPct: Int?
    public var timing: SzTiming
    public var isPending: Bool { status == .pending }
}

/// One chain on today's surfaces.
public struct SzChainView: Codable, Equatable, Sendable, Identifiable {
    public var id: String { key }
    public var key: String
    public var chainId: String
    public var daypart: String
    public var title: String
    public var hue: SzHue
    public var isActive: Bool
    public var habits: [SzHabitView]
    public var streak: SzStreak?

    public var done: Int { habits.filter { $0.status == .done }.count }
    public var total: Int { habits.count }
    public var isComplete: Bool { total > 0 && done == total }
    /// More active habits than the cap: the room suggests resting one.
    public var overCap: Bool { habits.count > HabitChains.cap }
}

public enum HabitChains {
    /// At most this many active habits per chain when adding (spec §4.4).
    public static let cap = 5

    /// The morning and the evening chain from the catalog, today's rows and the streaks. `DAY` chains stay hidden.
    public static func build(catalog: SzCatalog, day: SzDay?, streaks: [SzStreak]) -> [SzChainView] {
        let rows = Dictionary((day?.habits ?? []).map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let order = ["MORNING": 0, "EVENING": 1]
        return catalog.chains
            .filter { order[$0.daypart] != nil }
            .sorted { (order[$0.daypart]!, $0.position) < (order[$1.daypart]!, $1.position) }
            .map { c in
                let habits = c.defs.filter(\.isActive).sorted { $0.position < $1.position }.map { d in
                    let row = rows[d.habitKey]
                    return SzHabitView(key: d.habitKey, defId: d.id, title: d.title, position: d.position,
                                       derived: d.mode == "DERIVED", metric: d.metric, status: row?.status ?? .pending,
                                       hint: row?.hint, anchorKey: d.anchorHabitKey, anchorCopy: d.anchorCopy,
                                       celebration: d.celebration, strengthPct: row?.strengthPct,
                                       timing: SzTiming.of(metric: d.metric))
                }
                return SzChainView(key: c.chainKey, chainId: c.id, daypart: c.daypart, title: c.title,
                                   hue: c.daypart == "EVENING" ? .evening : .morning, isActive: c.isActive,
                                   habits: habits, streak: streaks.first { $0.chainKey == c.chainKey })
            }
    }

    /// „Most jön": after a tick, a pending habit anchored to the ticked one wins; otherwise the first pending one by
    /// position that is decided now. End-of-day and next-morning habits never block it.
    public static func next(in chain: SzChainView, after ticked: String? = nil) -> SzHabitView? {
        let open = chain.habits.filter { $0.isPending && $0.timing == .now }
        if let ticked, let anchored = open.first(where: { $0.anchorKey == ticked }) { return anchored }
        return open.first
    }

    /// The chain Ma leads with: the morning until the evening reminder time, then the evening (active chains only).
    public static func active(_ chains: [SzChainView], now: Date, eveningFrom: DateComponents,
                              calendar: Calendar = .current) -> SzChainView? {
        let live = chains.filter(\.isActive)
        let c = calendar.dateComponents([.hour, .minute], from: now)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let evening = (eveningFrom.hour ?? 22) * 60 + (eveningFrom.minute ?? 0)
        let want: SzHue = minutes >= evening ? .evening : .morning
        return live.first { $0.hue == want } ?? live.first
    }
}
