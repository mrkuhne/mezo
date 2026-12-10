import Foundation
import Testing
@testable import BoopCore

struct DayFourTests {
    private let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }()
    private func at(_ day: Int, _ h: Int, _ m: Int = 0) -> Date { cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: h, minute: m))! }
    private func states(_ date: String = "2026-11-12", checkIns: [LedgerCheckIn] = [], closed: Bool = false, now: Date) -> [DayFour.State] {
        DayFour.build(date: date, today: "2026-11-12", checkIns: checkIns, closed: closed, now: now, calendar: cal).map(\.state)
    }

    @Test func morningDoneShowsTimeAndEnergy() {
        let c = LedgerCheckIn(id: UUID(), slot: "06:30", capturedAt: at(12, 7, 40), values: ["energy": 5])
        #expect(states(checkIns: [c], now: at(12, 8)).first == .done(time: at(12, 7, 40), energy: 5))
    }

    @Test func middayMissedAfterAfternoonOpens() {
        #expect(states(now: at(12, 15))[1] == .missed(catchUp: true))
        #expect(states(now: at(12, 15))[2] == .now)
    }

    @Test func afternoonUpcomingBefore1430() {
        let s = states(now: at(12, 12))
        #expect(s[1] == .now && s[2] == .upcoming(opensAt: "14:30 után") && s[3] == .upcoming(opensAt: "18:00-tól"))
    }

    @Test func eveningDoneWhenClosed() {
        #expect(states(closed: true, now: at(12, 21)).last == .done(time: at(12, 21), energy: nil))
        #expect(states(now: at(12, 19)).last == .now)
    }

    @Test func pastDayNoNow() {
        let s = states("2026-11-11", now: at(12, 9))
        #expect(!s.contains(.now) && s.allSatisfy { $0 == .missed(catchUp: true) })
    }

    @Test func catchUpOnlyWithinSevenDays() {
        #expect(states("2026-11-05", now: at(12, 9)).first == .missed(catchUp: true))
        #expect(states("2026-11-04", now: at(12, 9)).first == .missed(catchUp: false))
    }
}
