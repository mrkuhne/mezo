import Foundation
import Testing
@testable import BoopCore

/// The evidence behind a pattern as it arrives from the server, and what the phone keeps of it (mezo-r36n9.599).
@MainActor
struct AHetedObservationReadTests {
    static let answer = """
    {"basis":"days","need":2,"paired":4,"strong":true,"effectWord":"rövidebb alvás","causeLabel":"Feszültebb nap után",
     "otherLabel":"Nyugodtabb nap után","since":"2026-11-04","trend":[0.5,null,0.8],"reasoning":"Ok.","alternative":"",
     "method":["Egy.","Kettő."],"missing":null,"later":{"a":1},
     "days":[{"date":"2026-12-01","cause":true,"effect":true},{"cause":true},{"date":"2026-12-02","cause":false,"effect":null},
             {"date":"2026-12-03","cause":false,"effect":true}],
     "examples":[{"date":"2026-12-01","lines":[{"icon":"mind","text":"Stressz: 9/10"},{"icon":"sleep","text":"Alvás másnap: 6 óra"}]},
                 {"lines":[]},{"date":"2026-12-03","lines":[{"icon":"holnapi","text":"Valami"}]}]}
    """

    private static func cache() -> ServerCache {
        ServerCache(directory: FileManager.default.temporaryDirectory.appendingPathComponent("obs-\(UUID().uuidString)"))
    }

    private static func store(_ stub: StubTransport, cache: ServerCache?) -> AHetedStore {
        AHetedStore(client: AHetedClient(raw: AHetedStoreTests.raw(stub)), tudas: nil, cache: cache, flagsURL: nil,
                    clock: { AHetedStoreTests.now }, calendar: AHetedLogicTests.cal, hold: .milliseconds(30))
    }

    @Test func theAnswerIsReadLeniently() async throws {
        let stub = StubTransport(); stub.on("getPatternObservation", .json(200, Self.answer))
        let o = try #require(await Self.store(stub, cache: nil).observation("p1"))
        #expect(stub.sent.first?.path == "/api/companion/pattern/p1/observation")
        #expect(o.basis == .days && o.need == 2 && o.paired == 4 && o.strong)
        #expect(o.days.map(\.date) == ["2026-12-01", "2026-12-02", "2026-12-03"])   // the day without a date is left out
        #expect(o.counted == 2 && o.supporting == 1)
        #expect(o.compare.map(\.label) == ["Feszültebb nap után", "Nyugodtabb nap után"])
        #expect(o.examples.map(\.date) == ["2026-12-01", "2026-12-03"])
        #expect(o.examples[0].lines.map(\.symbol) == ["brain", "bed.double.fill"])
        #expect(o.examples[1].lines.map(\.symbol) == ["sparkle"])                    // a kind this version does not know
        #expect(o.trend == [0.5, nil, 0.8])
        #expect(o.alternative == nil && o.missing == nil && o.method.count == 2)
    }

    @Test func aPatternReadFromHisEntriesHasNothingToCount() async throws {
        let stub = StubTransport()
        stub.on("getPatternObservation", .json(200, #"{"basis":"notes","need":0,"strong":false,"days":[],"examples":[],"trend":[],"method":[]}"#))
        let o = try #require(await Self.store(stub, cache: nil).observation("p1"))
        #expect(o.basis == .notes && o.stage == .guess && !o.collecting && !o.hasDoors(beyond: nil))
    }

    @Test func theLastReadIsKeptAndAFailedOneClosesNothing() async throws {
        let cache = Self.cache()
        let stub = StubTransport(); stub.on("getPatternObservation", .json(200, Self.answer))
        let s = Self.store(stub, cache: cache)
        #expect(await s.cachedObservation("p1") == nil)
        let fresh = await s.observation("p1")
        #expect(await s.cachedObservation("p1") == fresh)
        #expect(await s.cachedObservation("p2") == nil)

        let away = StubTransport(); away.on("getPatternObservation", .fail(URLError(.notConnectedToInternet)))
        let later = Self.store(away, cache: cache)
        #expect(await later.observation("p1") == nil)
        #expect(!later.offline)   // a slow or lost read here must not close the answers of the whole week
        #expect(await later.cachedObservation("p1") == fresh)

        away.on("getPatternObservation", .json(200, Self.answer))
        later.offline = true
        #expect(await later.observation("p1") != nil)
        #expect(!later.offline)
    }

    @Test func aPatternThatIsGoneTakesItsCopyWithIt() async {
        let cache = Self.cache()
        let stub = StubTransport(); stub.on("getPatternObservation", .json(200, Self.answer))
        let s = Self.store(stub, cache: cache)
        _ = await s.observation("p1")
        stub.on("getPatternObservation", .status(404))
        #expect(await s.observation("p1") == nil)
        #expect(await s.cachedObservation("p1") == nil)
    }

    @Test func aServerErrorIsNotOffline() async {
        let stub = StubTransport(); stub.on("getPatternObservation", .status(500))
        let s = Self.store(stub, cache: nil)
        #expect(await s.observation("p1") == nil)
        #expect(!s.offline)
    }
}
