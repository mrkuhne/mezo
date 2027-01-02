import Foundation
import Testing
import BoopCore
@testable import Boop

/// The quick sheets date their payloads from the Mikor row (`mezo-r36n9.159`): the chosen day and, for a sport, the
/// chosen clock time reach the server unchanged.
struct QuickSheetsWhenTests {
    @Test func theSportPayloadCarriesTheChosenDayAndClock() {
        let moment = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 23, hour: 18, minute: 30))!
        let base = SportSessionPayload(sport: "volleyball", date: "2026-11-28", time: "07:00", durationMinutes: 60, rpe: 6)
        let p = SportLogSheet.dated(base, day: "2026-11-23", moment: moment)
        #expect(p.date == "2026-11-23")
        #expect(p.time == "18:30")
        #expect(p.durationMinutes == 60)
        #expect(p.rpe == 6)
    }

    /// The day card's check writes the day it shows, not today (`mezo-r36n9.640`).
    @Test @MainActor func aPastDaysCheckWritesThatDay() {
        let sheet = SportLogSheet(tonight: nil, lastRpe: 7, plannedFor: SportLogDay(date: "2026-12-07", time: "18:00", minutes: 120, kind: .volleyball)) { _ in }
        let p = sheet.payload(today: "2026-12-10", now: Date())
        #expect(p.date == "2026-12-07" && p.time == "18:00" && p.durationMinutes == 120 && p.sport == "volleyball" && p.rpe == 7)
    }

    @Test @MainActor func aPlannedDayWithoutATimeGetsTheClockOnlyToday() {
        let past = SportLogSheet(tonight: nil, lastRpe: 6, plannedFor: SportLogDay(date: "2026-12-07", kind: .running)) { _ in }
        #expect(past.payload(today: "2026-12-10", now: Date()).time == nil)
    }

    @Test @MainActor func theSkipSheetNamesItsDay() {
        #expect(SportSkipSheet.title(date: nil, kind: .volleyball) == "Kihagyod a mai röpit?")
        #expect(SportSkipSheet.title(date: "2026-12-11", kind: .volleyball) == "Kihagyod a pénteki röpit?")
        #expect(SportSkipSheet.line(date: "2026-12-11", time: "18:00") == "Péntek, december 11. · 18:00")
        #expect(SportSkipSheet.line(date: nil, time: "18:00") == "Ma · 18:00")
    }

    @Test func theNightIsFiledOnTheChosenMorning() {
        let p = SleepLogSheet.payload(bed: "23:00", wake: "07:00", hours: 8, quality: 7, morning: "2026-11-23")
        #expect(p.date == "2026-11-23")
        #expect(p.bedtime == "23:00")
        #expect(p.wakeup == "07:00")
        #expect(p.quality == 7)
    }
}
