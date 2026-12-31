import Foundation
import Testing
@testable import BoopCore

struct NightBeforeTests {
    private let budapest = NightPlace(latitude: 47.4979, longitude: 19.0402)
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest")!
        return c
    }
    private func clock(_ d: Date?, _ zone: String = "Europe/Budapest") -> Int? {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        return d.map { c.component(.hour, from: $0) * 60 + c.component(.minute, from: $0) }
    }
    private func item(_ kind: String, _ time: String?) -> NightBefore.Item { .init(kind: kind, time: time, title: kind, text: "") }

    /// Against the published tables (civil twilight end), within three minutes.
    @Test func darknessComesWhenTheTablesSay() throws {
        let winter = try #require(clock(SunTimes.dusk(year: 2026, month: 12, day: 30, at: budapest)))
        #expect(abs(winter - (16 * 60 + 37)) <= 3)
        let summer = try #require(clock(SunTimes.dusk(year: 2026, month: 6, day: 21, at: budapest)))
        #expect(abs(summer - (21 * 60 + 24)) <= 3)
        // the other side of the world, the other half of the year
        let sydney = try #require(clock(SunTimes.dusk(year: 2026, month: 6, day: 21, at: .init(latitude: -33.87, longitude: 151.21)), "Australia/Sydney"))
        #expect(abs(sydney - (17 * 60 + 21)) <= 3)
    }

    @Test func aNorthernSummerNightNeverGetsDark() {
        #expect(SunTimes.dusk(year: 2026, month: 6, day: 21, at: .init(latitude: 65, longitude: 25)) == nil)
    }

    @Test func thePlaceIsKeptRoughly() {
        #expect(budapest.latitude == 47.5 && budapest.longitude == 19.0)
    }

    @Test func darknessStandsInItsPlaceInTheEvening() throws {
        let night = Night(date: "2026-12-31", bedtime: "00:35", wakeup: "07:10", totalMin: 371)
        let b = NightBefore(says: "", items: [item("load", nil), item("alcohol", nil), item("meal", "13:10"), item("training", "20:40"),
                                              item("pulse", nil), item("bedtime", "00:35")])
        let out = b.addingDusk(night, place: budapest, calendar: calendar)
        #expect(out.items.map(\.kind) == ["load", "alcohol", "meal", "dusk", "training", "pulse", "bedtime"])
        let dusk = try #require(out.items.first { $0.kind == "dusk" })
        #expect(dusk.text == "Ekkor lett sötét nálad, körülbelül 8\u{a0}órával lefekvés előtt.")
        #expect(!dusk.notable)
        #expect(out.notableCount == 0)
    }

    @Test func withoutTimedThingsItStandsBeforeThePulseAndTheBedtime() {
        let night = Night(date: "2026-12-31", bedtime: "23:05", wakeup: "06:10", totalMin: 400)
        let b = NightBefore(says: "", items: [item("load", nil), item("pulse", nil), item("bedtime", "23:05")])
        #expect(b.addingDusk(night, place: budapest, calendar: calendar).items.map(\.kind) == ["load", "dusk", "pulse", "bedtime"])
        let bare = NightBefore(says: "", items: [item("bedtime", "23:05")])
        #expect(bare.addingDusk(night, place: budapest, calendar: calendar).items.map(\.kind) == ["dusk", "bedtime"])
    }

    @Test func inSummerItCanStillBeLightAtBedtime() {
        let night = Night(date: "2026-06-22", bedtime: "21:00", wakeup: "05:10", totalMin: 440)
        let b = NightBefore(says: "", items: [item("training", "19:00"), item("bedtime", "21:00")])
        let out = b.addingDusk(night, place: budapest, calendar: calendar)
        #expect(out.items.map(\.kind) == ["training", "bedtime", "dusk"])
        #expect(out.items.last?.text == "Lefekvéskor még világos volt.")
    }

    /// A night without its times, or a place the sun does not leave, changes nothing.
    @Test func whatCannotBeKnownIsLeftOut() {
        let b = NightBefore(says: "x", items: [item("load", nil)])
        #expect(b.addingDusk(Night(date: "2026-12-31", totalMin: 400), place: budapest, calendar: calendar) == b)
        let north = NightPlace(latitude: 65, longitude: 25)
        #expect(b.addingDusk(Night(date: "2026-06-22", bedtime: "23:00", wakeup: "06:00", totalMin: 400), place: north, calendar: calendar) == b)
    }

    @Test func lengthsAreSaidInHungarian() {
        #expect(unparted("5 ütéssel, 23:30-kor, 0,7 litert és 1 óra 20 perc 3.") == "5\u{a0}ütéssel, 23:30-kor, 0,7\u{a0}litert és 1\u{a0}óra 20\u{a0}perc 3.")
        #expect(NightBefore.by(510) == "8 óra 30 perccel" && NightBefore.by(180) == "3 órával" && NightBefore.by(40) == "40 perccel")
        #expect(NightBefore.about(477) == "körülbelül 8 órával" && NightBefore.about(200) == "körülbelül 3 óra 30 perccel" && NightBefore.about(47) == "47 perccel")
    }
}
