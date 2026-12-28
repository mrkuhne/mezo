import Foundation
import Testing
@testable import BoopCore

/// Invented, real-looking payloads ("például") — never the owner's text.
enum DRFixtures {
    static let scored = #"""
    {"date":"2026-12-08","state":"scored","score":81,"base":79,"adjustment":{"delta":2,"reason":"x"},
     "narrative":["Jó nap volt. Megvolt az edzés, és a tányér is rendben volt.","Egy dolog lóg ki: későn feküdtél. Ma este ez a legjobb befektetés."],
     "highlights":[{"kind":"win","label":"Megvolt az edzés"},{"kind":"key","label":"Késő lefekvés"},{"kind":"pattern","label":"Harmadik jó hét"},{"kind":"win","label":"81 pont"}],
     "dimensions":[]}
    """#
    static let thin = #"{"date":"2026-12-07","state":"thin","narrative":[],"dimensions":[]}"#
    static let scoredNoProse = #"{"date":"2026-12-08","state":"scored","narrative":[],"dimensions":[]}"#
    static let oneParagraph = #"{"date":"2026-12-06","state":"scored","narrative":["Nyugodt nap volt"],"dimensions":[]}"#
}

@Suite("Boop a napról — the day review")
struct DayReviewTests {
    static func client(_ stub: StubTransport) -> DayReviewClient {
        DayReviewClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    static func decode(_ json: String) throws -> DayReviewWire {
        try JSONDecoder().decode(DayReviewWire.self, from: Data(json.utf8))
    }

    @Test func scoredDaySplitsIntoTwoPartsAndKeepsNoScore() throws {
        let r = try #require(DayReview(try Self.decode(DRFixtures.scored)))
        #expect(r.good.hasPrefix("Jó nap volt."))
        #expect(r.next?.hasPrefix("Egy dolog lóg ki") == true)
        #expect(r.preview == "Jó nap volt.")
        // the chip that talks about points is dropped (#213), the rest keep their tone
        #expect(r.chips.map(\.label) == ["Megvolt az edzés", "Késő lefekvés", "Harmadik jó hét"])
        #expect(r.chips.map(\.tone) == [.good, .watch, .neutral])
    }

    @Test func dayWithoutProseHasNoReview() throws {
        #expect(DayReview(try Self.decode(DRFixtures.thin)) == nil)
        #expect(DayReview(DayReviewWire(date: "2026-12-05", state: "scored", narrative: ["  "])) == nil)
    }

    @Test func oneParagraphHasNoSecondPartAndPreviewIsTheWholeSentence() throws {
        let r = try #require(DayReview(try Self.decode(DRFixtures.oneParagraph)))
        #expect(r.next == nil)
        #expect(r.preview == "Nyugodt nap volt")
    }

    @Test @MainActor func storeServesTheCacheOfflineAndSkipsToday() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let cache = ServerCache(directory: dir)
        let now = ISO8601DateFormatter().date(from: "2026-12-09T08:00:00Z")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!

        let online = StubTransport()
        online.on("getDayEvaluation", .json(200, DRFixtures.scored))
        let first = DayReviewStore(client: Self.client(online), cache: cache, clock: { now }, calendar: cal)
        #expect(first.yesterday == "2026-12-08")
        await first.load("2026-12-08")
        #expect(first.review(for: "2026-12-08")?.preview == "Jó nap volt.")
        await first.load("2026-12-09")              // today: no call (the stub would record an unscripted one)
        #expect(first.review(for: "2026-12-09") == nil)

        let offline = StubTransport()
        offline.on("getDayEvaluation", .fail(URLError(.notConnectedToInternet)))
        let second = DayReviewStore(client: Self.client(offline), cache: cache, clock: { now }, calendar: cal)
        await second.load("2026-12-08")
        #expect(second.review(for: "2026-12-08")?.chips.count == 3)
    }

    /// An old day keeps the text it was written with; the first ones still counted points.
    @Test func aParagraphThatCountsPointsIsNotShown() {
        let mixed = DayReviewWire(date: "2026-09-10", state: "scored", narrative: ["Jó nap volt, 82 pont.", "Feküdj le időben."])
        #expect(DayReview(mixed)?.good == "Feküdj le időben.")
        #expect(DayReview(DayReviewWire(date: "2026-09-10", state: "scored", narrative: ["A nap 82 pontot ért."])) == nil)
    }

    @Test @MainActor func aDayThatLostItsTextIsCleared() async throws {
        let now = ISO8601DateFormatter().date(from: "2026-12-09T08:00:00Z")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let stub = StubTransport()
        stub.on("getDayEvaluation", .json(200, DRFixtures.thin))
        let store = DayReviewStore(client: Self.client(stub), cache: nil, clock: { now }, calendar: cal)
        await store.load("2026-12-07")
        #expect(store.review(for: "2026-12-07") == nil)
    }

    @Test func onlyScoreTalkIsDropped() {
        for s in ["81 pont", "Pontszám 74", "Két pontot vesztettél", "Alappont rendben"] {
            #expect(DayReview.mentionsPoints(s), "\(s)")
        }
        for s in ["Pontos lefekvés", "Pontosan időben", "Időpont tartva", "Megvolt az edzés"] {
            #expect(!DayReview.mentionsPoints(s), "\(s)")
        }
    }

    @Test @MainActor func aMomentaryServerMissKeepsTheTextAndAsksAgain() async throws {
        let now = ISO8601DateFormatter().date(from: "2026-12-09T08:00:00Z")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let stub = StubTransport()
        stub.on("getDayEvaluation", .json(200, DRFixtures.scored))
        stub.on("getDayEvaluation", .json(200, DRFixtures.scoredNoProse))
        stub.on("getDayEvaluation", .json(200, DRFixtures.scored))
        let store = DayReviewStore(client: Self.client(stub), cache: nil, clock: { now }, calendar: cal)
        await store.load("2026-12-08")
        await store.load("2026-12-08", force: true)   // the model failed this time: the text stays
        #expect(store.review(for: "2026-12-08")?.preview == "Jó nap volt.")
        await store.load("2026-12-08")                // no pause after a miss: asked again at once
        #expect(store.review(for: "2026-12-08") != nil)
    }
}
