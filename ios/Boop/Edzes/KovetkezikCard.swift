import SwiftUI
import BoopCore
import BoopDesign

// The Következik card (mezo-r36n9.113, spike screen 7): at the top of the Edzés room's Ma tab, the year plan's next
// block — what it focuses, how long, from when, which of the year's blocks it is — with „Indítás" (the new-block intake
// pre-filled from it) and „Éves terv". Every number and date is the server's (`WireYearPlan.next` and its block); the
// room shows the card only for a freshly loaded plan, never a cached one [RF 5].

/// Today as `yyyy-MM-dd` in his calendar.
func kovetkezikToday(_ now: Date = Date(), calendar: Calendar = .current) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: now)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// The new-block intake's head sentence when it opens from a year block.
func ujBlokkYearSentence(_ p: YearBlockPrefill) -> String {
    if p.consolidation { return "Az éves terved lezárása. A hossza és a szintek a tervből jönnek." }
    let ordered = evesGroupOrder.filter(p.focus.contains) + p.focus.filter { !evesGroupOrder.contains($0) }
    let title = ordered.first.map { ([evesMuscle($0)] + ordered.dropFirst().map(evesMuscleLower)).joined(separator: " + ") }
    let named = [p.ordinal > 0 ? "Az éves terved \(p.ordinal). mezociklusa" : "Az éves terved mezociklusa", title].compactMap { $0 }
    return named.joined(separator: ": ") + ". Kitöltöttem, amit tudok; átállíthatod."
}

/// A start-day choice's pill: „dec. 14-től", „Jövő hétfőn", „Ma".
func ujBlokkStartText(_ choice: NewBlockModel.StartChoice) -> String {
    switch choice {
    case .planned(let day): evesFrom(day)
    case .nextMonday: "Jövő hétfőn"
    case .today: "Ma"
    }
}

