import Foundation
import Testing
import BoopCore
@testable import Boop

/// mezo-r36n9.184 — deleting a logged meal: it goes at once, Visszavonás brings it back without the server, the server
/// call fires once on commit, and a refused delete puts everything back.
@MainActor
struct EtelStoreDeleteTests {
    let transport = ScriptedTransport()
    let mealA = "5b0e8a52-1c3d-4e0e-9a52-7d9d4c1a0b01", mealB = "6c1f9b63-2d4e-4f1f-8b63-8e0e5d2b1c02"

    private func meal(_ id: String, _ at: String, kcal: Int) -> String {
        #"{"id":"\#(id)","slot":"lunch","loggedAt":"2026-11-13T\#(at):00+01:00","mealDate":"2026-11-13","title":"Étel","macros":{"kcal":\#(kcal),"p":30,"c":50,"f":15},"score":{"value":0.8},"items":[],"hasPhoto":false}"#
    }

    private func loaded() async -> EtelStore {
        transport.on("getFuelDay", 200, #"{"date":"2026-11-13","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":1000,"p":60,"c":100,"f":30,"water":500},"meals":[\#(meal(mealA, "08:00", kcal: 400)),\#(meal(mealB, "12:40", kcal: 600))],"skippedKcal":0}"#)
        transport.on("getFuelPlan", 200, #"{"date":"2026-11-13","windows":[{"slot":"lunch","kind":"meal","label":"Ebéd","from":"12:00","to":"14:00","budget":{"kcal":700,"p":50,"c":80,"f":20},"state":"done","loggedMealIds":["\#(mealB)"]}],"remaining":{"kcal":1400,"p":90,"c":160,"f":40}}"#)
        transport.on("getMealCoachForDay", 200, #"{"verdicts":[]}"#)
        transport.on("getProtocol", 200, #"{"active":null,"history":[]}"#)
        transport.on("getPantry", 200, #"{"ingredients":[],"imports":[],"suggestions":[],"stash":[]}"#)
        // Its own taken file and no reminders: never the process-global hub other suites drive in parallel.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("etel-delete-\(UUID().uuidString)/supplements-taken.json")
        let store = EtelStore(taken: SupplementTakenStore(fileURL: file), tick: { _, _ in }, reminders: { nil })
        await store.load(food: FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport)), now: Date())
        return store
    }

    private func b(_ s: EtelStore) throws -> BoopCore.Meal { try #require(s.day?.meals.first { $0.id.uuidString.lowercased() == mealB }) }

    @Test func removingTakesTheMealAndItsNumbersAtOnce() async throws {
        let store = await loaded(); let m = try b(store)
        #expect(store.removeLocally(m))
        #expect(store.day?.meals.map(\.id).contains(m.id) == false)
        #expect(store.day?.consumed.kcal == 400 && store.day?.consumed.p == 30)
        #expect(store.plan?.remaining?.kcal == 2000)
        #expect(store.plan?.windows.first?.loggedMealIds.isEmpty == true)
        // an emptied window is no longer "done": its card offers + / Kihagyom again, not „Kész, a részletei nincsenek itt."
        #expect(store.plan?.windows.first?.state != .done)
        #expect(store.isPendingDelete(m.id))
        #expect(!store.removeLocally(m))   // a second route for the same meal is a no-op
    }

    @Test func undoAfterAFreshReadStillPutsTheMealBackInItsWindow() async throws {
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport))
        for reread in ["day", "all"] {
            let store = await loaded(); let m = try b(store)
            let day = store.day, plan = store.plan
            store.removeLocally(m)
            if reread == "day" { await store.loadDay(food: food, now: Date()) } else { await store.load(food: food, now: Date()) }
            #expect(store.day?.meals.map(\.id).contains(m.id) == false, "\(reread)")
            store.undoDelete(m.id)
            #expect(store.day?.meals.map(\.id) == day?.meals.map(\.id), "\(reread)")
            #expect(store.plan == plan, "\(reread)")
        }
    }

    @Test func aMealOutsideEveryWindowStillGivesItsNumbersBack() async throws {
        let store = await loaded()
        let a = try #require(store.day?.meals.first { $0.id.uuidString.lowercased() == mealA })
        #expect(store.removeLocally(a))
        #expect(store.plan?.remaining?.kcal == 1800)
        await store.loadDay(food: FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport)), now: Date())
        #expect(store.plan?.remaining?.kcal == 1800)   // a day-only read never counts it twice
    }

    @Test func undoPutsEverythingBackWithoutTheServer() async throws {
        let store = await loaded(); let m = try b(store)
        let day = store.day, plan = store.plan
        store.removeLocally(m)
        store.undoDelete(m.id)
        #expect(store.day == day && store.plan == plan)
        #expect(transport.count("deleteMeal") == 0 && !store.isPendingDelete(m.id))
    }

    @Test func commitDeletesOnceEvenWhenAskedTwice() async throws {
        let store = await loaded(); let m = try b(store)
        transport.on("deleteMeal", 204)
        store.removeLocally(m)
        async let first = store.commitDelete(m.id)
        async let second = store.commitDelete(m.id)
        let (r1, r2) = await (first, second)
        #expect(r1 == nil && r2 == nil)
        #expect(transport.count("deleteMeal") == 1)
        #expect(!store.isPendingDelete(m.id))
        #expect(store.day?.meals.map(\.id).contains(m.id) == false)
    }

    @Test func aRefusedDeletePutsTheMealBack() async throws {
        let store = await loaded(); let m = try b(store)
        let day = store.day, plan = store.plan
        transport.on("deleteMeal", 500)
        store.removeLocally(m)
        let line = await store.commitDelete(m.id)
        #expect(line == "Nem sikerült törölni — visszatettem.")
        #expect(store.day == day && store.plan == plan)
    }

    @Test func aReloadWhileTheDeleteWaitsKeepsTheMealHidden() async throws {
        let store = await loaded(); let m = try b(store)
        store.removeLocally(m)
        await store.load(food: FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport)), now: Date())
        #expect(store.day?.meals.map(\.id).contains(m.id) == false)
        #expect(store.day?.consumed.kcal == 400)
        store.undoDelete(m.id)
        #expect(store.day?.meals.count == 2 && store.day?.consumed.kcal == 1000)
    }

    @Test func commitAllSendsEveryWaitingDelete() async throws {
        let store = await loaded(); let m = try b(store)
        let a = try #require(store.day?.meals.first { $0.id != m.id })
        transport.on("deleteMeal", 204)
        store.removeLocally(m); store.removeLocally(a)
        await store.commitAllDeletes()
        #expect(transport.count("deleteMeal") == 2)
        #expect(store.day?.meals.isEmpty == true && store.day?.consumed.kcal == 0)
    }
}

/// mezo-r36n9.240 step 7: the room's deferred delete, now `MealUndo`, shared with the meal moment's page.
extension EtelStoreDeleteTests {
    private func undo(_ toasts: Box) -> MealUndo {
        let u = MealUndo()
        u.onToast = { toasts.items.append($0) }
        u.onClear = { toasts.cleared.append($0) }
        u.onCommitted = { toasts.committed += 1 }
        return u
    }

    @Test func deleteWithUndo() async throws {
        let store = await loaded(); let m = try b(store); let t = Box()
        let u = undo(t)
        u.wait = { _ in try? await Task.sleep(for: .seconds(60)) }      // the toast never runs out here
        u.delete(m, title: "Ebéd", in: store)
        #expect(t.items == ["Töröltem: Ebéd"] && u.action(for: "Töröltem: Ebéd") == "Visszavonás")
        #expect(u.action(for: "valami más") == nil)
        #expect(store.day?.meals.contains { $0.id == m.id } == false)
        u.undo()
        #expect(store.day?.meals.contains { $0.id == m.id } == true && t.cleared == ["Töröltem: Ebéd"])
        #expect(transport.count("deleteMeal") == 0, "the server never hears of an undone delete")
    }

    @Test func theDeleteCommitsWhenTheToastRunsOut() async throws {
        let store = await loaded(); let m = try b(store); let t = Box()
        transport.on("deleteMeal", 204)
        let u = undo(t)
        u.wait = { _ in }
        u.delete(m, title: "Ebéd", in: store)
        for _ in 0..<50 where t.committed == 0 { try? await Task.sleep(for: .milliseconds(20)) }
        #expect(transport.count("deleteMeal") == 1 && t.committed == 1 && u.pending == nil)
    }

    @Test func aRefusedSharedDeletePutsTheMealBack() async throws {
        let store = await loaded(); let m = try b(store); let t = Box()
        transport.on("deleteMeal", 500)
        let u = undo(t)
        u.wait = { _ in }
        u.delete(m, title: "Ebéd", in: store)
        for _ in 0..<50 where t.items.count < 2 { try? await Task.sleep(for: .milliseconds(20)) }
        #expect(t.items.last == "Nem sikerült törölni — visszatettem.")
        #expect(store.day?.meals.contains { $0.id == m.id } == true && t.committed == 0)
    }

    /// Törlés before the page's day read answers: it waits for the read; a read that failed leaves the meal, with a line.
    @Test func deleteWaitsForTheDay() async throws {
        let t = Box()
        let u = undo(t)
        u.wait = { _ in try? await Task.sleep(for: .seconds(60)) }
        let store = EtelStore(taken: SupplementTakenStore(fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("etel-wait-\(UUID().uuidString)/t.json")), tick: { _, _ in }, reminders: { nil })
        let pending = await loaded()                     // scripts the transport; its day holds meal B
        let m = try b(pending)
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport))
        let read = Task { try? await Task.sleep(for: .milliseconds(300)); await store.load(food: food, now: Date()) }
        u.delete(m, title: "Ebéd", in: store, after: { await read.value })
        #expect(t.items.isEmpty, "nothing happens before the read")
        for _ in 0..<50 where t.items.isEmpty { try? await Task.sleep(for: .milliseconds(20)) }
        #expect(t.items == ["Töröltem: Ebéd"] && store.day?.meals.contains { $0.id == m.id } == false)

        transport.on("getFuelDay", 500)
        let empty = EtelStore(taken: SupplementTakenStore(fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("etel-wait-\(UUID().uuidString)/t.json")), tick: { _, _ in }, reminders: { nil })
        let failed = Task { await empty.load(food: food, now: Date()) }
        u.delete(m, title: "Ebéd", in: empty, after: { await failed.value })
        for _ in 0..<50 where t.items.count < 2 { try? await Task.sleep(for: .milliseconds(20)) }
        #expect(t.items.last == "Most nem tudom törölni — próbáld újra.")
    }
}

/// Review I2: Részletek opened from the room deletes from the room's own store, so the meal leaves its list at once.
extension EtelStoreDeleteTests {
    @Test func detailsUseTheRoomsStoreWhenItHoldsTheMeal() async throws {
        let room = await loaded(); let m = try b(room)
        #expect(mealDetailStore(host: room, meal: m) === room)
        var other = m; other.id = UUID()
        #expect(mealDetailStore(host: room, meal: other) == nil, "an earlier day's meal is not in the room's day")
        #expect(mealDetailStore(host: nil, meal: m) == nil)
    }
}

@MainActor
final class Box {
    var items: [String] = [], cleared: [String] = []
    var committed = 0
}
