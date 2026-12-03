import Foundation
import Testing
@testable import RpgWorld

/// Real sun times (plan Task 2): a public reference city, never his.
struct SunTimesTests {
    let budapest = Coord(lat: 47.4979, lon: 19.0402)
    let tz = TimeZone(identifier: "Europe/Budapest")!

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var c = Calendar(identifier: .gregorian); c.timeZone = tz
        return c.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }
    private func hm(_ date: Date) -> Double {
        var c = Calendar(identifier: .gregorian); c.timeZone = tz
        let p = c.dateComponents([.hour, .minute], from: date)
        return Double(p.hour!) * 60 + Double(p.minute!)
    }

    @Test func testBudapestJune21() throws {
        let rise = try #require(SunTimes.rise(for: day(2026, 6, 21), at: budapest))
        #expect(abs(hm(rise) - (4 * 60 + 46)) <= 2)
        let set = try #require(SunTimes.set(for: day(2026, 6, 21), at: budapest))
        #expect(abs(hm(set) - (20 * 60 + 45)) <= 3)
    }

    @Test func budapestDecember21() throws {
        let rise = try #require(SunTimes.rise(for: day(2026, 12, 21), at: budapest))
        #expect(abs(hm(rise) - (7 * 60 + 29)) <= 3)
    }

    @Test func polarDayHasNoSunrise() {
        #expect(SunTimes.rise(for: day(2026, 6, 21), at: Coord(lat: 78.2, lon: 15.6)) == nil)
    }
}

/// The drawn day stretched onto the real sun (spec §4.1 call: real sunrise and sunset replace 6:30 and 18:30).
struct SceneClockTests {
    @Test func realSunriseAndSunsetLandOnTheDrawnOnes() {
        #expect(abs(SceneClock.sceneHour(real: 4.75, rise: 4.75, set: 20.75) - 6.5) < 0.001)
        #expect(abs(SceneClock.sceneHour(real: 20.75, rise: 4.75, set: 20.75) - 18.5) < 0.001)
        #expect(abs(SceneClock.sceneHour(real: 12.75, rise: 4.75, set: 20.75) - 12.5) < 0.001)
    }

    @Test func theNightFillsTheRest() {
        let mid = SceneClock.sceneHour(real: 0.75, rise: 4.75, set: 20.75)   // halfway through an 8-hour night
        #expect(abs(mid - 0.5) < 0.001)                                      // halfway through the drawn 12-hour night
        let h = SceneClock.sceneHour(real: 23, rise: 4.75, set: 20.75)
        #expect(h > 18.5 && h < 24)
    }

    @Test func withoutACityTheClockIsUnchanged() {
        #expect(SceneClock.sceneHour(real: 9, rise: 9, set: 9) == 9)
    }
}
