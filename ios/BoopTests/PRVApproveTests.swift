import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing
import BoopCore
@testable import Boop

/// Átépítés 28b (mezo-r36n9.421.47): the new wizard's approve is today's approve. The same answers are written the way
/// each look's steps write them, both go through the shared flow, and the requests that leave the phone are compared.
@MainActor
struct PRVApproveTests {
    private enum Look { case today, porcelan }
    private let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 9))!

    private func model(_ wire: RutinWire, draft: RutinDraft? = nil, store: RutinDraftStore? = nil) -> RTModel {
        var d = draft ?? RutinDraft()
        if draft == nil {
            d.goal = .cut; d.gymDays = [0: 1, 1: 1, 3: 1, 4: 1]; d.sportOn = true; d.sportSlots = [2, 5].map { EvadSportSlot(dayOfWeek: $0, time: "19:00", durationMin: 90, sport: "volleyball") }
            d.blockTemplateId = "t1"; d.blockName = "Felső-alsó"; d.blockKey = d.blockInputs
        }
        let monday = monday
        let m = RTModel(draft: d, client: wire.client, body: nil, weights: nil, store: store, clock: { monday })
        m.goals = RTModel.demoGoals
        m.recipes = RTModel.demoRecipes
        m.sensitivity = SensitivityProfile(items: [], novaRule: NovaRule(enabled: false, maxLevel: 4))
        return m
    }

    /// One full set of answers for steps 12–21, written two ways: the statements the steps have, and the functions the
    /// wizard's controls call. What it cannot see is a control wired to the wrong one of them.
    private func answer(_ m: RTModel, as look: Look) {
        m.macroStyle = "custom"
        if look == .today { m.customProtein = min(2.6, m.customProtein + 0.1); m.customFat = 0.31 } else { m.stepProtein(0.1); m.typeFat("31 %") }
        m.commitStyle()
        m.cycle = 2
        if look == .today { m.meals = max(3, m.meals - 1); m.meals = min(6, m.meals + 1); m.meals = min(6, m.meals + 1) } else { m.meals = 5 }
        m.excluded = Set(RutinFood.offered.prefix(2))
        let g = m.goalLines[0], v = m.goalValue(g.key)
        m.setGoal(g.key, v + g.step)
        for kind in RutinSupplementKind.all where kind.key == "caffeine" {
            if look == .porcelan { m.switchSupplement(kind, on: true); m.stepDose(kind, up: true); continue }
            var s = m.supplement(kind.key)
            s.on.toggle()
            s.gramsPerDay = min(kind.max, (s.gramsPerDay ?? kind.standard) + kind.step)
            m.setSupplement(s)
        }
        m.setSupplement(RutinSupplement(key: "own:Cink", on: true, dose: "15 mg"))
        for r in m.recipes.prefix(3) { m.togglePick(r) }
        m.togglePick(m.recipes[1])
        if look == .today { m.sleepSet = min(570, m.sleep + 15) } else { m.stepSleep(15) }
        m.anchor = 1
        for _ in 0..<3 { if look == .today { m.wake += 15 } else { m.stepWake(15) } }
    }

    private func flow(_ m: RTModel) -> RTWizardFlow {
        RTWizardFlow(model: m, plan: PlanPreview.client, startAt: RutinStep.flow.firstIndex(of: .jovahagy)!, lancaidOn: true)
    }

    private func until(_ done: () -> Bool) async throws {
        for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(done())
    }

    private func sent(_ look: Look, draft: RutinDraft? = nil) async throws -> NSDictionary {
        let wire = try await RutinWire(), m = model(wire, draft: draft)
        answer(m, as: look)
        let f = flow(m)
        f.approve(szokasok: nil)
        try await until { f.approved }
        #expect(wire.approves.count == 1, "one server call")
        return try #require(wire.approves.first) as NSDictionary
    }

    @Test func aNewRutinSendsExactlyWhatTodaysWizardSends() async throws {
        let new = try await sent(.porcelan), old = try await sent(.today)
        #expect(new == old)
        // and the answers are really in it
        let draft = try #require(new["draft"] as? [String: Any]), rutin = try #require(draft["rutin"] as? [String: Any])
        #expect(new["mealsPerDay"] as? Int == 5)
        #expect(rutin["macroStyle"] as? String == "custom" && rutin["fatPctX10"] as? Int == 310 && rutin["nutritionMode"] as? String == "strong_cycle")
        #expect((draft["allowedRecipeIds"] as? [String])?.count == 2)
        #expect((draft["sleepAnchor"] as? [String: Any])?["anchor"] as? String == "BED")
        #expect((new["goalOverrides"] as? [[String: Any]])?.isEmpty == false)
        #expect(((new["sensitivity"] as? [String: Any])?["items"] as? [Any])?.count == 2)
    }

    @Test func aChangedRutinSendsExactlyWhatTodaysWizardSends() async throws {
        let season = try await EvadPreviewFixtures.client.create(RutinDraft().serverDraft(today: monday))
        let draft = RutinDraft(modifying: season.draft, seasonId: season.id)
        let new = try await sent(.porcelan, draft: draft), old = try await sent(.today, draft: draft)
        #expect(new == old && new["seasonId"] as? String == season.id)
    }

    @Test func aFailedApproveKeepsEverythingAndCanBeSentAgain() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("prv-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        for offline in [true, false] {
            let wire = try await RutinWire(), store = RutinDraftStore(directory: dir), m = model(wire, store: store)
            answer(m, as: .porcelan)
            store.save(m.draft)
            wire.failure = offline ? .offline : .server
            let f = flow(m)
            f.next(szokasok: nil)
            #expect(f.page == .epitem)
            try await until { f.problem != nil }
            #expect(f.page == .jovahagy && !f.approved, "back on the summary with the reason")
            #expect(store.load()?.meals == 5 && m.draft.allowedRecipeIds.count == 2, "nothing he answered is lost")
            wire.failure = nil
            f.next(szokasok: nil)
            #expect(f.problem == nil)
            try await until { f.approved }
            f.loaderDone()
            #expect(f.page == .kesz && store.load() == nil)
        }
    }

    @Test func aHalfDoneRutinComesBackOnItsFoodStep() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("prv-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = RutinDraftStore(directory: dir)
        var d = RutinDraft(); d.meals = 5; d.excluded = ["gluten"]
        for step in [RutinStep.arany, .hatas, .etkezes, .celok, .kiegeszitok, .receptek, .kamra, .menu, .alvas, .lancaid] {
            d.step = RutinStep.resume(index: RutinStep.flow.firstIndex(of: step)!)
            store.save(d)
            let saved = try #require(store.load())
            let f = RTWizardFlow(model: RTModel(draft: saved, client: nil, body: nil, weights: nil, store: nil), plan: PlanPreview.client, lancaidOn: true)
            #expect(f.page == step && f.model.meals == 5 && f.model.excluded == ["gluten"])
        }
    }

    @Test func theNewHabitsHeKeptAreCreatedAndTheOneHeLeftOutIsNot() async throws {
        let wire = try await RutinWire(), habits = LancaidWire(), m = model(wire)
        let store = HabitStore(client: habits.client, cache: nil)
        let proposal = LancaidProposal.make(goal: m.draft.goal, existing: [])
        let out = try #require(proposal.morning.first)
        m.draft.lancaid = RTModel.lancaidToggled(out, choice: m.draft.lancaid, proposal: proposal)
        let f = flow(m)
        f.approve(szokasok: store)
        let want = (proposal.morning + proposal.evening).filter { $0.isNew && $0 != out }.map(\.title)
        try await until { habits.titles.count >= want.count }
        try await Task.sleep(for: .milliseconds(100))
        #expect(Set(habits.titles) == Set(want) && !want.isEmpty && !habits.titles.contains(out.title))
    }
}

/// Answers the Rutin calls and keeps the bodies of the approves.
private final class RutinWire: ClientTransport, @unchecked Sendable {
    enum Failure { case offline, server }
    var failure: Failure?
    private(set) var approves: [[String: Any]] = []
    private let season: Data
    init() async throws {
        season = try JSONEncoder().encode(await EvadPreviewFixtures.client.create(RutinDraft().serverDraft()))
    }
    var client: RutinClient {
        RutinClient(raw: RawJSONClient(transport: self, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        var h = HTTPFields(); h[.contentType] = "application/json"
        guard operationID == "approveRutin", request.path == "/api/seasons/rutin" else { return (HTTPResponse(status: .notFound), nil) }
        switch failure {
        case .offline: throw URLError(.notConnectedToInternet)
        case .server: return (HTTPResponse(status: .internalServerError, headerFields: h), HTTPBody("{}"))
        case nil: break
        }
        if let body, let o = try JSONSerialization.jsonObject(with: try await Data(collecting: body, upTo: 1 << 20)) as? [String: Any] { approves.append(o) }
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(season))
    }
}

/// A server without chains; remembers what was created.
private final class LancaidWire: ClientTransport, @unchecked Sendable {
    private(set) var titles: [String] = []
    var client: HabitClient {
        HabitClient(raw: RawJSONClient(transport: self, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        var h = HTTPFields(); h[.contentType] = "application/json"
        var sent: [String: Any] = [:]
        if let body { sent = (try? JSONSerialization.jsonObject(with: try await Data(collecting: body, upTo: 1 << 20)) as? [String: Any]) ?? [:] }
        var json = #"{"chains":[]}"#, code = 200
        switch operationID {
        case "getHabitDay": json = #"{"date":"2026-12-28","habits":[]}"#
        case "createHabitChain":
            let key = sent["daypart"] as? String ?? "MORNING"
            code = 201; json = #"{"id":"\#(key)","chainKey":"\#(key)","title":"T","daypart":"\#(key)","position":0,"isActive":true,"defs":[]}"#
        case "createHabitDef":
            titles.append(sent["title"] as? String ?? "")
            code = 201; json = #"{"id":"d\#(titles.count)","habitKey":"h\#(titles.count)","chainKey":"c","position":1,"title":"T","mode":"DERIVED","metric":"weight","isActive":true}"#
        default: break
        }
        return (HTTPResponse(status: .init(code: code), headerFields: h), HTTPBody(json))
    }
}
