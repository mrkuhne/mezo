import Foundation

// The bell's two loud to-dos (owner, 2026-12-14): the phone rings when next week's menu is ready and the evening a
// weigh-in is needed. Local notifications, scheduled by the phone from the last-known state (no server push); every
// app run recomputes the set, so one that is no longer true is cancelled.

public struct CsengoRing: Equatable, Sendable {
    public let id: String
    public let at: Date
    public let title: String
    public let body: String
    /// What a tap opens: `csengo:menu` or `csengo:suly`.
    public let route: String
    public init(id: String, at: Date, title: String, body: String, route: String) {
        self.id = id; self.at = at; self.title = title; self.body = body; self.route = route
    }
}

public enum CsengoRoute {
    public static let menu = "csengo:menu"
    public static let suly = "csengo:suly"
    public static let idPrefix = "csengo-"
}

/// The menu rings 30 minutes after the season's menu time on its menu day; a weigh-in rings at 20:00.
public let csengoMenuDelay: TimeInterval = 30 * 60
public let csengoWeighInMinutes = 20 * 60
/// Past this, tonight's weigh-in reminder is not sent any more.
public let csengoWeighInLatest = 22 * 60

/// The rings to have waiting now. `wallMenuRing`: when the Ma wall's own menu card will ring for the same week —
/// within an hour of it, the menu ring is left out (one menu, one ring at a time).
public func csengoRings(menu: EvadMenuStatus?, weighInDates: [String], minWeighInDays: Int, wallMenuRing: Date?,
                        now: Date, calendar: Calendar) -> [CsengoRing] {
    var out: [CsengoRing] = []
    if let m = menu, m.status != "approved", let moment = csengoMenuMoment(m, calendar: calendar) {
        let at = moment.addingTimeInterval(csengoMenuDelay)
        let nearWall = wallMenuRing.map { abs($0.timeIntervalSince(at)) < 60 * 60 } ?? false
        if at > now, !nearWall {
            out.append(CsengoRing(id: CsengoRoute.idPrefix + "menu-\(m.weekStart)", at: at, title: "Kész a jövő heti menü",
                                  body: "Nézd át, és hagyd jóvá.", route: CsengoRoute.menu))
        }
    }
    if csengoWeekDays(weighInDates, now: now, calendar: calendar) < minWeighInDays {
        let monday = csengoMonday(now, calendar: calendar)
        for offset in 2...5 {   // szerda … szombat
            guard let day = calendar.date(byAdding: .day, value: offset, to: monday),
                  let ring = csengoAt(day, minutes: csengoWeighInMinutes, calendar: calendar),
                  let latest = csengoAt(day, minutes: csengoWeighInLatest, calendar: calendar), now < latest else { continue }
            let at = ring > now ? ring : now.addingTimeInterval(60)
            out.append(CsengoRing(id: CsengoRoute.idPrefix + "meres-\(csengoDay(day, calendar: calendar))", at: at,
                                  title: "Holnap reggel mérj", body: "A heti tanuláshoz még kell egy mérés.",
                                  route: CsengoRoute.suly))
        }
    }
    return out
}
