import Foundation
import Testing
@testable import Boop
@testable import BoopCore

/// The Ma hero's „what comes next" (mezo-r36n9.532, from the "what comes next" variant).
struct PMaNextTests {
    private func entry(_ id: String, _ kind: TimelineEntry.Kind, _ time: String, planned: Bool = true) -> TimelineEntry {
        TimelineEntry(id: id, kind: kind, time: time, title: id, detail: "", planned: planned)
    }

    private func next(_ day: [TimelineEntry], _ now: String, _ moment: CheckInMoment = .delben, closed: Bool = false) -> String? {
        maNextEntry(day, now: now, moment: moment, dayClosed: closed)?.id
    }

    @Test func firstPlannedAtOrAfterNow() {
        let day = [entry("meal", .meal, "08:00", planned: false), entry("checkin-midday", .checkin, "13:00"), entry("gym", .workout, "17:30")]
        #expect(next(day, "13:00") == "checkin-midday")
        #expect(next(day, "13:01") == "gym")
    }

    @Test func anOverdueThingIsStillOpen() {
        #expect(next([entry("gym", .workout, "17:30")], "19:00", .delutan) == "gym")
    }

    @Test func nothingLeft() {
        #expect(next([entry("gym", .workout, "17:30", planned: false)], "08:00", .reggel) == nil)
        #expect(next([entry("bed", .bedtime, "22:45")], "23:10", .delutan) == nil)
    }

    /// The bedtime is over, the meal before it is still open: the meal stands in.
    @Test func aPassedBedtimeLeavesTheOpenMeal() {
        #expect(next([entry("meal-2", .meal, "19:00"), entry("bed", .bedtime, "22:45")], "23:10", .delutan) == "meal-2")
    }

    /// The check-in door fills the moment of the clock. A check-in whose moment has passed cannot be filled from
    /// here any more, so it does not stand in; one of the moment that is still running does.
    @Test func anOverdueCheckInStandsInOnlyInItsOwnMoment() {
        let morning = entry("checkin-morning", .checkin, "08:00")
        #expect(next([morning], "15:00", .delutan) == nil)
        #expect(next([entry("meal-1", .meal, "12:00"), morning].sorted { $0.time < $1.time }, "15:00", .delutan) == "meal-1")
        #expect(next([entry("checkin-midday", .checkin, "13:00")], "14:00", .delben) == "checkin-midday")
    }

    /// A closed day offers no close, even while the brief still lists the evening close as planned.
    @Test func aClosedDayHasNoCloseLeft() {
        let day = [entry("checkin-evening", .checkin, "21:30")]
        #expect(next(day, "21:15", .delutan) == "checkin-evening")
        #expect(next(day, "21:15", .delutan, closed: true) == nil)
        #expect(next(day, "22:00", .delutan, closed: true) == nil)
    }

    @Test func eachThingOpensItsOwnDoor() {
        func act(_ e: TimelineEntry, closed: Bool = false, _ moment: CheckInMoment = .delben) -> PMaNextAction? {
            PMaNextAction.of(e, dayClosed: closed, moment: moment)
        }
        #expect(act(entry("gym", .workout, "17:30")) == .train)
        #expect(act(entry("sport", .sport, "18:00")) == .train)
        #expect(act(entry("meal-1", .meal, "12:30")) == .food)
        #expect(act(entry("sleep", .sleep, "23:00")) == nil)
        #expect(act(entry("bed", .bedtime, "22:45")) == .close)
        #expect(act(entry("bed", .bedtime, "22:45"), closed: true) == nil)
        #expect(act(entry("checkin-evening", .checkin, "21:30")) == .close)
        #expect(act(entry("checkin-evening", .checkin, "21:30"), closed: true) == nil)
    }

    /// 09:10, the midday check-in is next: the door would open the morning one, so the row has no button yet.
    @Test func aCheckInOfAnotherMomentHasNoButton() {
        let midday = entry("checkin-midday", .checkin, "13:00")
        #expect(PMaNextAction.of(midday, dayClosed: false, moment: .reggel) == nil)
        #expect(PMaNextAction.of(midday, dayClosed: false, moment: .delben) == .checkin)
        #expect(PMaNextAction.of(entry("checkin-morning", .checkin, "08:00"), dayClosed: false, moment: .delutan) == nil)
    }
}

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
