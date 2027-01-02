import Foundation
import Testing
@testable import BoopCore

private let tudasNow = ISO8601DateFormatter().date(from: "2026-12-10T12:00:00Z")!

@MainActor
struct TudasStoreTests {
    static let facts = """
    [{"id":"f1","factText":"Korán kelsz.","category":"life","source":"chat","createdAt":"2026-11-01T06:00:00Z"},
     {"id":"f2","factText":"Fáj a térd.","category":"health","source":"chat","createdAt":"2026-11-02T06:00:00Z"}]
    """

    static func stubbed(_ stub: StubTransport, facts: String = facts, people: String = #"{"persons":[]}"#) {
        stub.on("listFacts", .json(200, facts))
        stub.on("getPeopleBootstrap", .json(200, people))
        stub.on("getKnowledgePortrait", .json(200, #"{"text":"Korán kelő vagy.","groups":[]}"#))
        stub.on("getFactUsage", .json(200, "[]"))
    }

    static func store(_ stub: StubTransport, cache: ServerCache? = nil) -> TudasStore {
        TudasStore(client: TudasClientTests.client(stub), cache: cache, clock: { tudasNow })
    }

    static func tempCache() -> ServerCache {
        ServerCache(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    }

    @Test func cacheShowsFirstThenOfflineKeepsItReadOnly() async {
        let cache = Self.tempCache()
        let online = StubTransport(); Self.stubbed(online)
        let first = Self.store(online, cache: cache)
        await first.load()
        #expect(first.page?.factCount == 2 && first.state == .ready)

        let offline = StubTransport()
        for op in ["listFacts", "getPeopleBootstrap", "getKnowledgePortrait", "getFactUsage"] {
            offline.on(op, .fail(URLError(.notConnectedToInternet)))
        }
        let second = Self.store(offline, cache: cache)
        await second.load()
        #expect(second.page?.portrait == "Korán kelő vagy.")
        #expect(second.state == .offline)
        #expect(second.canWrite == false)
    }

    @Test func portraitFailureStillBuildsPage() async {
        let stub = StubTransport()
        stub.on("listFacts", .json(200, Self.facts))
        stub.on("getPeopleBootstrap", .json(200, #"{"persons":[]}"#))
        stub.on("getKnowledgePortrait", .status(500))
        stub.on("getFactUsage", .status(404))
        let s = Self.store(stub)
        await s.load()
        #expect(s.page?.factCount == 2)
        #expect(s.page?.portrait == nil)
        #expect(s.page?.hasUsage == false)
    }

    @Test func forgetHidesThenCommits() async {
        let stub = StubTransport(); Self.stubbed(stub)
        let s = Self.store(stub)
        await s.load()
        s.forget(factID: "f1")
        #expect(s.page?.factCount == 1)
        #expect(!stub.ops.contains("forgetFact"))
        stub.on("forgetFact", .status(204))
        await s.commitPendingForgets()
        #expect(stub.ops.filter { $0 == "forgetFact" }.count == 1)
        #expect(s.page?.factCount == 1)
        #expect(!s.hasPendingForgets)
    }

    @Test func undoRestoresWithoutRequest() async {
        let stub = StubTransport(); Self.stubbed(stub)
        let s = Self.store(stub)
        await s.load()
        s.forget(factID: "f2")
        s.undoForget(factID: "f2")
        await s.commitPendingForgets()
        #expect(s.page?.factCount == 2)
        #expect(!stub.ops.contains("forgetFact"))
    }

    static let withHistory = """
    [{"id":"f1","factText":"Napi két tea.","category":"fuel","source":"chat","createdAt":"2026-11-01T06:00:00Z","ended":false,
      "history":[{"text":"Napi három tea.","until":"2026-11-28","how":"edited"},{"text":"Napi négy tea.","until":"2026-10-02","how":"corrected"}]}]
    """

    static func earlier(_ s: TudasStore) -> [String]? { s.page?.topics.first?.groups.first?.facts.first?.earlier.map(\.text) }

    /// mezo-r36n9.485.32: one earlier wording is hidden at once, sent after the undo window, and the fact stays.
    @Test func forgetWordingHidesOnlyThatRowThenCommits() async throws {
        let stub = StubTransport(); Self.stubbed(stub, facts: Self.withHistory)
        let s = Self.store(stub)
        await s.load()
        s.forgetWording(factID: "f1", text: "Napi három tea.")
        #expect(Self.earlier(s) == ["Napi négy tea."])
        #expect(s.page?.factCount == 1 && s.hasPendingForgets)
        #expect(!stub.ops.contains("forgetFactVersion"))
        stub.on("forgetFactVersion", .status(204))
        await s.commitPendingForgets()
        #expect(stub.ops.filter { $0 == "forgetFactVersion" }.count == 1)
        #expect(!stub.ops.contains("forgetFact"))
        #expect(!s.hasPendingForgets)
        Self.stubbed(stub, facts: Self.withHistory)   // a read the server answered earlier must not bring it back
        await s.load(force: true)
        #expect(Self.earlier(s) == ["Napi négy tea."])
    }

    /// A read answered before the forget must not put the sentence back on the disk either.
    @Test func aStaleReadNeverCachesAForgottenWording() async {
        let cache = Self.tempCache()
        let stub = StubTransport(); Self.stubbed(stub, facts: Self.withHistory)
        let s = Self.store(stub, cache: cache)
        await s.load()
        stub.on("forgetFactVersion", .status(204))
        s.forgetWording(factID: "f1", text: "Napi három tea.")
        await s.commitPendingForgets()
        Self.stubbed(stub, facts: Self.withHistory)
        await s.load(force: true)
        let offline = StubTransport()
        for op in ["listFacts", "getPeopleBootstrap", "getKnowledgePortrait", "getFactUsage"] { offline.on(op, .fail(URLError(.notConnectedToInternet))) }
        let next = Self.store(offline, cache: cache)
        await next.load()
        #expect(Self.earlier(next) == ["Napi négy tea."])
    }

    @Test func undoWordingRestoresWithoutRequest_andAFailedOneComesBack() async {
        let stub = StubTransport(); Self.stubbed(stub, facts: Self.withHistory)
        let s = Self.store(stub)
        await s.load()
        s.forgetWording(factID: "f1", text: "Napi három tea.")
        s.undo(.wording(factID: "f1", text: "Napi három tea."))
        await s.commitPendingForgets()
        #expect(Self.earlier(s)?.count == 2)
        #expect(!stub.ops.contains("forgetFactVersion"))
        stub.on("forgetFactVersion", .status(500))
        s.forgetWording(factID: "f1", text: "Napi négy tea.")
        await s.commitPendingForgets()
        #expect(Self.earlier(s)?.count == 2 && !s.hasPendingForgets)
        stub.on("forgetFactVersion", .status(404))   // already gone on the server
        s.forgetWording(factID: "f1", text: "Napi négy tea.")
        await s.commitPendingForgets()
        #expect(Self.earlier(s) == ["Napi három tea."])
    }

    @Test func confirmIsOptimisticAndRollsBack() async {
        let stub = StubTransport(); Self.stubbed(stub)
        let s = Self.store(stub)
        await s.load()
        #expect(s.page?.reviewQueue.count == 2)
        stub.on("confirmFact", .status(500))
        let ok = await s.confirm(factID: "f1")
        #expect(!ok)
        #expect(s.page?.reviewQueue.count == 2)
        stub.on("confirmFact", .json(200, #"{"id":"f1","factText":"Korán kelsz.","category":"life","source":"chat","reinforcementCount":1,"ownerConfirmedAt":"2026-12-10T12:00:00Z"}"#))
        #expect(await s.confirm(factID: "f1"))
        #expect(s.page?.reviewQueue.map(\.fact.id) == ["f2"])
    }

    /// mezo-r36n9.485.25: an ended fact returns to its group; a refusal leaves it where it was and says why.
    @Test func reopenBringsAnEndedFactBack() async {
        let stub = StubTransport()
        Self.stubbed(stub, facts: #"[{"id":"x1","factText":"Kedden úszol.","category":"train","source":"chat","ended":true,"validTo":"2026-10-31","endedHow":"closed","canReopen":true}]"#)
        let s = Self.store(stub)
        await s.load()
        #expect(s.page?.endedRefs.first?.fact.canReopen == true)
        stub.on("reopenFact", .status(409))
        #expect(await s.reopen(factID: "x1") == "Ezt most is tudom rólad, egy másik tényként.")
        #expect(s.page?.endedRefs.count == 1)
        stub.on("reopenFact", .json(200, #"{"id":"x1","factText":"Kedden úszol.","category":"train","source":"chat","ended":false}"#))
        #expect(await s.reopen(factID: "x1") == nil)
        #expect(s.page?.endedRefs.isEmpty == true && s.page?.factCount == 1)
    }

    static let annaPeople = #"""
    {"mentions":[],"persons":[{"id":"p1","name":"Anna","facts":[{"id":"n1","personId":"p1","factText":"Kedden úszik.","active":true}],
      "letGoFacts":[{"id":"g1","personId":"p1","factText":"Hétfőn úszik.","active":false,"retiredAt":"2026-11-28T12:00:00Z","retiredHow":"replaced","replacedByText":"Kedden úszik."}]}]}
    """#

    /// mezo-r36n9.485.52: „Megint igaz” on what Atlas let go about a person; the newer fact stays beside it.
    @Test func reopenBringsALetGoPersonFactBack() async {
        let stub = StubTransport(); Self.stubbed(stub, facts: "[]", people: Self.annaPeople)
        let s = Self.store(stub)
        await s.load()
        #expect(s.page?.endedRefs.first?.fact.personName == "Anna")
        stub.on("restorePersonFact", .status(409))
        #expect(await s.reopen(factID: "g1", personID: "p1") == "Ezt most is tudom, vagy közben elfelejtetted velem.")
        #expect(s.page?.endedRefs.count == 1)
        stub.on("restorePersonFact", .json(200, #"{"id":"g1","personId":"p1","factText":"Hétfőn úszik.","active":true}"#))
        #expect(await s.reopen(factID: "g1", personID: "p1") == nil)
        #expect(stub.sent.last?.path == "/api/people/p1/facts/g1/restore")
        #expect(s.page?.endedRefs.isEmpty == true)
        #expect(s.page?.people.first?.facts.map(\.text) == ["Hétfőn úszik.", "Kedden úszik."])
    }

    /// „Most ezt tudom: …” never repeats what he has just forgotten, and follows his own correction.
    @Test func theLineAboutTheNewerFactFollowsIt() async {
        let stub = StubTransport(); Self.stubbed(stub, facts: "[]", people: Self.annaPeople)
        stub.on("undoPersonFact", .status(204))
        stub.on("updatePersonFact", .json(200, #"{"id":"n1","personId":"p1","factText":"Szerdán úszik.","active":true}"#))
        let s = Self.store(stub)
        await s.load()
        #expect(await s.editPersonFact(personID: "p1", factID: "n1", text: "Szerdán úszik.") == nil)
        #expect(s.page?.endedRefs.first?.fact.replacedByText == "Szerdán úszik.")
        s.forget(factID: "n1", personID: "p1")
        #expect(s.page?.endedRefs.first?.fact.replacedByText == nil)
        s.undoForget(factID: "n1")
        #expect(s.page?.endedRefs.first?.fact.replacedByText == "Szerdán úszik.")
        s.forget(factID: "n1", personID: "p1")
        await s.commitPendingForgets()
        #expect(s.page?.endedRefs.count == 1 && s.page?.endedRefs.first?.fact.replacedByText == nil)
    }

    @Test func forgettingALetGoPersonFactGoesToTheServerAndStaysGone() async {
        let stub = StubTransport(); Self.stubbed(stub, facts: "[]", people: Self.annaPeople)
        stub.on("undoPersonFact", .status(204))
        let s = Self.store(stub)
        await s.load()
        s.forget(factID: "g1", personID: "p1")
        #expect(s.page?.endedRefs.isEmpty == true)
        s.undoForget(factID: "g1")
        #expect(s.page?.endedRefs.count == 1)
        s.forget(factID: "g1", personID: "p1")
        await s.commitPendingForgets()
        #expect(stub.ops.contains("undoPersonFact"))
        Self.stubbed(stub, facts: "[]", people: Self.annaPeople)
        await s.load()   // a read answered earlier must not bring it back
        #expect(s.page?.endedRefs.isEmpty == true)
    }

    @Test func editErrorReturnsMessage() async {
        let stub = StubTransport(); Self.stubbed(stub)
        let s = Self.store(stub)
        await s.load()
        stub.on("updateFact", .status(400))
        let line = await s.edit(factID: "f1", text: "x")
        #expect(line?.contains("500 betű") == true)
        #expect(await s.edit(factID: "f1", text: "   ") == "Írj be valamit.")
    }
}

@MainActor
struct TudasStoreRaceTests {
    @Test func forgottenFactStaysGoneAfterAnOlderLoad() async {
        let stub = StubTransport(); TudasStoreTests.stubbed(stub)
        let s = TudasStoreTests.store(stub)
        await s.load()
        s.forget(factID: "f1")
        stub.on("forgetFact", .status(204))
        await s.commitPendingForgets()
        // a load the server answered before the DELETE still lists f1
        TudasStoreTests.stubbed(stub)
        await s.load(force: true)
        #expect(s.page?.factCount == 1)
    }

    @Test func personFactGoneAfterNotFound() async {
        let stub = StubTransport()
        stub.on("listFacts", .json(200, TudasStoreTests.facts))
        stub.on("getPeopleBootstrap", .json(200, #"{"persons":[{"id":"p","name":"Anna","facts":[{"id":"x","personId":"p","factText":"Vega."}]}]}"#))
        stub.on("getKnowledgePortrait", .json(200, #"{"text":null,"groups":[]}"#))
        stub.on("getFactUsage", .json(200, "[]"))
        let s = TudasStoreTests.store(stub)
        await s.load()
        s.forget(factID: "x", personID: "p")
        stub.on("undoPersonFact", .status(404))
        await s.commitPendingForgets()
        #expect(s.page?.people.first?.facts.isEmpty == true)
    }

    @Test func serverErrorWithCacheKeepsWrites() async {
        let stub = StubTransport(); TudasStoreTests.stubbed(stub)
        let s = TudasStoreTests.store(stub)
        await s.load()
        for op in ["listFacts", "getPeopleBootstrap", "getKnowledgePortrait", "getFactUsage"] { stub.on(op, .status(500)) }
        await s.load(force: true)
        #expect(s.canWrite)
        #expect(s.state == .failed)
    }
}
