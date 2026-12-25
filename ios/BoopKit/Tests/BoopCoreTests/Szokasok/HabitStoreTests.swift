import Foundation
import Testing
@testable import BoopCore

final class SzTestClock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
struct HabitStoreTests {
    static let catalogJSON = """
    {"chains":[{"id":"c1","chainKey":"reggeli","title":"Reggeli lánc","daypart":"MORNING","position":0,"isActive":true,
      "defs":[{"id":"d1","habitKey":"feny","chainKey":"reggeli","position":0,"title":"Reggeli napfény","mode":"MANUAL",
               "metric":"manual","skillKey":"recovery","xp":8,"isActive":true},
              {"id":"d2","habitKey":"ebredes","chainKey":"reggeli","position":1,"title":"Ébredés időben","mode":"DERIVED",
               "metric":"sleep_wake_window","skillKey":"recovery","xp":8,"isActive":true}]}]}
    """
    static func dayJSON(_ date: String, feny: String = "pending") -> String {
        """
        {"date":"\(date)","habits":[{"id":"d1","key":"feny","chain":"reggeli","position":0,"title":"Reggeli napfény",
          "mode":"MANUAL","status":"\(feny)"},{"id":"d2","key":"ebredes","chain":"reggeli","position":1,
          "title":"Ébredés időben","mode":"DERIVED","status":"pending"}]}
        """
    }
    static let streaksJSON = #"{"chains":[{"chainKey":"reggeli","daypart":"MORNING","streakDays":3,"bestStreakDays":5,"forgivenThisWeek":false,"week":[]}]}"#

    static func client(_ stub: StubTransport) -> HabitClient {
        HabitClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }
    static func tempDir(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("szokasok-\(name)-\(UUID().uuidString)")
    }
    nonisolated static func local(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    static func script(_ stub: StubTransport, day: String, feny: String = "pending") {
        stub.on("getHabitCatalog", .json(200, catalogJSON))
        stub.on("getHabitDay", .json(200, dayJSON(day, feny: feny)))
        stub.on("getHabitStreaks", .json(200, streaksJSON))
    }

    final class OfflineSender: OutboxSender { func send(_ item: OutboxItem) async -> OutboxSendResult { .offline } }

    @Test func refreshShowsCacheFirst_thenFresh() async {
        let cache = ServerCache(directory: Self.tempDir("cache"))
        let now = Self.local(2026, 12, 11, 8)
        let online = StubTransport(); Self.script(online, day: "2026-12-11")
        let first = HabitStore(client: Self.client(online), cache: cache, clock: { now })
        await first.refresh()
        #expect(first.phase == .fresh && first.chains.first?.habits.count == 2)
        #expect(first.chains.first?.streak?.streakDays == 3)

        let offline = StubTransport()
        for op in ["getHabitCatalog", "getHabitDay", "getHabitStreaks"] { offline.on(op, .fail(URLError(.notConnectedToInternet))) }
        let second = HabitStore(client: Self.client(offline), cache: cache, clock: { now })
        await second.refresh()
        #expect(second.chains.first?.habits.first?.key == "feny")
        #expect(second.phase == .offline)
    }

    @Test func tickShowsAtOnce_andGoesOut() async {
        let stub = StubTransport(); Self.script(stub, day: "2026-12-11")
        stub.on("checkHabit", .status(204))
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { Self.local(2026, 12, 11, 8) })
        await store.refresh()
        await store.tick("feny")
        #expect(store.chain("reggeli")?.done == 1)
        #expect(store.lastTicked == "feny")
        #expect(stub.sent.last?.path == "/api/habit/feny/check")
        #expect(stub.sent.last?.body?.contains("2026-12-11") == true)
    }

    @Test func untickRollsBackOn409() async {
        let stub = StubTransport(); Self.script(stub, day: "2026-12-11", feny: "done")
        stub.on("uncheckHabit", .json(409, #"{"messages":[{"code":"HABIT_NOT_MANUAL"}]}"#))
        let outbox = Outbox(directory: Self.tempDir("outbox"), sender: OfflineSender())
        let store = HabitStore(client: Self.client(stub), cache: nil, outbox: outbox, clock: { Self.local(2026, 12, 11, 8) })
        await store.refresh()
        await store.untick("feny")
        #expect(store.chain("reggeli")?.habits.first?.status == .done)  // back to what the server holds
        #expect(store.errorLine != nil)
        #expect(await outbox.pending.isEmpty)  // a refusal is not queued to loop
    }

    @Test func offlineTickWaitsInTheOutbox() async {
        let stub = StubTransport(); Self.script(stub, day: "2026-12-11")
        stub.on("checkHabit", .fail(URLError(.notConnectedToInternet)))
        let outbox = Outbox(directory: Self.tempDir("outbox-off"), sender: OfflineSender())
        let store = HabitStore(client: Self.client(stub), cache: nil, outbox: outbox, clock: { Self.local(2026, 12, 11, 8) })
        await store.refresh()
        await store.tick("feny")
        #expect(store.chain("reggeli")?.done == 1 && store.errorLine == nil)
        let queued = await outbox.pending
        #expect(queued.count == 1 && queued.first?.kind == .habitTick)
        #expect(RitmusPayload.decode(HabitTickPayload.self, from: queued.first!.payload) == HabitTickPayload(key: "feny", day: "2026-12-11"))
    }

    @Test func todayKeyFollowsClock() async {
        let clock = SzTestClock(Self.local(2026, 12, 11, 23, 50))
        let stub = StubTransport()
        Self.script(stub, day: "2026-12-11"); Self.script(stub, day: "2026-12-12")
        stub.on("checkHabit", .status(204))
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { clock.now })
        await store.refresh()
        #expect(store.todayKey == "2026-12-11")
        clock.now = Self.local(2026, 12, 12, 0, 5)
        #expect(store.todayKey == "2026-12-12" && store.isStale)
        await store.tick("feny")  // refreshes first, then ticks the new day's row
        #expect(stub.sent.contains { $0.path == "/api/habit/day/2026-12-12" })
        #expect(stub.sent.last?.body?.contains("2026-12-12") == true)
    }
}

extension HabitStoreTests {
    @Test func yesterdayToggleTicksAndRollsBackOnRefusal() async {
        let stub = StubTransport()
        stub.on("getHabitDay", .json(200, Self.dayJSON("2026-12-10", feny: "missed")))
        stub.on("checkHabit", .status(204))
        stub.on("uncheckHabit", .json(409, #"{"messages":[{"code":"HABIT_BACKFILL_WINDOW"}]}"#))
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { Self.local(2026, 12, 11, 9) })
        await store.loadYesterday()
        #expect(store.yesterday == ["feny": .missed])  // the derived one is left out
        await store.toggleYesterday("feny")
        #expect(store.yesterday["feny"] == .done)
        #expect(stub.sent.last?.body?.contains("2026-12-10") == true)
        await store.toggleYesterday("feny")
        #expect(store.yesterday["feny"] == .done && store.errorLine != nil)
    }

    /// The page stayed open over midnight: its "Tegnap" rows are Thursday's, but "yesterday" is now Friday. A tap must
    /// not write Friday from what Thursday's row said — it reads Friday first.
    @Test func yesterdayToggleAfterMidnightDoesNotWriteTheNewYesterdayFromTheOldRows() async {
        let stub = StubTransport()
        stub.on("getHabitDay", .json(200, Self.dayJSON("2026-12-10", feny: "done")))
        stub.on("getHabitDay", .json(200, Self.dayJSON("2026-12-11", feny: "missed")))
        stub.on("checkHabit", .status(204))
        stub.on("uncheckHabit", .status(204))
        let clock = SzTestClock(Self.local(2026, 12, 11, 23))
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { clock.now })
        await store.loadYesterday()
        #expect(store.yesterday == ["feny": .done])          // Thursday
        clock.now = Self.local(2026, 12, 12, 7)
        await store.toggleYesterday("feny")
        #expect(!stub.ops.contains("uncheckHabit") && !stub.ops.contains("checkHabit"))
        #expect(store.yesterday == ["feny": .missed])        // Friday's own answer
    }

    /// The same, offline in the morning: Thursday's rows are not Friday's, so none are offered.
    @Test func yesterdayRowsOfAnEarlierDayAreDroppedWhenTheNewReadFails() async {
        let stub = StubTransport()
        stub.on("getHabitDay", .json(200, Self.dayJSON("2026-12-10", feny: "done")))
        stub.on("getHabitDay", .fail(URLError(.notConnectedToInternet)))
        let clock = SzTestClock(Self.local(2026, 12, 11, 23))
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { clock.now })
        await store.loadYesterday()
        clock.now = Self.local(2026, 12, 12, 7)
        await store.loadYesterday()
        #expect(store.yesterday.isEmpty)
    }
}

extension HabitStoreTests {
    static func fullCatalogJSON() -> String {
        let defs = (0..<5).map { i in
            #"{"id":"d\#(i)","habitKey":"h\#(i)","chainKey":"reggeli","position":\#(i),"title":"H\#(i)","mode":"MANUAL","metric":"manual","isActive":true}"#
        }.joined(separator: ",")
        return #"{"chains":[{"id":"c1","chainKey":"reggeli","title":"Reggeli lánc","daypart":"MORNING","position":0,"isActive":true,"defs":["# + defs + "]}]}"
    }

    @Test func saveCreatesThenRests_andClearsTheDraft() async {
        let stub = StubTransport()
        stub.on("getHabitCatalog", .json(200, Self.fullCatalogJSON()))
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        stub.on("updateHabitDef", .json(200, #"{"id":"d4","habitKey":"h4","chainKey":"reggeli","position":4,"title":"H4","mode":"MANUAL","metric":"manual","isActive":false}"#))
        stub.on("createHabitDef", .json(201, #"{"id":"d9","habitKey":"h9","chainKey":"reggeli","position":5,"title":"Víz","mode":"MANUAL","metric":"manual","isActive":true}"#))
        for op in ["getHabitCatalog", "getHabitDay", "getHabitStreaks"] { stub.on(op, .json(200, op == "getHabitCatalog" ? Self.fullCatalogJSON() : op == "getHabitDay" ? #"{"date":"2026-12-11","habits":[]}"# : #"{"chains":[]}"#)) }
        let drafts = HabitDraftStore(directory: Self.tempDir("drafts"))
        let store = HabitStore(client: Self.client(stub), cache: nil, drafts: drafts, clock: { Self.local(2026, 12, 11, 9) })
        await store.refresh()
        var d = HabitDraft(chainKey: "reggeli"); d.act = "Víz"; d.anchor = .habit("h3"); d.parkDefId = "d4"
        drafts.save(d)
        #expect(await store.save(d))
        let ops = stub.ops.filter { $0 == "updateHabitDef" || $0 == "createHabitDef" }
        #expect(ops == ["createHabitDef", "updateHabitDef"])      // nothing rests before the new one is in
        #expect(stub.sent.first { $0.op == "updateHabitDef" }?.body?.contains(#""isActive":false"#) == true)
        #expect(drafts.load() == nil)
    }

    /// A full morning chain, read `reads` times, and a draft that rests its last habit.
    static func fullChain(_ stub: StubTransport, reads: Int) -> (HabitStore, HabitDraftStore, HabitDraft) {
        for _ in 0..<reads {
            stub.on("getHabitCatalog", .json(200, fullCatalogJSON()))
            stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
            stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        }
        let drafts = HabitDraftStore(directory: tempDir("full"))
        var d = HabitDraft(chainKey: "reggeli"); d.act = "Víz"; d.anchor = .habit("h3"); d.parkDefId = "d4"
        drafts.save(d)
        return (HabitStore(client: client(stub), cache: nil, drafts: drafts, clock: { local(2026, 12, 11, 9) }), drafts, d)
    }
    static let madeJSON = #"{"id":"d9","habitKey":"h9","chainKey":"reggeli","position":5,"title":"Víz","mode":"MANUAL","metric":"manual","isActive":true}"#

    /// A chain of `active` running habits (h0…) and one resting („Nyújtás", r1).
    static func withResting(_ stub: StubTransport, active: Int, reads: Int) -> HabitStore {
        let row = { (id: String, key: String, pos: Int, title: String, on: Bool) in
            #"{"id":"\#(id)","habitKey":"\#(key)","chainKey":"reggeli","position":\#(pos),"title":"\#(title)","mode":"MANUAL","metric":"manual","isActive":\#(on)}"#
        }
        let defs = ((0..<active).map { row("d\($0)", "h\($0)", $0 + 1, "H\($0)", true) } + [row("r1", "nyujtas", 9, "Nyújtás", false)]).joined(separator: ",")
        for _ in 0..<reads {
            stub.on("getHabitCatalog", .json(200, #"{"chains":[{"id":"c1","chainKey":"reggeli","title":"Reggeli lánc","daypart":"MORNING","position":0,"isActive":true,"defs":["# + defs + "]}]}"))
            stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
            stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        }
        return HabitStore(client: client(stub), cache: nil, drafts: nil, clock: { local(2026, 12, 11, 9) })
    }

    @Test func aRestingHabitIsListedApart() async {
        let stub = StubTransport(), store = Self.withResting(stub, active: 2, reads: 1)
        await store.refresh()
        #expect(store.chains.first?.habits.map(\.key) == ["h0", "h1"])
        #expect(store.chains.first?.resting.map(\.title) == ["Nyújtás"])
        #expect(store.chains.first?.total == 2)
    }

    @Test func wakingSendsItBackAndReadsAgain() async throws {
        let stub = StubTransport(), store = Self.withResting(stub, active: 4, reads: 2)
        await store.refresh()
        stub.on("updateHabitDef", .json(200, Self.madeJSON))
        let c = try #require(store.chains.first), h = try #require(c.resting.first)
        #expect(await store.wake(h, in: c))
        #expect(stub.sent.first { $0.op == "updateHabitDef" }?.body?.contains(#""isActive":true"#) == true)
        #expect(stub.ops.filter { $0 == "getHabitCatalog" }.count == 2 && store.errorLine == nil)
    }

    @Test func aFullChainWakesNothing() async throws {
        let stub = StubTransport(), store = Self.withResting(stub, active: 5, reads: 1)
        await store.refresh()
        let c = try #require(store.chains.first), h = try #require(c.resting.first)
        #expect(c.isFull)
        #expect(await store.wake(h, in: c) == false)
        #expect(!stub.ops.contains("updateHabitDef"))
    }

    @Test func restingOneIsSentAndAFailureIsSaid() async throws {
        let stub = StubTransport(), store = Self.withResting(stub, active: 3, reads: 2)
        await store.refresh()
        stub.on("updateHabitDef", .fail(URLError(.notConnectedToInternet)))
        let c = try #require(store.chains.first), h = try #require(c.habits.last)
        #expect(await store.rest(h, in: c) == false)
        #expect(stub.sent.first { $0.op == "updateHabitDef" }?.body?.contains(#""isActive":false"#) == true)
        #expect(store.errorLine == "Most nincs net, később próbáld újra.")
    }

    /// The order is in, the links are not: the page reads what the server has, so his next move starts from the truth.
    @Test func aMoveThatFailsHalfwayReadsAgain() async throws {
        let stub = StubTransport(), store = Self.withResting(stub, active: 3, reads: 2)
        await store.refresh()
        stub.on("reorderHabitChain", .fail(URLError(.networkConnectionLost)))
        #expect(await store.move(try #require(store.chains.first), from: 0, to: 1) == false)
        #expect(stub.ops.filter { $0 == "getHabitCatalog" }.count == 2 && store.errorLine != nil)
    }

    @Test func aFailedCreateRestsNothing() async {
        let stub = StubTransport(), (store, drafts, d) = Self.fullChain(stub, reads: 2)
        await store.refresh()
        stub.on("updateHabitDef", .json(200, Self.madeJSON))
        stub.on("createHabitDef", .fail(URLError(.notConnectedToInternet)))
        #expect(await store.save(d) == false)
        #expect(!stub.ops.contains("updateHabitDef"))
        #expect(drafts.load() == d && store.errorLine != nil)
    }

    /// The new habit is in, only the resting failed: saved (a second try would make it twice), and he is told.
    @Test func aFailedRestIsSaid_andTheNewHabitCountsAsSaved() async {
        let stub = StubTransport(), (store, drafts, d) = Self.fullChain(stub, reads: 2)
        await store.refresh()
        stub.on("createHabitDef", .json(201, Self.madeJSON))
        for _ in 0..<2 { stub.on("updateHabitDef", .fail(URLError(.notConnectedToInternet))) }
        #expect(await store.save(d))
        #expect(store.errorLine == "Az új szokás megvan, de ezt most nem tudtam pihentetni: H4. Így eggyel több szokás van a láncban.")
        #expect(drafts.load() == nil)
    }

    @Test func aRestThatFailsOnceIsTriedAgain() async {
        let stub = StubTransport(), (store, _, d) = Self.fullChain(stub, reads: 2)
        await store.refresh()
        stub.on("createHabitDef", .json(201, Self.madeJSON))
        stub.on("updateHabitDef", .fail(URLError(.networkConnectionLost)))
        stub.on("updateHabitDef", .json(200, Self.madeJSON))
        #expect(await store.save(d))
        #expect(stub.ops.filter { $0 == "updateHabitDef" }.count == 2 && stub.ops.filter { $0 == "createHabitDef" }.count == 1)
        #expect(store.errorLine == nil)
    }

    /// He closed the wizard while „Vállalom" was on its way, opened it again and vowed once more.
    @Test func theSameHabitVowedAgainFromAnotherWizardIsMadeOnce() async {
        let stub = StubTransport(), (store, drafts, d) = Self.fullChain(stub, reads: 1)
        await store.refresh()
        stub.on("createHabitDef", .slowJson(201, Self.madeJSON, ms: 300))
        stub.on("updateHabitDef", .json(200, Self.madeJSON))
        let after = Self.fullCatalogJSON().replacingOccurrences(of: #""id":"d4","habitKey":"h4""#, with: #""id":"d9","habitKey":"h9""#)
        for _ in 0..<2 {
            stub.on("getHabitCatalog", .json(200, after))
            stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
            stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        }
        async let first = store.save(d)
        while !stub.ops.contains("createHabitDef") { await Task.yield() }
        #expect(await store.save(d) == false)                     // still on its way
        #expect(store.errorLine == "Az előző mentés még tart, próbáld újra egy pillanat múlva.")
        #expect(await first)
        #expect(await store.save(d))                              // already in: nothing goes out again
        #expect(stub.ops.filter { $0 == "createHabitDef" }.count == 1)
        #expect(drafts.load() == nil && store.errorLine == nil)
    }

    /// A save that lands late clears its own draft only, not the one he began since.
    @Test func aLateSaveLeavesANewerDraftAlone() async {
        let stub = StubTransport(), (store, drafts, d) = Self.fullChain(stub, reads: 2)
        await store.refresh()
        stub.on("createHabitDef", .slowJson(201, Self.madeJSON, ms: 200))
        stub.on("updateHabitDef", .json(200, Self.madeJSON))
        async let first = store.save(d)
        while !stub.ops.contains("createHabitDef") { await Task.yield() }
        var newer = HabitDraft(chainKey: "reggeli"); newer.act = "olvasok"; newer.step = 3
        drafts.save(newer)
        #expect(await first)
        #expect(drafts.load() == newer)
    }

    /// The chain was not loaded yet when the wizard opened, so nobody asked him which habit rests.
    @Test func aFullChainAsksWhichOneRestsBeforeAnythingGoesOut() async {
        let stub = StubTransport(), (store, _, full) = Self.fullChain(stub, reads: 1)
        var d = full; d.parkDefId = nil
        #expect(await store.save(d) == false)
        #expect(store.errorLine == "Ez a lánc tele van: válaszd ki, melyik szokás pihenjen.")
        #expect(!stub.ops.contains("createHabitDef"))
    }

    /// The server takes no celebration without what it comes after.
    @Test func aHabitWithoutAnAnchorIsNotSent() async {
        let stub = StubTransport(); Self.script(stub, day: "2026-12-11")
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { Self.local(2026, 12, 11, 9) })
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "Víz"; new.celebration = "Ökölrázás"
        #expect(await store.save(new) == false)
        #expect(store.errorLine == "Válaszd ki azt is, mi után jön a szokás. Ez a második lépés.")
        #expect(!stub.ops.contains("createHabitDef"))
    }

    /// An edit is not kept on the phone, so the offline line may not promise it.
    @Test func anOfflineEditPromisesNothing() async {
        let stub = StubTransport(), (store, _, _) = Self.fullChain(stub, reads: 2)
        await store.refresh()
        stub.on("updateHabitDef", .fail(URLError(.notConnectedToInternet)))
        var edit = HabitDraft(chainKey: "reggeli"); edit.editingDefId = "d1"; edit.act = "H1 másképp"
        #expect(await store.save(edit) == false)
        #expect(store.errorLine == "Most nincs net, később próbáld újra.")
    }

    @Test func savingAnEditKeepsTheHalfDoneNewHabit() async {
        let stub = StubTransport(), (store, drafts, new) = Self.fullChain(stub, reads: 2)
        await store.refresh()
        stub.on("updateHabitDef", .json(200, Self.madeJSON))
        var edit = HabitDraft(chainKey: "reggeli"); edit.editingDefId = "d1"; edit.act = "H1 másképp"
        #expect(await store.save(edit))
        #expect(drafts.load() == new)
    }

    /// The wizard starts clean: a line left by a tick elsewhere is not its own.
    @Test func anOldErrorLineCanBeCleared() async {
        let stub = StubTransport(); Self.script(stub, day: "2026-12-11")
        stub.on("checkHabit", .status(409))
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { Self.local(2026, 12, 11, 8) })
        await store.refresh()
        await store.tick("feny")
        #expect(store.errorLine == "Ezt Atlas magától méri, vagy a nap már lezárult — nem változtattam rajta.")
        store.clearError()
        #expect(store.errorLine == nil)
    }

    @Test func saveIntoAMissingDaypartChainCreatesTheChainFirst() async {
        let stub = StubTransport()
        stub.on("getHabitCatalog", .json(200, #"{"chains":[]}"#))
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        let store = HabitStore(client: Self.client(stub), cache: nil, drafts: HabitDraftStore(directory: Self.tempDir("nochain")),
                               clock: { Self.local(2026, 12, 11, 9) })
        await store.refresh()
        stub.on("getHabitCatalog", .json(200, #"{"chains":[]}"#))   // save reads the server before making a chain
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        stub.on("createHabitChain", .json(201, #"{"id":"c2","chainKey":"esti","title":"Esti lánc","daypart":"EVENING","position":0,"isActive":true,"defs":[]}"#))
        stub.on("createHabitDef", .json(201, #"{"id":"d1","habitKey":"k1","chainKey":"esti","position":0,"title":"Olvasás","mode":"MANUAL","metric":"manual","isActive":true}"#))
        stub.on("getHabitCatalog", .json(200, #"{"chains":[]}"#))
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        var d = HabitDraft(chainKey: "EVENING"); d.act = "Olvasás"; d.anchor = .moment("Fogat mostam")
        #expect(await store.save(d))
        #expect(stub.sent.first { $0.op == "createHabitChain" }?.body?.contains(#""daypart":"EVENING""#) == true)
        #expect(stub.sent.first { $0.op == "createHabitDef" }?.body?.contains(#""chainKey":"esti""#) == true)
        #expect(stub.sent.first { $0.op == "createHabitDef" }?.body?.contains(#""position":1"#) == true)   // the server takes no 0
    }

    @Test func aBuiltInExperimentIsRememberedAcrossLaunches() {
        let dir = Self.tempDir("builtin")
        let first = HabitStore(client: nil, cache: nil, drafts: HabitDraftStore(directory: dir))
        first.markBuiltIn("exp-1")
        let second = HabitStore(client: nil, cache: nil, drafts: HabitDraftStore(directory: dir))
        #expect(second.builtInExperiments == ["exp-1"])
    }

    @Test func theUnfinishedLancaidCountsOnlyHabitsStillMissing() async {
        let stub = StubTransport()
        let morningWithWake = #"{"chains":[{"id":"cm","chainKey":"MORNING","title":"Reggeli","daypart":"MORNING","position":1,"isActive":true,"defs":[{"id":"d1","habitKey":"wake","chainKey":"MORNING","position":0,"title":"Ébredés","mode":"DERIVED","metric":"sleep_wake_window","isActive":true}]},{"id":"ce","chainKey":"EVENING","title":"Esti","daypart":"EVENING","position":2,"isActive":true,"defs":[{"id":"d7","habitKey":"bed","chainKey":"EVENING","position":0,"title":"Lefekvés","mode":"DERIVED","metric":"bedtime_next_day","isActive":false}]}]}"#
        stub.on("getHabitCatalog", .json(200, morningWithWake))
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        let drafts = HabitDraftStore(directory: Self.tempDir("partial"))
        // a half-done run: the wake habit was created, the weight and caffeine ones were not; bedtime rests
        drafts.saveLancaid(LancaidPlan(
            morning: [SzProposedHabit(metric: "sleep_wake_window", title: "Ébredés", isNew: true),
                      SzProposedHabit(metric: "weight_logged_today", title: "Mérlegelés", isNew: true)],
            evening: [SzProposedHabit(metric: "no_stim_after", title: "Koffein-határ", isNew: true),
                      SzProposedHabit(metric: "bedtime_next_day", title: "Lefekvés", isNew: true),
                      SzProposedHabit(metric: "manual", title: "Olvasás", isNew: false)]))
        let store = HabitStore(client: Self.client(stub), cache: nil, drafts: drafts, clock: { Self.local(2026, 12, 11, 9) })
        await store.refresh()
        #expect(store.lancaidRemaining == 2)
    }

    /// The server seeds MORNING/EVENING chains; an evening chain with a resting (paused) bedtime habit.
    static let seededJSON = #"{"chains":[{"id":"cm","chainKey":"MORNING","title":"Reggeli rutin","daypart":"MORNING","position":1,"isActive":true,"defs":[]},{"id":"ce","chainKey":"EVENING","title":"Esti rutin","daypart":"EVENING","position":2,"isActive":true,"defs":[{"id":"d7","habitKey":"bed","chainKey":"EVENING","position":0,"title":"Lefekvés","mode":"DERIVED","metric":"bedtime_next_day","isActive":false}]}]}"#

    static func seededStore(_ stub: StubTransport, refreshes: Int) -> HabitStore {
        for _ in 0..<refreshes {
            stub.on("getHabitCatalog", .json(200, seededJSON))
            stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
            stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        }
        return HabitStore(client: client(stub), cache: nil, drafts: HabitDraftStore(directory: tempDir("seed")),
                          clock: { local(2026, 12, 11, 9) })
    }

    @Test func lancaidReadsTheServerFirst_neverDuplicatesSeededChainsOrRestingHabits() async {
        let stub = StubTransport()
        let store = Self.seededStore(stub, refreshes: 2)       // never refreshed before: chains == []
        stub.on("createHabitDef", .json(201, #"{"id":"d1","habitKey":"k1","chainKey":"EVENING","position":1,"title":"Koffein-határ","mode":"DERIVED","metric":"no_stim_after","isActive":true}"#))
        let plan = LancaidPlan(morning: [], evening: [SzProposedHabit(metric: "no_stim_after", title: "Koffein-határ", isNew: true),
                                                     SzProposedHabit(metric: "bedtime_next_day", title: "Lefekvés időben", isNew: true)])
        #expect(await store.applyLancaid(plan))
        #expect(!stub.ops.contains("createHabitChain"))
        #expect(stub.ops.filter { $0 == "createHabitDef" }.count == 1)
        #expect(stub.sent.first { $0.op == "createHabitDef" }?.body?.contains(#""chainKey":"EVENING""#) == true)
        #expect(stub.sent.first { $0.op == "createHabitDef" }?.body?.contains(#""position":1"#) == true)   // behind the resting one
    }

    /// What `HabitAdminService.createDef` and `HabitFrameworkValidator` refuse (400), read from the server's code: a
    /// stub accepts anything, so a request is checked here. The server's own side: `HabitAdminApiIT`.
    static func refusal(_ body: String?) -> String? {
        guard let data = body?.data(using: .utf8),
              let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "NO_BODY" }
        func has(_ k: String) -> Bool { !((o[k] as? String) ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
        if let p = o["position"] as? Int, p < 1 { return "POSITION" }
        if let xp = o["xp"] as? Int, !(5...15).contains(xp) { return "XP" }
        if !SzDraftTick.lifeSkills.contains(o["skillKey"] as? String ?? "") { return "HABIT_SKILL_UNKNOWN" }
        if o["mode"] as? String == "DERIVED",
           !SzDraftTick.derivedNames.contains(where: { $0.metric == o["metric"] as? String }) { return "HABIT_METRIC_UNKNOWN" }
        switch o["framework"] as? String {
        case nil:
            return ["anchorHabitKey", "cue", "craving", "reward", "celebration", "identity"].contains(where: has)
                ? "HABIT_FRAMEWORK_FIELDS_ORPHAN" : nil
        case "FOGG"?:
            return (has("anchorHabitKey") || has("anchorCopy")) && has("celebration") ? nil : "HABIT_FRAMEWORK_FOGG_INCOMPLETE"
        default:
            return has("cue") && has("craving") && has("reward") ? nil : "HABIT_FRAMEWORK_CLEAR_INCOMPLETE"
        }
    }

    /// Láncaid on an empty morning chain and on an evening one that already has a habit: the server takes every new habit,
    /// and the plan is done (mezo-r36n9.421.52).
    @Test func lancaidSendsHabitsTheServerAccepts_intoAnEmptyAndAFilledChain() async {
        let catalog = #"{"chains":[{"id":"cm","chainKey":"MORNING","title":"Reggeli rutin","daypart":"MORNING","position":1,"isActive":true,"defs":[]},{"id":"ce","chainKey":"EVENING","title":"Esti rutin","daypart":"EVENING","position":2,"isActive":true,"defs":[{"id":"d7","habitKey":"bed","chainKey":"EVENING","position":1,"title":"Lefekvés","mode":"DERIVED","metric":"bedtime_next_day","isActive":true}]}]}"#
        let stub = StubTransport()
        for _ in 0..<2 {
            stub.on("getHabitCatalog", .json(200, catalog))
            stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
            stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        }
        for i in 1...4 {
            stub.on("createHabitDef", .json(201, #"{"id":"n\#(i)","habitKey":"k\#(i)","chainKey":"MORNING","position":1,"title":"Új","mode":"DERIVED","metric":"weight_logged_today","isActive":true}"#))
        }
        let drafts = HabitDraftStore(directory: Self.tempDir("lancaid-ok"))
        let store = HabitStore(client: Self.client(stub), cache: nil, drafts: drafts, clock: { Self.local(2026, 12, 11, 9) })
        let chains = HabitChains.build(catalog: try! JSONDecoder().decode(SzCatalog.self, from: Data(catalog.utf8)), day: nil, streaks: [])
        let plan = LancaidProposal.plan(choice: .accept, goal: .cut, existing: chains)!

        #expect(await store.applyLancaid(plan))

        let bodies = stub.sent.filter { $0.op == "createHabitDef" }.map(\.body)
        #expect(bodies.count == 4)
        #expect(bodies.compactMap(Self.refusal) == [])
        #expect(bodies.map { b in (1...9).first { b?.contains(#""position":\#($0)"#) == true } } == [1, 2, 2, 3])
        #expect(store.lancaidPending == nil && drafts.loadLancaid() == nil)
    }

    /// A pending plan never pushes a chain past five: he filled it himself meanwhile.
    @Test func lancaidStopsAtAFullChain() async {
        let defs = (1...4).map { #"{"id":"d\#($0)","habitKey":"h\#($0)","chainKey":"EVENING","position":\#($0),"title":"Szokás \#($0)","mode":"MANUAL","metric":"manual","isActive":true}"# }.joined(separator: ",")
        let catalog = #"{"chains":[{"id":"ce","chainKey":"EVENING","title":"Esti rutin","daypart":"EVENING","position":2,"isActive":true,"defs":[\#(defs)]}]}"#
        let stub = StubTransport()
        for _ in 0..<2 {
            stub.on("getHabitCatalog", .json(200, catalog))
            stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
            stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        }
        for _ in 0..<2 { stub.on("createHabitDef", .json(201, #"{"id":"n","habitKey":"k","chainKey":"EVENING","position":5,"title":"Új","mode":"DERIVED","metric":"no_stim_after","isActive":true}"#)) }
        let store = HabitStore(client: Self.client(stub), cache: nil, clock: { Self.local(2026, 12, 11, 9) })
        let plan = LancaidPlan(morning: [], evening: [SzProposedHabit(metric: "no_stim_after", title: "Koffein-határ", isNew: true),
                                                     SzProposedHabit(metric: "last_meal_before", title: "Konyha zárva", isNew: true)])
        #expect(await store.applyLancaid(plan))
        #expect(stub.ops.filter { $0 == "createHabitDef" }.count == 1)
        #expect(store.lancaidPending == nil)
    }

    /// The read before a run failed: what is in memory may miss a habit an earlier run made, so nothing is sent.
    @Test func lancaidSendsNothingWhenTheReadBeforeItFails() async {
        let stub = StubTransport()
        let store = Self.seededStore(stub, refreshes: 1)
        await store.refresh()
        #expect(store.phase == .fresh)
        for op in ["getHabitCatalog", "getHabitDay", "getHabitStreaks"] { stub.on(op, .status(503)) }
        stub.on("createHabitDef", .json(201, #"{"id":"d1","habitKey":"k1","chainKey":"EVENING","position":1,"title":"Koffein-határ","mode":"DERIVED","metric":"no_stim_after","isActive":true}"#))
        let plan = LancaidPlan(morning: [], evening: [SzProposedHabit(metric: "no_stim_after", title: "Koffein-határ", isNew: true)])
        #expect(await store.applyLancaid(plan) == false)
        #expect(!stub.ops.contains("createHabitDef"))
        #expect(store.lancaidPending != nil)
    }

    @Test func lancaidRunsOnceAtATime() async {
        let stub = StubTransport()
        let store = Self.seededStore(stub, refreshes: 2)
        stub.on("createHabitDef", .json(201, #"{"id":"d1","habitKey":"k1","chainKey":"EVENING","position":1,"title":"Koffein-határ","mode":"DERIVED","metric":"no_stim_after","isActive":true}"#))
        let plan = LancaidPlan(morning: [], evening: [SzProposedHabit(metric: "no_stim_after", title: "Koffein-határ", isNew: true)])
        async let a = store.applyLancaid(plan)
        async let b = store.applyLancaid(plan)
        let (ra, rb) = await (a, b)
        #expect(ra != rb)                                       // one ran, the other stepped aside
        #expect(stub.ops.filter { $0 == "createHabitDef" }.count == 1)
    }

    @Test func saveIntoAnUnloadedSeededChainUsesIt() async {
        let stub = StubTransport()
        let store = Self.seededStore(stub, refreshes: 2)        // not refreshed: chains == []
        stub.on("createHabitDef", .json(201, #"{"id":"d1","habitKey":"k1","chainKey":"MORNING","position":0,"title":"Víz","mode":"MANUAL","metric":"manual","isActive":true}"#))
        var d = HabitDraft(chainKey: "MORNING"); d.act = "Víz"
        d.anchor = .moment("Fogat mostam")
        #expect(await store.save(d))
        #expect(!stub.ops.contains("createHabitChain"))
    }

    @Test func lancaidCreatesMissingChainAndHabits_andAFailureKeepsItPending() async {
        let stub = StubTransport()
        let catalog = Self.fullCatalogJSON()   // only the morning chain exists
        stub.on("getHabitCatalog", .json(200, catalog))
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        let drafts = HabitDraftStore(directory: Self.tempDir("lancaid"))
        let store = HabitStore(client: Self.client(stub), cache: nil, drafts: drafts, clock: { Self.local(2026, 12, 11, 9) })
        await store.refresh()
        stub.on("getHabitCatalog", .json(200, catalog))          // applyLancaid reads the server first
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        stub.on("createHabitChain", .json(201, #"{"id":"c2","chainKey":"esti","title":"Esti lánc","daypart":"EVENING","position":1,"isActive":true,"defs":[]}"#))
        stub.on("createHabitDef", .json(201, #"{"id":"d10","habitKey":"k10","chainKey":"esti","position":0,"title":"Koffein-határ","mode":"DERIVED","metric":"no_stim_after","isActive":true}"#))
        stub.on("createHabitDef", .status(500))
        stub.on("getHabitCatalog", .json(200, catalog))          // the refresh after the failure
        stub.on("getHabitDay", .json(200, #"{"date":"2026-12-11","habits":[]}"#))
        stub.on("getHabitStreaks", .json(200, #"{"chains":[]}"#))
        let plan = LancaidPlan(morning: [], evening: [SzProposedHabit(metric: "no_stim_after", title: "Koffein-határ", isNew: true),
                                                     SzProposedHabit(metric: "bedtime_next_day", title: "Lefekvés időben", isNew: true)])
        #expect(await store.applyLancaid(plan) == false)
        #expect(stub.ops.contains("createHabitChain"))
        let second = stub.sent.filter { $0.op == "createHabitDef" }.last?.body ?? ""
        #expect(second.contains(#""mode":"DERIVED""#) && second.contains(#""position":2"#))
        #expect(store.lancaidPending != nil)                       // „Fejezd be a láncaid"
        #expect(drafts.loadLancaid() != nil)
    }
}

struct HabitSenderTests {
    static func item(_ kind: OutboxKind) -> OutboxItem {
        OutboxItem(kind: kind, date: "2026-12-11", capturedAt: Date(),
                   payload: RitmusPayload.encode(HabitTickPayload(key: "feny", day: "2026-12-11")))
    }
    static func sender(_ stub: StubTransport) -> HabitSender {
        HabitSender(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "t" }))
    }

    @Test func mapsStatuses() async {
        let stub = StubTransport()
        stub.on("checkHabit", .status(204))
        stub.on("checkHabit", .json(409, #"{"messages":[{"code":"HABIT_NOT_MANUAL"}]}"#))
        stub.on("uncheckHabit", .status(500))
        let s = Self.sender(stub)
        #expect(await s.send(Self.item(.habitTick)) == .sent(nil))
        #expect(await s.send(Self.item(.habitTick)) == .sent(nil))  // refused: nothing left to do, the refresh shows truth
        #expect(await s.send(Self.item(.habitUntick)) == .retryLater)
        #expect(stub.sent.last?.path == "/api/habit/feny/check?date=2026-12-11")
    }
}
