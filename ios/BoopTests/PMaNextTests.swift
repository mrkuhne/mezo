import Testing
@testable import Boop
@testable import BoopCore

/// The Ma hero's „what comes next" (mezo-r36n9.532, from the "what comes next" variant).
struct PMaNextTests {
    private func entry(_ id: String, _ kind: TimelineEntry.Kind, _ time: String, planned: Bool = true) -> TimelineEntry {
        TimelineEntry(id: id, kind: kind, time: time, title: id, detail: "", planned: planned)
    }

    @Test func firstPlannedAtOrAfterNow() {
        let day = [entry("meal", .meal, "08:00", planned: false), entry("check", .checkin, "13:00"), entry("gym", .workout, "17:30")]
        #expect(maNextEntry(day, now: "13:00")?.id == "check")
        #expect(maNextEntry(day, now: "13:01")?.id == "gym")
    }

    @Test func anOverdueThingIsStillOpen() {
        #expect(maNextEntry([entry("gym", .workout, "17:30")], now: "19:00")?.id == "gym")
    }

    @Test func nothingLeft() {
        #expect(maNextEntry([entry("gym", .workout, "17:30", planned: false)], now: "08:00") == nil)
        #expect(maNextEntry([entry("bed", .bedtime, "22:45")], now: "23:10") == nil)
    }
}
