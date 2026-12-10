import Testing
@testable import Boop

/// The Test tab's week strip (`mezo-r36n9.349`): the week of the shown day, marked on the weigh-in days.
struct TestWeekTests {
    @Test func marksWeighInDaysNeverFutureOnes() {
        let days = TestWeek.days(today: "2026-12-10", selected: "2026-12-08",
                                 weighIns: ["2026-12-07", "2026-12-10", "2026-12-12"])
        #expect(days.map(\.id) == ["2026-12-07", "2026-12-08", "2026-12-09", "2026-12-10", "2026-12-11", "2026-12-12", "2026-12-13"])
        #expect(days.filter(\.hasEntry).map(\.id) == ["2026-12-07", "2026-12-10"])
        #expect(days.first { $0.isSelected }?.id == "2026-12-08")
        #expect(days.filter(\.isFuture).map(\.id) == ["2026-12-11", "2026-12-12", "2026-12-13"])
    }

    @Test func readsTheWeighInAloud() {
        let day = TestWeek.days(today: "2026-12-10", selected: "2026-12-10", weighIns: ["2026-12-10"])[3]
        #expect(day.accessibility(yes: "Volt mérlegelés.", no: "Nem volt mérlegelés.") == "Cs 10. Ma. Volt mérlegelés.")
    }
}
