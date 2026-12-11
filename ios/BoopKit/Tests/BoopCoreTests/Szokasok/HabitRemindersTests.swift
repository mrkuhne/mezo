import Foundation
import Testing
@testable import BoopCore

private func hv(_ key: String, _ status: SzStatus, timing: SzTiming = .now) -> SzHabitView {
    SzHabitView(key: key, defId: "d-\(key)", title: "T \(key)", position: 1, derived: false, metric: "manual",
                status: status, hint: nil, anchorKey: nil, anchorCopy: nil, celebration: nil, strengthPct: nil, timing: timing)
}

private func chain(_ daypart: String, _ habits: [SzHabitView], active: Bool = true) -> SzChainView {
    SzChainView(key: daypart, chainId: "c-\(daypart)", daypart: daypart, title: daypart, hue: daypart == "EVENING" ? .evening : .morning,
                isActive: active, habits: habits, streak: nil)
}

@Suite struct HabitRemindersTests {
    var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }()
    func at(_ h: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: h, minute: m))! }

    @Test func defaultsWhenNoRutin() {
        let t = HabitReminders.times(wake: nil, bed: nil)
        #expect(t.morning == SzClock(6, 30))
        #expect(t.evening == SzClock(22, 30))
    }

    @Test func wakePlusTen() {
        #expect(HabitReminders.times(wake: SzClock(6, 55), bed: nil).morning == SzClock(7, 5))
    }

    @Test func bedMinusSixty() {
        #expect(HabitReminders.times(wake: nil, bed: SzClock(0, 30)).evening == SzClock(23, 30))
        #expect(HabitReminders.times(wake: nil, bed: SzClock(23, 0)).evening == SzClock(22, 0))
    }

    @Test func overrideWins() {
        var s = SzReminderSettings()
        s.morningAt = SzClock(8, 0)
        let plans = HabitReminders.plan(chains: [chain("MORNING", [hv("a", .pending)])], settings: s,
                                        times: HabitReminders.times(wake: nil, bed: nil), now: at(5, 0), calendar: cal)
        #expect(plans.first?.hour == 8 && plans.first?.minute == 0)
        #expect(plans.count == HabitReminders.horizonDays)
    }

    @Test func doneChainSkipsOccurrence() {
        let done = chain("MORNING", [hv("a", .done), hv("b", .pending, timing: .endOfDay)])
        let plans = HabitReminders.plan(chains: [done, chain("EVENING", [hv("c", .pending)], active: false)],
                                        settings: SzReminderSettings(), times: HabitReminders.times(wake: nil, bed: nil),
                                        now: at(5, 0), calendar: cal)
        #expect(!plans.contains { $0.day == "2026-12-11" })          // nothing left to do now → today is quiet
        #expect(plans.count == HabitReminders.horizonDays - 1)       // the paused evening chain rings never
        #expect(plans.allSatisfy { $0.chainKey == "MORNING" && $0.title == "Indul a reggeli láncod" })
    }
}
