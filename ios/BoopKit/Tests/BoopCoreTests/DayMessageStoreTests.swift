import Foundation
import Testing
@testable import BoopCore

/// The live side of Atlas's messages (`mezo-r36n9.574`). Invented texts („például"), never the owner's.
@Suite("Atlas's messages of the day — the store")
@MainActor struct DayMessageStoreTests {
    nonisolated static func json(_ date: String, _ parts: [String], days: [String]) -> String {
        let list = parts.map { #"{"part":"\#($0)","title":"Cím \#($0)","lead":"Egy mondat.","body":["Szöveg."],"generatedAt":"2026-12-28T07:40:00Z"}"# }
        return #"{"date":"\#(date)","messages":[\#(list.joined(separator: ","))],"days":[\#(days.map { "\"\($0)\"" }.joined(separator: ","))]}"#
    }

    private final class Time: @unchecked Sendable { var now = ISO8601DateFormatter().date(from: "2026-12-28T08:00:00Z")! }
    private let time = Time()

    private func store(_ stub: StubTransport, cache: ServerCache? = nil) -> DayMessageStore {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let raw = RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" })
        return DayMessageStore(client: DayMessageClient(raw: raw), cache: cache, clock: { [time] in time.now }, calendar: cal)
    }

    private func folder() -> ServerCache {
        ServerCache(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    }

    @Test func readsTheDayAndItsLookBack() async {
        let stub = StubTransport()
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", ["morning", "midday"], days: ["2026-12-09", "2026-12-28"])))
        let s = store(stub)
        #expect(s.state(of: "2026-12-28") == .loading)
        await s.load("2026-12-28")
        #expect(s.state(of: "2026-12-28") == .ready)
        #expect(s.messages.lead(on: "2026-12-28")?.part == .midday)
        #expect(s.messages.lead(on: "2026-12-28")?.lead == "Egy mondat.")
        // a day it knows only from the list is a stop of the way back, before its text is read
        #expect(s.messages.day(before: "2026-12-28") == "2026-12-09")
        #expect(s.messages.messages(on: "2026-12-09").isEmpty)
        #expect(s.state(of: "2026-12-09") == .loading)
    }

    /// Not read is never „there is none".
    @Test func aFailedReadSaysSoAndIsAskedAgain() async {
        let stub = StubTransport()
        stub.on("getDailyMessages", .fail(URLError(.notConnectedToInternet)))
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", [], days: [])))
        let s = store(stub)
        await s.load("2026-12-28")
        #expect(s.state(of: "2026-12-28") == .failed)
        await s.load("2026-12-28")
        #expect(s.state(of: "2026-12-28") == .ready)
        #expect(s.messages.lead(on: "2026-12-28") == nil)
    }

    @Test func offlineShowsTheLastOnesAndWhatHeRead() async {
        let cache = folder(), online = StubTransport()
        online.on("getDailyMessages", .json(200, Self.json("2026-12-28", ["morning"], days: ["2026-12-28"])))
        let first = store(online, cache: cache)
        await first.load("2026-12-28")
        #expect(first.isNew(first.messages.lead(on: "2026-12-28")!))
        await first.markRead(first.messages.lead(on: "2026-12-28")!)
        #expect(!first.isNew(first.messages.lead(on: "2026-12-28")!))

        let offline = StubTransport()
        offline.on("getDailyMessages", .fail(URLError(.notConnectedToInternet)))
        let second = store(offline, cache: cache)
        await second.load("2026-12-28")
        #expect(second.state(of: "2026-12-28") == .ready)
        let shown = second.messages.lead(on: "2026-12-28")!
        #expect(shown.title == "Cím morning")
        #expect(!second.isNew(shown))
    }

    @Test func aLaterMessageIsNewAgain() async {
        let stub = StubTransport()
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", ["morning"], days: ["2026-12-28"])))
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", ["morning", "midday"], days: ["2026-12-28"])))
        let s = store(stub)
        await s.load("2026-12-28")
        await s.markRead(s.messages.lead(on: "2026-12-28")!)
        await s.load("2026-12-28", force: true)
        #expect(s.isNew(s.messages.lead(on: "2026-12-28")!))
    }

    /// The live day is asked again soon (a message can come any time), a finished one stays.
    @Test func theLiveDayIsAskedAgainSoonerThanAFinishedOne() async {
        let stub = StubTransport()
        for _ in 0..<2 { stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", [], days: []))) }
        let s = store(stub)
        await s.load("2026-12-28")
        await s.load("2026-12-28")                 // at once again: no call
        time.now += DayMessageStore.reaskToday
        await s.load("2026-12-28")
        #expect(stub.ops.count == 2)
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-09", ["evening"], days: ["2026-12-09"])))
        await s.load("2026-12-09")
        time.now += 3 * DayMessageStore.reaskToday
        await s.load("2026-12-09")
        #expect(stub.ops.count == 3)
    }

    /// The answer to an earlier question comes last: the newer message stays.
    @Test func aSlowOldAnswerDoesNotCoverANewerMessage() async {
        let stub = StubTransport(), gate = StubGate()
        stub.on("getDailyMessages", .gatedJson(200, Self.json("2026-12-28", ["morning"], days: ["2026-12-28"]), gate: gate))
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", ["morning", "midday"], days: ["2026-12-28"])))
        let s = store(stub)
        let slow = Task { await s.load("2026-12-28") }
        await gate.reached()
        await s.load("2026-12-28", force: true)
        gate.open()
        await slow.value
        #expect(s.messages.lead(on: "2026-12-28")?.part == .midday)
    }

    /// A kind the app does not know is left out, the rest stays readable.
    @Test func anUnknownPartIsSkipped() async {
        let stub = StubTransport()
        stub.on("getDailyMessages", .json(200, Self.json("2026-12-28", ["night", "morning"], days: ["2026-12-28"])))
        let s = store(stub)
        await s.load("2026-12-28")
        #expect(s.messages.messages(on: "2026-12-28").map(\.part) == [.morning])
    }
}
