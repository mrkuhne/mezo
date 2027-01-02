import Foundation
import BoopCore

/// The sentences of the block pages, without a view: what the home says about where the block stands and about the picked
/// week, and which doors the library has. The day „today" comes in, so a test needs no clock.
enum PMcWords {
    /// „a 2.", „az 1.", „az 5.".
    static func theWeek(_ n: Int) -> String { "\(evesNumArticle(n)) \(n)." }

    /// Where the block stands, in one or two sentences.
    static func standing(_ state: MezoHomeState, today: Date) -> String {
        switch state {
        case .running(let c):
            return "\(theWeek(max(1, c.currentWeek)).capitalizedFirst) hétben jársz \(mezoOf(max(1, c.weeks)))."
        case .paused(let c, let days):
            let since = days == 0 ? "Ma állítottad meg" : "\(mezoPausedAgo(days)) szünetel".capitalizedFirst
            return "\(since), \(theWeek(max(1, c.pausedWeek ?? c.currentWeek))) hétnél. Ott folytatod, ahol abbahagytad."
        case .plannedOnly(let c):
            let n = mezoDaysUntil(c.startDate, today: today)
            return n == 0 ? "Ma indul." : "\(n) nap múlva indul: \(PMc.date(c.startDate))."
        case .empty: return ""
        }
    }

    static func startTitle(_ card: MezoCard, _ start: MezoStart) -> String {
        if case .monday = start { return "Indítás hétfőtől" }
        return card.kind == .planned ? "Indítás ma" : "Indítás"
    }

    /// What starting it does, before he says yes.
    static func startMessage(_ start: MezoStart, running: MezoCard?) -> String {
        guard case .monday(let day) = start else {
            guard let running else { return "Ma indul, az 1. héttől." }
            return "A most \(running.kind == .paused ? "szünetelő" : "futó") „\(running.title)” lezárul, és megmarad a lezártak között."
        }
        let when = PBlokkText.movesTo(day)
        guard let running else { return when }
        return when + (running.kind == .paused ? " Amíg a „\(running.title)” szünetel, nem indul el magától." : " A most futó „\(running.title)” addig tart.")
    }

    /// A planned block of two alternating weeks has its Monday: until then there is nothing to tap. The server starts it only
    /// when no other block runs or is paused, so behind a paused one the line does not promise it.
    static func waits(_ card: MezoCard, _ start: MezoStart, running: MezoCard? = nil) -> String? {
        guard card.kind == .planned, case .monday(let day) = start else { return nil }
        let when = (creditDay(day) ?? day).capitalizedFirst
        if let running, running.kind == .paused { return "\(when), hétfőn indulna, de amíg a „\(running.title)” szünetel, nem indul el magától." }
        return "\(when), hétfőn indul magától."
    }

    /// How long it is, how many trainings a week and how big one is.
    static func size(_ card: MezoCard) -> String {
        let weeks = card.weekDays.isEmpty ? [card.days] : BlockWeek.allCases.map { card.weekDays[$0] ?? [] }
        let training = weeks.map { $0.filter { $0.exerciseCount > 0 } }, all = training.flatMap { $0 }
        guard !all.isEmpty else { return "\(card.weeks)\u{00A0}hét." }
        let per = Int((Double(all.reduce(0) { $0 + $1.exerciseCount }) / Double(all.count)).rounded())
        let often = Set(training.map(\.count)).count == 1 ? "hetente \(training[0].count)"
            : "az\u{00A0}A\u{00A0}héten \(training[0].count), a\u{00A0}B\u{00A0}héten \(training[1].count)"
        return "\(card.weeks)\u{00A0}hét\(card.weekDays.isEmpty ? "" : ", váltott hetekkel"), \(often)\u{00A0}edzés"
            + (per > 0 ? ", alkalmanként \(per)\u{00A0}gyakorlat." : ".")
    }

    /// The block whose weekly proposal the home reads; nil while none runs. A paused block keeps its id, so a resume has to
    /// change this value for the proposal to be read again.
    static func reviewKey(_ state: MezoHomeState) -> String? {
        if case .running(let c) = state { c.id } else { nil }
    }

    /// The week the bars count from: the ones before it are done. A closed run counts the weeks it really finished; when
    /// nobody knows, the bars claim nothing.
    static func now(_ c: MezoCard, report: WireReport?) -> Int {
        switch c.kind {
        case .running: c.currentWeek
        case .paused: c.pausedWeek ?? c.currentWeek
        case .closed: report?.adherence?.completedWeeks.map { min($0, c.weeks) + 1 } ?? 0
        default: 0
        }
    }

    /// How often a template has run.
    static func runs(_ n: Int) -> String { n == 0 ? "még nem futott" : "\(n) alkalommal futott" }

    /// „15 edzés kész a 17-ből", „6 hét a 6-ból".
    static func result(_ a: WireReport.Adherence) -> [String] {
        [a.completedSessions.flatMap { d in a.plannedSessions.map { "\(d) edzés kész \(mezoOf($0))" } },
         a.completedWeeks.flatMap { d in a.plannedWeeks.map { "\(d) hét \(mezoOf($0))" } }].compactMap { $0 }
    }

    static func weekTitle(_ c: MezoCard, _ w: Int, now: Int) -> String {
        let light = PMc.isLight(c, w)
        if c.kind != .planned, w == now {
            return c.kind == .paused ? "\(w). hét, itt állt meg" : light ? "\(w). hét, most, könnyítő" : "\(w). hét, most"
        }
        if c.kind != .planned, w < now { return "\(w). hét, kész" }
        return light ? "\(w). hét, könnyítő" : "\(w). hét"
    }

    /// The picked week in words: how it loads, then its trainings and exercises.
    static func weekLine(_ c: MezoCard, _ w: Int) -> String {
        let phase = c.phases.indices.contains(w - 1) ? c.phases[w - 1] : ""
        let load = switch phase {
        case "Pihenőhét": "Harminc százalékkal kevesebb terhelés, ugyanazok a gyakorlatok: pihennek az izmaid."
        case "Alap": "Alapozó hét."
        case "Építés": "Építő hét, nő a terhelés."
        case "Csúcs": "Csúcshét, ez a legnagyobb terhelés."
        default: ""
        }
        let training = PMc.training(c)
        let exercises = training.reduce(0) { $0 + $1.exerciseCount }
        let days = training.isEmpty ? "" : "\(training.count) edzés, \(exercises) gyakorlat: \(PMc.list(training.map { PMc.day($0.name).lowercased() }))."
        return [load, days].filter { !$0.isEmpty }.joined(separator: " ")
    }

}
