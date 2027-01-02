import Foundation
import Testing
@testable import Boop
@testable import BoopCore

/// The habits card's lead chain (mezo-r36n9.532).
struct PMaLeadChainTests {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    private func at(_ h: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: h))! }
    private func habit(_ key: String) -> SzHabitView {
        SzHabitView(key: key, defId: "d-\(key)", title: key, position: 1, derived: false, metric: "manual", status: .pending,
                    hint: nil, anchorKey: nil, anchorCopy: nil, celebration: nil, strengthPct: nil, timing: .now)
    }
    private func chain(_ daypart: String, _ habits: [SzHabitView]) -> SzChainView {
        SzChainView(key: daypart, chainId: "c-\(daypart)", daypart: daypart, title: daypart,
                    hue: daypart == "EVENING" ? .evening : .morning, isActive: true, habits: habits, streak: nil)
    }
    private let evening = DateComponents(hour: 18, minute: 0)

    @Test func theChainOfTheTimeOfDayLeads() {
        let both = [chain("MORNING", [habit("a")]), chain("EVENING", [habit("b")])]
        #expect(maLeadChain(both, now: at(8), eveningFrom: evening, calendar: cal)?.key == "MORNING")
        #expect(maLeadChain(both, now: at(19), eveningFrom: evening, calendar: cal)?.key == "EVENING")
    }

    /// Everyone has a seeded evening chain; one that was never built must not hide the morning habits after six.
    @Test func aChainWithoutHabitsNeverLeads() {
        let onlyMorning = [chain("MORNING", [habit("a")]), chain("EVENING", [])]
        #expect(maLeadChain(onlyMorning, now: at(19), eveningFrom: evening, calendar: cal)?.key == "MORNING")
        #expect(maLeadChain([chain("MORNING", []), chain("EVENING", [])], now: at(19), eveningFrom: evening, calendar: cal) == nil)
    }
}
