import Foundation
import Testing
@testable import BoopCore

/// The phone's word about a noticed movement (`mezo-r36n9.587`): once, by day, with its day and clock times.
struct MovementNoticeTests {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    func at(_ h: Int, _ m: Int, day: Int = 27) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))! }
    func movement(_ h: Int, _ m: Int, _ minutes: Int, day: Int = 27) -> DetectedMovement {
        DetectedMovement(start: at(h, m, day: day), end: at(h, m, day: day).addingTimeInterval(Double(minutes) * 60), guess: .other)
    }
    func notice(_ waiting: [DetectedMovement], told: [DetectedMovement] = [], now: Date? = nil) -> String? {
        MovementNotice.make(waiting: waiting, told: told.map(\.interval), now: now ?? at(16, 0), calendar: cal)?.body
    }

    @Test func itSaysTheDayAndTheClock() {
        #expect(notice([movement(14, 5, 70)]) == "Ma 14:05 és 15:15 között. Mi volt ez?")
        #expect(notice([movement(18, 0, 45, day: 26)], now: at(8, 0)) == "Tegnap 18:00 és 18:45 között. Mi volt ez?")
    }

    @Test func severalAreOneWord() {
        #expect(notice([movement(9, 0, 30), movement(14, 5, 70)])
                == "2 mozgásod vár rád, a legutóbbi ma 14:05 és 15:15 között. Mik voltak ezek?")
    }

    @Test func aToldOneIsNotToldAgainEvenWhenItsEndsMove() {
        let m = movement(14, 0, 60)
        #expect(notice([m], told: [m]) == nil)
        #expect(notice([movement(14, 5, 50)], told: [m]) == nil)          // the ring's own workout for the same time
        #expect(notice([movement(14, 0, 110)], told: [m]) == nil)         // later readings made it longer
        #expect(notice([m, movement(15, 10, 25)], told: [m])?.hasPrefix("2 mozgásod vár rád, a legutóbbi ma 15:10") == true)
        // an earlier one that arrived late: the word still names the latest
        #expect(notice([movement(9, 0, 30), m], told: [m])?.hasPrefix("2 mozgásod vár rád, a legutóbbi ma 14:00") == true)
        // the walk to the lift was told, the day on the slope was not
        #expect(notice([movement(9, 0, 240)], told: [movement(9, 0, 12)]) != nil)
        #expect(notice([]) == nil)
    }

    @Test func itIsQuietInTheEveningAndTellsItInTheMorning() {
        let m = movement(19, 0, 60)
        #expect(notice([m], now: at(20, 59)) != nil)
        #expect(notice([m], now: at(21, 0)) == nil)
        #expect(notice([m], now: at(7, 59, day: 28)) == nil)
        #expect(notice([m], now: at(8, 0, day: 28)) == "Tegnap 19:00 és 20:00 között. Mi volt ez?")
    }

    @Test func theBasisIsPerAccountAndSilentInKimeloModOrWhenOld() throws {
        let store = UserDefaults(suiteName: "MovementNoticeTests-\(UUID().uuidString)")!, user = UUID()
        let body = MovementDetector.Body(age: 40, restingHr: 60)
        MovementBasis(body: body, resting: false, savedAt: at(8, 0)).save(user, in: store)
        let read = try #require(MovementBasis.read(user, from: store))
        #expect(read.body(now: at(16, 0)) == body)
        #expect(read.body(now: at(8, 0).addingTimeInterval(15 * 86_400)) == nil)
        #expect(MovementBasis.read(UUID(), from: store) == nil)
        // the profile could not be read this time: his age did not go away
        MovementBasis(body: .init(age: nil, restingHr: 62), resting: false, savedAt: at(9, 0)).save(user, in: store)
        #expect(MovementBasis.read(user, from: store)?.body(now: at(16, 0)) == .init(age: 40, restingHr: 62))
        MovementBasis(body: body, resting: true, savedAt: at(8, 0)).save(user, in: store)
        #expect(MovementBasis.read(user, from: store)?.body(now: at(16, 0)) == nil)
    }

    @Test func toldAndAnsweredAreKeptApart() {
        let store = UserDefaults(suiteName: "MovementNoticeTests-\(UUID().uuidString)")!, user = UUID()
        let told = MovementAnswers(store: store, userId: user, kind: .told)
        told.add([movement(14, 0, 60)], now: at(16, 0))
        told.add([movement(14, 0, 60)], now: at(16, 0))
        #expect(told.intervals(now: at(16, 0)).count == 1)
        #expect(MovementAnswers(store: store, userId: user).intervals(now: at(16, 0)).isEmpty)
    }
}
