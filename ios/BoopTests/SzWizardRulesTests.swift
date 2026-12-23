import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// The habit wizard's shared rules (both looks, row 29b, mezo-r36n9.421.27): what each step needs, the choices, the
/// lines, closing and saving.
@MainActor
struct SzWizardRulesTests {
    private func chain(_ key: String = "reggeli", evening: Bool = false, habits n: Int = 2) -> SzChainView {
        let habits = (0..<n).map {
            #"{"key":"h\#($0)","defId":"d\#($0)","title":"Szokás \#($0)","position":\#($0),"derived":false,"metric":"manual","status":"pending","timing":"now","strengthPct":\#($0 == n - 1 ? 72 : 20)}"#
        }.joined(separator: ",")
        let json = #"{"key":"\#(key)","chainId":"c-\#(key)","daypart":"\#(evening ? "EVENING" : "MORNING")","title":"T","hue":"\#(evening ? "evening" : "morning")","isActive":true,"habits":[\#(habits)],"resting":[]}"#
        return try! JSONDecoder().decode(SzChainView.self, from: Data(json.utf8))
    }
    private func rules(_ step: Int, habits: Int = 2, _ change: (inout HabitDraft) -> Void = { _ in }) -> SzWizardRules {
        var d = HabitDraft(chainKey: "reggeli"); d.step = step; change(&d)
        return SzWizardRules(draft: d, chains: [chain(habits: habits)])
    }
    private func go(_ r: SzWizardRules, vowed: Bool = false, saving: Bool = false) -> Bool { r.canGo(vowed: vowed, saving: saving) }

    // MARK: What each step needs

    @Test func theAnchorStepWantsAnAnchor_andWordsWhenItIsHisOwn() {
        #expect(!go(rules(2)))
        #expect(go(rules(2) { $0.anchor = .moment("Felkeltem") }))
        #expect(go(rules(2) { $0.anchor = .habit("h1") }))
        #expect(!go(rules(2) { $0.anchor = .own("  ") }))
        #expect(go(rules(2) { $0.anchor = .own("leparkoltam") }))
    }

    @Test func theActAndTheCelebrationMayNotBeBlank() {
        #expect(!go(rules(3)))
        #expect(!go(rules(3) { $0.act = "   " }))
        #expect(go(rules(3) { $0.act = "iszom" }))
        #expect(!go(rules(6)))
        #expect(!go(rules(6) { $0.celebration = " " }))
        #expect(go(rules(6) { $0.celebration = "Mély levegő" }))
    }

    @Test func theChainTheEffortAndTheTickAlwaysHaveAnAnswer() {
        for step in [1, 4, 5] { #expect(go(rules(step))) }
    }

    @Test func theLastStepWantsTheVow_andAHabitToRestWhenFull() {
        #expect(!go(rules(7)))
        #expect(go(rules(7), vowed: true))
        #expect(!go(rules(7), vowed: true, saving: true))
        #expect(!go(rules(7, habits: 5), vowed: true))
        #expect(go(rules(7, habits: 5) { $0.parkDefId = "d2" }, vowed: true))
        // rewriting a habit adds none: a full chain asks for nothing
        #expect(go(rules(7, habits: 5) { $0.editingDefId = "d2" }, vowed: true))
    }

    // MARK: Choices and lines

    @Test func theAnchorsAreTheLastTwoHabits_theMoments_andHisOwnWords() {
        #expect(rules(2, habits: 4).anchors.map(\.key) == ["h:h2", "h:h3", "m:Felkeltem", "m:Megittam a kávét", "m:Fogat mostam", "own"])
        // the habit being rewritten is never its own anchor
        #expect(!rules(2, habits: 2) { $0.editingDefId = "d1" }.anchors.contains { $0.key == "h:h1" })
        #expect(rules(2) { $0.anchor = .habit("h1") }.anchorWhy.contains("72%"))
    }

    @Test func aCelebrationOutsideTheListIsHisOwn() {
        #expect(rules(6).cheerKey == nil)
        #expect(rules(6) { $0.celebration = "Ökölrázás" }.cheerKey == "Ökölrázás")
        #expect(rules(6) { $0.celebration = "tapsolok egyet" }.cheerKey == "own")
    }

    @Test func theEffortGoesFromEasyToHard() {
        #expect(rules(4) { $0.effort = [0, 1, 1, 0] }.effortLevel == 0)
        #expect(rules(4) { $0.effort = [1, 1, 1, 0] }.effortLevel == 1)
        #expect(rules(4) { $0.effort = [2, 2, 1, 1] }.effortLevel == 2)
    }

    @Test func anActOfUpToSixWordsIsSmall() {
        #expect(rules(3) { $0.act = "kiiszom egy pohár vizet a konyhában" }.actIsSmall)
        #expect(!rules(3) { $0.act = "kiiszom egy pohár vizet a konyhában állva" }.actIsSmall)
    }

    @Test func theAfterLineNamesItsPlace() {
        #expect(rules(7, habits: 2).afterLine.contains("a 3. helyen"))
        #expect(rules(7, habits: 5) { $0.parkDefId = "d0" }.afterLine.contains("a 5. helyen"))
        #expect(rules(7) { $0.editingDefId = "d1" }.afterLine.hasPrefix("A helye a láncban nem változik"))
    }

    /// Every choice stands for a clay picture the set has, none is a missing symbol (a small seat may still draw it).
    @Test func everyChoiceHasAPicture() {
        let evening = SzWizardRules(draft: HabitDraft(chainKey: "esti"), chains: [chain("esti", evening: true, habits: 0)])
        let morning = rules(2, habits: 0)
        let anchors = (morning.anchors + evening.anchors).filter { $0.key != "own" }
            .map { PSzWizardIcons.anchor($0, chain: nil, hue: .morning) }
        let ideas = (SzChoices.ideas(.morning) + SzChoices.ideas(.evening)).map { PSzWizardIcons.idea($0.title, fallback: "-") }
        let cheers = SzChoices.cheers.map { PSzWizardIcons.cheer($0.key) }
        let metrics = SzDraftTick.derivedNames.map { PSzWizardIcons.metric($0.metric) }
        for symbol in anchors + ideas + cheers + metrics + PSzWizardIcons.effort {
            #expect(PCIconSet.name(symbol, look: true) != nil, "\(symbol)")
        }
    }

    /// The sentence on the last page reads as one sentence; what is saved is untouched.
    @Test func theSentenceReadsWell() {
        #expect(rules(7) { $0.anchor = .own("miután leparkoltam"); $0.act = "Kiszállok és nyújtok."; $0.celebration = "Ökölrázás" }
            .sentence == "Miután leparkoltam, kiszállok és nyújtok. Ünneplésül: ökölrázás.")
        #expect(rules(7) { $0.anchor = .moment("Felkeltem"); $0.act = "B12-vitamin" }.sentence == "Miután felkeltem, B12-vitamin.")
        #expect(rules(7) { $0.act = "Napfény"; $0.celebration = "„Igen!”" }.sentence == "Napfény. Ünneplésül: „Igen!”.")
        #expect(rules(7) { $0.anchor = .moment("Felkeltem") }.sentence == "Miután felkeltem, …")
    }

    // MARK: Closing and saving

    private func drafts() -> HabitDraftStore {
        HabitDraftStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("sz-wizard-\(UUID().uuidString)"))
    }

    @Test func closingKeepsANewDraft_andAnEditOrAForeignOneLeavesItAlone() {
        let d = drafts(), store = HabitStore(client: nil, cache: nil, drafts: d)
        var new = HabitDraft(chainKey: "reggeli"); new.step = 3; new.act = "iszom"
        SzWizardRules.close(store, new, keepsDraft: true)
        #expect(d.load() == new)
        // a kept experiment opened over his half-done draft
        var kept = HabitDraft(chainKey: "esti"); kept.act = "kísérlet"
        SzWizardRules.close(store, kept, keepsDraft: false)
        #expect(d.load() == new)
        // editing another habit leaves his half-done new one alone
        var edit = new; edit.editingDefId = "d1"
        SzWizardRules.close(store, edit, keepsDraft: true)
        #expect(d.load() == new)
    }

    /// „Vállalom" stays taken until the wizard is gone: a second tap makes no second habit.
    @Test func aSecondTapAfterTheSaveMakesNoSecondHabit() async {
        let wire = HabitWire(), store = HabitStore(client: wire.client, cache: nil, drafts: drafts())
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom"; new.anchor = .moment("Felkeltem")
        let save = SzWizardSave()
        #expect(await save.run(store, new, keepsDraft: true, center: QuietCenter(.denied)))
        #expect(save.busy)
        #expect(await save.run(store, new, keepsDraft: true, center: QuietCenter(.denied)) == false)
        #expect(wire.creates == 1)
    }

    /// Closing while the celebration still shows must not keep the saved habit as a half-done one.
    @Test func closingRightAfterTheSaveLeavesNoHalfDoneHabit() async {
        let d = drafts(), wire = HabitWire(), store = HabitStore(client: wire.client, cache: nil, drafts: d)
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom"; new.anchor = .moment("Felkeltem")
        let save = SzWizardSave()
        #expect(await save.run(store, new, keepsDraft: true, center: QuietCenter(.denied)))
        save.close(store, new, keepsDraft: true)
        #expect(d.load() == nil)
    }

    /// Closed while the save was on its way: it may not shut the wizard he opened since.
    @Test func aWizardClosedMidSaveClosesNothingLater() async {
        let wire = HabitWire(), store = HabitStore(client: wire.client, cache: nil, drafts: drafts())
        var closes = 0
        let left = SzWizardSave(), stayed = SzWizardSave()
        left.close(store, HabitDraft(chainKey: "reggeli"), keepsDraft: false)
        await left.finish(after: .zero) { closes += 1 }
        #expect(closes == 0)
        await stayed.finish(after: .zero) { closes += 1 }
        #expect(closes == 1)
    }

    /// The moments a kept experiment starts with are ones the wizard offers.
    @Test func aKeptExperimentsMomentIsOneOfTheChoices() {
        for (title, hue) in [("Esti olvasás", SzHue.evening), ("Reggeli séta", .morning)] {
            let r = SzWizardRules(draft: HabitDraft.kept(title: title, hints: [], chains: []), chains: [])
            #expect(r.szHue == hue && r.anchors.contains { $0.key == r.anchorKey })
        }
    }

    @Test func aFailedSaveCanBeTriedAgain() async {
        let wire = HabitWire(); wire.offlineOnCreate = true
        let store = HabitStore(client: wire.client, cache: nil, drafts: drafts())
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom"; new.anchor = .moment("Felkeltem")
        let save = SzWizardSave()
        #expect(await save.run(store, new, keepsDraft: true, center: QuietCenter(.denied)) == false)
        #expect(!save.busy)
        wire.offlineOnCreate = false
        #expect(await save.run(store, new, keepsDraft: true, center: QuietCenter(.denied)))
    }

    /// With no evening chain yet the draft names it by its daypart: evening moments, evening words.
    @Test func aFirstEveningHabitGetsTheEveningWords() {
        let r = SzWizardRules(draft: HabitDraft(chainKey: "EVENING"), chains: [chain(habits: 1)])
        #expect(r.szHue == .evening)
        #expect(r.vowLine == "Ma estétől a láncom része")
        #expect(r.anchors.contains { $0.key == "m:\(SzChoices.moments(.evening)[0].title)" })
        #expect(SzWizardRules(draft: HabitDraft(chainKey: "MORNING"), chains: []).szHue == .morning)
    }

    @Test func aFailedSaveKeepsTheDraftAndSaysWhy() async {
        let d = drafts(), center = QuietCenter(.notDetermined)
        let store = HabitStore(client: nil, cache: nil, drafts: d)
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom"; d.save(new)
        #expect(await SzWizardRules.commit(store, new, keepsDraft: true, center: center) == false)
        #expect(store.errorLine != nil)
        #expect(d.load() == new)
        #expect(center.requests == 0)
    }

    @Test func withoutTheNetTheDraftStays() async {
        let d = drafts(), wire = HabitWire(); wire.offlineOnCreate = true
        let store = HabitStore(client: wire.client, cache: nil, drafts: d)
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom"; new.anchor = .moment("Felkeltem"); d.save(new)
        #expect(await SzWizardRules.commit(store, new, keepsDraft: true, center: QuietCenter(.denied)) == false)
        #expect(store.errorLine?.contains("a varázsló megőrzi") == true)
        #expect(d.load() == new)
    }

    @Test func aSaveGoesOutWithNotificationsRefused_andNeverAsksAgain() async throws {
        let d = drafts(), wire = HabitWire(), center = QuietCenter(.denied)
        let store = HabitStore(client: wire.client, cache: nil, drafts: d)
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom egy pohár vizet"; new.anchor = .moment("Felkeltem")
        new.celebration = "Ökölrázás"; d.save(new)
        #expect(await SzWizardRules.commit(store, new, keepsDraft: true, center: center))
        try await until { center.asked > 0 }   // the save's own reminder round came by, and found them refused
        #expect(center.requests == 0 && center.scheduled == 0)
        #expect(d.load() == nil)
        let body = try #require(wire.created)
        #expect(body["title"] as? String == "iszom egy pohár vizet")
        #expect(body["anchorCopy"] as? String == "Felkeltem")
        #expect(body["celebration"] as? String == "Ökölrázás")
        #expect(body["mode"] as? String == "MANUAL")
    }

    /// The first vow is when the reminders are worth asking for: the save asks once by itself.
    @Test func theFirstSaveAsksForTheReminders() async throws {
        let wire = HabitWire(), center = QuietCenter(.notDetermined)
        let store = HabitStore(client: wire.client, cache: nil, drafts: drafts())
        await store.refresh()
        var new = HabitDraft(chainKey: "reggeli"); new.act = "iszom"; new.anchor = .moment("Felkeltem"); new.celebration = "Ökölrázás"
        #expect(await SzWizardRules.commit(store, new, keepsDraft: true, center: center))
        try await until { center.requests > 0 }
        #expect(center.requests == 1)
    }

    private func until(_ done: () -> Bool) async throws {
        for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(done())
    }
}

/// A notification centre that only counts.
private final class QuietCenter: ReminderCenter, @unchecked Sendable {
    let permission: ReminderPermission
    var asked = 0, requests = 0, scheduled = 0
    init(_ p: ReminderPermission) { permission = p }
    func status() async -> ReminderPermission { asked += 1; return permission }
    func request() async -> Bool { requests += 1; return false }
    func schedule(id: String, hour: Int, minute: Int, title: String, body: String) async throws { scheduled += 1 }
    func scheduleOnce(id: String, on day: DateComponents, hour: Int, minute: Int, title: String, body: String, route: String) async throws { scheduled += 1 }
    func pendingIds(withPrefix prefix: String) async -> [String] { [] }
    func removeDelivered(ids: [String]) {}
    func cancel(id: String) {}
    func isPending(id: String) async -> Bool { false }
}

/// One morning chain with a habit; remembers the habit that was created.
private final class HabitWire: ClientTransport, @unchecked Sendable {
    var offlineOnCreate = false
    private(set) var created: [String: Any]?
    private(set) var creates = 0
    var client: HabitClient {
        HabitClient(raw: RawJSONClient(transport: self, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        var json = #"{"chains":[]}"#, code = 200
        switch operationID {
        case "getHabitCatalog":
            json = #"{"chains":[{"id":"c1","chainKey":"reggeli","title":"Reggeli lánc","daypart":"MORNING","position":0,"isActive":true,"defs":[{"id":"d1","habitKey":"feny","chainKey":"reggeli","position":0,"title":"Napfény","mode":"MANUAL","metric":"manual","isActive":true}]}]}"#
        case "getHabitDay": json = #"{"date":"2026-12-22","habits":[]}"#
        case "createHabitDef":
            creates += 1
            if offlineOnCreate { throw URLError(.notConnectedToInternet) }
            if let body {
                created = try JSONSerialization.jsonObject(with: try await Data(collecting: body, upTo: 1 << 20)) as? [String: Any]
            }
            code = 201
            json = #"{"id":"d9","habitKey":"h9","chainKey":"reggeli","position":1,"title":"Víz","mode":"MANUAL","metric":"manual","isActive":true}"#
        default: break
        }
        var h = HTTPFields(); h[.contentType] = "application/json"
        return (HTTPResponse(status: .init(code: code), headerFields: h), HTTPBody(json))
    }
}
