import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.480: Keretem's day — what today earns, yesterday's credit, the week toward its bonus.
@MainActor
struct CreditDayTests {
    static let dayJSON = #"""
    {"date":"2026-12-19","todayTenths":3,"maxTenths":10,"yesterdayTenths":8,"neutral":false,
     "items":[{"key":"chain-morning","tenths":1,"status":"done","detail":"kész"},
              {"key":"chain-evening","tenths":1,"status":"open","detail":"még nincs kész"},
              {"key":"checkins","tenths":2,"status":"open","detail":"2 / 4 megvan"},
              {"key":"food","tenths":2,"status":"open","detail":"kalória ±10 %, fehérje a célig · éjjel dől el"},
              {"key":"training","tenths":2,"status":"done","detail":"1 / 1 kész"},
              {"key":"something-new","tenths":1,"status":"open","detail":"x"},
              {"key":"perfect-day","tenths":2,"status":"open","detail":"ha minden megvan, ami mára tervezve volt"}],
     "week":[{"date":"2026-12-14","state":"perfect"},{"date":"2026-12-15","state":"perfect"},
             {"date":"2026-12-16","state":"short"},{"date":"2026-12-17","state":"perfect"},
             {"date":"2026-12-18","state":"neutral"},{"date":"2026-12-19","state":"today"},
             {"date":"2026-12-20","state":"ahead"}],
     "weekPerfectDays":3,"weekNeededDays":5,"weekBonusTenths":10,"weekNeutralDays":1}
    """#

    static func day(_ json: String = dayJSON) throws -> CreditDay {
        try PlanJSON.decoder.decode(CreditDay.self, from: Data(json.utf8))
    }

    @Test func rowsKeepTheKnownItemsInOrderAndLeaveThePerfectDayApart() throws {
        let d = try Self.day()
        let rows = KeretemNapLabels.rows(d)
        #expect(rows.map(\.title) == ["Reggeli lánc", "Esti lánc", "Check-in", "Étel a célon", "Tervezett edzés"])
        #expect(rows[1].detail == "ma este, lefekvésig")
        #expect(KeretemNapLabels.perfectDay(d)?.status == "open")
    }

    @Test func eachRowReadsAloudInOneSentence() throws {
        let rows = KeretemNapLabels.rows(try Self.day())
        #expect(KeretemNapLabels.spoken(rows[0]) == "Reggeli lánc, kész, plusz 0,1 kredit")
        #expect(KeretemNapLabels.spoken(rows[2]) == "Check-in, 2 / 4 megvan, még nyitott, plusz 0,2 kredit")
    }

    @Test func theWeekLineSaysHowManyAreStillNeeded() throws {
        let d = try Self.day()
        #expect(KeretemNapLabels.weekLine(d) == ("3 tökéletes nap", " · még 2 kell a heti +1,0 kredithez"))
        #expect(KeretemNapLabels.neutralNote(d) == "Egy kímélő nap nem számít bele.")
    }

    @Test func aWeekAlreadyMadeAndAWeekOutOfReach() throws {
        let made = try Self.day(Self.dayJSON.replacingOccurrences(of: #""weekPerfectDays":3"#, with: #""weekPerfectDays":5"#))
        #expect(KeretemNapLabels.weekLine(made).rest == " · megvan, hétfőn jön a +1,0 kredit")
        let lost = try Self.day(Self.dayJSON.replacingOccurrences(of: #""weekNeededDays":5"#, with: #""weekNeededDays":6"#))
        #expect(KeretemNapLabels.weekLine(lost).rest == " · ezen a héten már nem jön össze a +1,0")
    }

    @Test func storeReadsTheDayAndKeepsItOffline() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let cache = ServerCache(directory: dir)
        let stub = StubTransport()
        stub.on("getCreditDay", .json(200, Self.dayJSON))
        stub.on("getCreditDay", .fail(URLError(.notConnectedToInternet)))
        let raw = RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "t" })
        let first = CreditStore(client: CreditClient(raw: raw), cache: cache)
        await first.refreshDay(today: "2026-12-19")
        #expect(first.day?.todayTenths == 3)
        let relaunched = CreditStore(client: CreditClient(raw: raw), cache: cache)
        await relaunched.refreshDay(today: "2026-12-19")
        #expect(relaunched.day?.yesterdayTenths == 8)
        #expect(relaunched.dayFailed == false)
    }
}
