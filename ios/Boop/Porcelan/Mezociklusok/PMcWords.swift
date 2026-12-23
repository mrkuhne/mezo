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

    /// „Atlas javasol egy újat" and „Éves terv" are doors only while the Rutin is off: with it on a block starts there and
    /// the year plan is dropped (owner, 2026-12-23).
    static func newBlockDoors(canCreate: Bool, rutin: Bool) -> Bool { canCreate && !rutin }
}
