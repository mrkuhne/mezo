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

