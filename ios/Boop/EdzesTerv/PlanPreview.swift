#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime
import SwiftUI
import BoopCore
import BoopDesign

// Simulator review of the block builder and the weekly review (mezo-r36n9.83), no sign-in and no server (the Mac's
// firewall blocks the simulator app). Invented content in the owner's block's shape.
//
//   -previewBlokk YES                      the entrance (Edzés · Blokk card)
//   -previewBlokkOpen epito|het            straight into the builder / the review deck
//   -previewBlokkTab napok|blokk           the builder's tab
//   -previewBlokkState empty|loading|error|offline|applied|saveFail
//   -previewBlokkSuggest fail              the add/swap suggestions read answers 503
//   -previewBlokkEdit default|menu|settings|add|addEmpty|swap|undo|empty|locked|confirm   the Napok day editor's states
//                                          (add: two sub-muscles picked, addEmpty: none)
//   -previewBlokkDay N                     the Napok tab's day page (0 = the first day)
//   -previewBlokkMinutes 60                the builder's session-minutes target (the heti keret line under the head)
//   -previewBlokkWhy back                  the builder opens that muscle's „miért?" sheet
//   -previewBlokkHiany list|why|added|none the Izmok tab's coverage hints (mezo-r36n9.114) on a week whose hamstrings
//                                          only hinge and whose back only rows: Combhajlító + Hát hints, Mell silent
//                                          (Tartás); why: the „miért?" open, added: the leg curl taken, none: no hint
//                                          block just created, with „Mégsem, eldobom")
//   -previewBlokkAB sablon|egy|fut|konnyu|tervezett  two alternating weeks (mezo-r36n9.593): a template with them, a
//                                          one-week template to turn them on in, a running block in its 3rd week (A), one
//                                          in its light last week, a planned one-week block that starts on a Wednesday
//   -previewBlokkValtott YES               turns the two weeks on when the builder opens
//   -previewBlokkHossz 7 · -previewBlokkHet A|B · -previewBlokkLap masik|napok
//                                          the block's length · the shown week · a day's „másik edzés" / „hol szerepel"
//   -previewMezo nullarol                  nothing yet: „Rutin építése" opens the wizard, its finale starts the block
//   -previewMezo tab|list|detail|detailPlanned|detailClosed|restart|close|report|pending|save|offline|empty|load|muscle
//                                          the Mezociklus tab (mezo-r36n9.177): the card + tiles (tab), Mezociklusaim,
//                                          a template's / a closed run's detail page, the restart / close sheets, the
//                                          zárójelentés ready or with Boop still writing, the save confirmation, the
//                                          list offline (a 5-hour-old copy) and with nothing at all; load: the
//                                          mezociklus terhelése page on the shell's block, muscle: one muscle's page
//
// The evaluator below is a FIXTURE: it imitates the server's answer so the steppers move the numbers on screen. The
// app itself never computes a band — it asks `POST /api/train/meso-plans/evaluate`.

enum PlanPreview {
    @MainActor static let videos = TechniqueVideoModel(save: client.techniqueVideos.save, loadCatalog: { [] })
    static let client = PlanClient(raw: RawJSONClient(transport: PlanPreviewTransport(), baseURL: URL(string: "https://preview.invalid")!,
                                                      token: { "preview" }))

}

/// `-previewMezo …` (mezo-r36n9.177): the Mezociklus tab's card and tiles on fixtures, with the same flow the room
/// uses, opened on the requested state.
struct MezoPreviewRoot: View {
    @State private var model = MezociklusokModel(client: PlanPreview.client, cache: nil)
    @State private var flow = MezoFlowState()
    @State private var toast: String?
    @Namespace private var zoom
    private let state = UserDefaults.standard.string(forKey: "previewMezo") ?? "tab"
    /// `-previewMezo nullarol`: the Rutin wizard behind „Rutin építése", empty at every launch.
    @State private var hub: RutinHub? = PlanPreviewTransport.walking ? MezoPreviewRoot.walkHub() : nil

    private static func walkHub() -> RutinHub {
        let drafts = RutinDraftStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("rutin-nullarol"))
        drafts.clear()
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport()))
        return RutinHub(drafts: drafts, evad: nil) { draft in
            RTModel(draft: draft, client: nil, body: RutinPreviewRoot.previewBody, weights: SulyClient(raw: SulyPreview.raw), store: drafts, food: food)
        }
    }

    var body: some View {
        if let hub {
            NavigationStack {
                MezoHomePage(model: model, plan: PlanPreview.client, hue: planHue, onBack: {}, onStarted: { _ in }, onChanged: {})
                    .toolbar(.hidden, for: .navigationBar)
            }
            .vkZoomScope(zoom)
            .environment(hub)
            .environment(\.planClient, PlanPreview.client)
        } else {
            NavigationStack { content.toolbar(.hidden, for: .navigationBar) }.vkZoomScope(zoom)
        }
    }

    private var content: some View {
        PCGround(lean: .pale).ignoresSafeArea()
        .nkToast($toast)
        .mezoFlow($flow, model: model, plan: PlanPreview.client, hue: planHue, toast: $toast) {}
        .task {
            if state == "offline" {
                // A copy read five hours ago, then the net goes.
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mezo-preview-\(UUID().uuidString)")
                let earlier = Date().addingTimeInterval(-5 * 3600)
                await MezociklusokModel(client: PlanPreview.client, cache: ServerCache(directory: dir, clock: { earlier })).load()
                PlanPreviewTransport.mezoOffline = true
                model = MezociklusokModel(client: PlanPreview.client, cache: ServerCache(directory: dir))
            }
            await model.load()
            let g = model.groups
            switch state {
            case "list", "offline", "empty", "paused", "pausedLong", "plannedOnly": flow.cover = .list
            case "detail": if let t = g.templates.first { flow.cover = .detail(t) }
            case "detailPlanned": if let p = g.upcoming.first { flow.cover = .detail(p) }
            case "detailRunning", "paused2": if let r = g.running { flow.cover = .detail(r) }
            case "detailClosed": if let c = g.closed.first { flow.cover = .detail(c) }
            case "report", "pending": if let id = g.closed.first?.blockId { flow.cover = .report(id) }
            case "save": flow.saveRunning = g.running
            default: break
            }
        }
        .vkScheme()
    }
}

struct PlanPreviewRoot: View {
    @State private var page: EdzesPage? = {
        switch UserDefaults.standard.string(forKey: "previewBlokkOpen") {
        case "epito": return .builder
        case "het": return .review
        default: return nil
        }
    }()
    @State private var review = WeekReviewModel(client: PlanPreview.client)
    @State private var builder: BlockBuilderModel = {
        let ab = PlanPreviewTransport.abState
        let m = ab == "sablon" || ab == "egy" ? BlockBuilderModel(client: PlanPreview.client, source: .template(id: PlanPreviewTransport.abTemplateId))
            : BlockBuilderModel(client: PlanPreview.client)
        let d = UserDefaults.standard
        if d.object(forKey: "previewBlokkMinutes") != nil { m.minutesTarget = d.integer(forKey: "previewBlokkMinutes") }
        return m
    }()
    @Namespace private var zoom

    var body: some View {
        NavigationStack { content.toolbar(.hidden, for: .navigationBar) }.vkZoomScope(zoom)
    }

    private var content: some View {
        ZStack {
            VK.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: VK.gap) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Mezociklus").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text("V-forma és kar").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                        Text("Hathetes mezociklus, a hát és a bicepsz a hangsúly.").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 24)
                    .background { VKHeroPanel(tone: .terheles) }
                    WeekReviewEntrance(model: review, hue: planHue, openReview: { page = .review })
                        .padding(.horizontal, 16)
                }
            }
            .scrollIndicators(.hidden)
        }
        .task { async let b: Void = builder.load(); await review.load(); await b }
        .navigationDestination(item: $page) { p in
            Group { switch p {
            case .builder:
                BlockBuilderPage(model: builder,
                                 initialMode: BlockBuilderPage.Mode(rawValue: (UserDefaults.standard.string(forKey: "previewBlokkTab") ?? "").capitalized) ?? .izmok) {
                    page = nil
                    builder = BlockBuilderModel(client: PlanPreview.client)
                    Task { await builder.load() }
                }
                .vkZoomPage(PlanZoom.builder)
                // The exercise settings' Technika row (mezo-r36n9.234). The review's catalog ids are not real ids, so
                // its exercises show the „nem menthető videó" state.
                .environment(PlanPreview.videos)
            case .review:
                WeekReviewDeck(model: review) { page = nil; Task { await review.load() } }
                    .vkZoomPage(PlanZoom.review)
            } }
            .vkPage()
        }
        .vkScheme()
    }
}

/// Answers the builder's and the review's operations from memory; saves change what the next read returns.
final class PlanPreviewTransport: ClientTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var block: [String: Any] = PlanPreviewTransport.initialBlock()
    static let customId = "c5000000-0000-4000-8000-0000000000aa"
    private var custom: [String: Any]?
    private func customWorkout() -> [String: Any] {
        if let custom { return custom }
        let first = (block["days"] as? [[String: Any]])?.first?["exercises"] ?? []
        return ["id": Self.customId, "name": "Gyors felsőtest", "exercises": first]
    }
    private var template: [String: Any]? = PlanPreviewTransport.abTemplate()
    private var proposalStatus = UserDefaults.standard.string(forKey: "previewBlokkState") == "applied" ? "auto_applied" : "pending"
    private var decisions: [String: String] = [:]

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        let state = UserDefaults.standard.string(forKey: "previewBlokkState")
        try await Task.sleep(for: .milliseconds(state == "loading" ? 600_000 : 350))
        if state == "offline" { throw URLError(.notConnectedToInternet) }
        if state == "error" { return (HTTPResponse(status: .internalServerError), nil) }
        // -previewBlokkState saveFail: everything loads, only the save itself fails.
        if state == "saveFail", request.method == .put { return (HTTPResponse(status: .serviceUnavailable), nil) }
        if operationID == "getBlockExerciseSuggestions", UserDefaults.standard.string(forKey: "previewBlokkSuggest") == "fail" {
            return (HTTPResponse(status: .serviceUnavailable), nil)
        }
        var sent: [String: Any]? = nil
        var sentArray: [[String: Any]]? = nil
        if let body {
            let data = try await Data(collecting: body, upTo: 1 << 20)
            let obj = try? JSONSerialization.jsonObject(with: data)
            sent = obj as? [String: Any]
            sentArray = obj as? [[String: Any]]
        }
        let mezoState = UserDefaults.standard.string(forKey: "previewMezo")
        if mezoState != nil, Self.mezoOffline { throw URLError(.notConnectedToInternet) }
        let reply: Any? = lock.withLock {
            if let mezoState, let answer = mezoAnswer(operationID, path: request.path, sent: sent, state: mezoState) { return answer }
            switch operationID {
            case "listMesocycles": return state == "empty" ? [] : [block]
            // The Egyedi edzés editor (mezo-r36n9.352): one saved workout made of the block's first day.
            case "listCustomWorkouts": return [customWorkout()]
            case "createCustomWorkout", "updateCustomWorkout":
                var w = sent ?? [:]
                w["id"] = PlanPreviewTransport.customId
                w["exercises"] = (w["exercises"] as? [[String: Any]] ?? []).enumerated().map { n, e in var r = e; r["id"] = "cw-\(n)"; return r }
                custom = w
                return w
            case "deleteCustomWorkout": return [String: Any]()
            case "getExerciseCatalog": return Self.catalog
            case "getExerciseRecords":
                return [("Chest Supported Row", 62.5, 8), ("Cable Lateral Raise", 10, 12), ("Lat Pulldown · Neutral", 65, 9), ("Leg Press", 150, 10)].map { n, kg, reps in
                    ["name": n, "sessionCount": 6, "recentTopSets": [["weightKg": kg, "reps": reps, "date": "2026-08-10"]]] as [String: Any]
                }
            // The technique video save (mezo-r36n9.234): the row as saved, editable.
            case "setExerciseVideo":
                guard let id = request.path?.split(separator: "/").dropLast().last.map(String.init) else { return nil }
                return ["id": id, "slug": "preview", "name": "Gyakorlat", "videoUrl": sent?["videoUrl"] ?? NSNull(),
                        "mediaEditable": true] as [String: Any]
            case "evaluateMesoPlan": return sent.map(Self.evaluate)
            case "getMesoPlanCandidates": return Self.candidates(sent ?? [:])
            case "generateMesoPlan":
                let split = sent?["split"] as? String ?? "ul"
                let c = Self.candidates(sent ?? [:])["candidates"] as? [[String: Any]] ?? []
                return ["template": c.first { $0["splitKey"] as? String == split }?["template"] ?? [:], "llmUsed": false]
            // Kept, so the wizard's builder steps find a saved program under the new id (mezo-r36n9.421.63).
            case "createMesoTemplate":
                var t = templates("").first ?? [:]
                t["id"] = "7e000000-0000-4000-8000-0000000000aa"
                template = t
                return t
            case "updateMesoTemplate":
                if let sent { template = sent.merging(["id": "7e000000-0000-4000-8000-0000000000aa"]) { $1 } }
                return template ?? [:]
            case "listMesoTemplates": return template.map { [$0] } ?? []
            case "startMesoTemplate":
                var b = block; b["status"] = (sent?["status"] as? String) ?? "planned"; b["currentWeek"] = 1
                return b
            case "closeMesocycle": return block
            case "discardMesocycle": return [String: Any]()
            case "getBlockExerciseSuggestions": return Self.suggestions(sent ?? [:])
            case "getBlockCoverage": return Self.coverage(sent ?? [:])
            // „Izmok terhelése": the fatigue right now, as the live server answers it (the week's heat is only its fallback).
            case "getSportRecovery":
                return ["muscles": SportPreview.body().muscles.map { m -> [String: Any] in
                    let all = max(1, Double(m.gymLoad + m.sportLoad))
                    return ["muscle": m.muscle, "fatigue": m.together, "gymPart": m.together * Double(m.gymLoad) / all,
                            "sportPart": m.together * Double(m.sportLoad) / all]
                }]
            case "listWeekProposals": return state == "empty" ? [] : [proposal()]
            case "decideWeekProposal":
                if let s = sent {
                    for d in (s["decisions"] as? [[String: Any]]) ?? [] {
                        if let id = d["lineId"] as? String, let v = d["decision"] as? String { decisions[id] = v }
                    }
                    for l in Self.lines where decisions[l.id] == nil {
                        if s["acceptRest"] as? Bool == true { decisions[l.id] = "accepted" }
                        if s["keepRest"] as? Bool == true { decisions[l.id] = "kept" }
                    }
                }
                proposalStatus = "applied"
                return proposal()
            case "updateMesocycleSettings":
                for k in ["trainingStyle", "techniquesEnabled", "weeklyReviewMode"] { if let v = sent?[k] { block[k] = v } }
                return block
            case "updateMesocycleMusclePriorities":
                if let p = sent?["musclePriorities"] { block["musclePriorities"] = p }
                return block
            case "replaceDayExercises":
                let dayId = request.path?.split(separator: "/").dropLast().last.map(String.init)
                let given = request.path?.split(separator: "=").dropFirst().last.map(String.init)
                var days = block["days"] as? [[String: Any]] ?? []
                guard let i = days.firstIndex(where: { $0["id"] as? String == dayId }), let list = sentArray else { return nil }
                if let given { days[i]["workoutKey"] = list.isEmpty ? nil : given }
                let key = days[i]["workoutKey"] as? String
                // The list goes to every day of the workout, each with rows of its own.
                for d in days.indices where d == i || (key != nil && days[d]["workoutKey"] as? String == key) {
                    days[d]["exercises"] = list.enumerated().map { n, e in
                        var row = e; row["id"] = "\(days[d]["id"] ?? d)-\(n)-\(UUID().uuidString.prefix(4))"; return row
                    }
                }
                block["days"] = days
                return days[i]
            // A planned block takes another plan: its weeks, its curve and all its days.
            case "updateMesocyclePlan":
                for k in ["weeks", "phaseCurve"] { if let v = sent?[k] { block[k] = v } }
                block["days"] = (sent?["days"] as? [[String: Any]] ?? []).enumerated().map { d, day in
                    var out = day; out["id"] = "p\(d)"
                    out["exercises"] = (day["exercises"] as? [[String: Any]] ?? []).enumerated().map { n, e in var r = e; r["id"] = "p\(d)-\(n)"; return r }
                    return out
                }
                return block
            default: return nil
            }
        }
        guard let reply, let data = try? JSONSerialization.data(withJSONObject: reply) else {
            return (HTTPResponse(status: .notFound), nil)
        }
        var h = HTTPFields(); h[.contentType] = "application/json"
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(data))
    }

    // MARK: mezociklusok (mezo-r36n9.177)

    /// `-previewMezo offline`: set after the first read filled the cache, so the second read fails.
    nonisolated(unsafe) static var mezoOffline = false
    private var mezoRuns: [[String: Any]]?
    private var reportReads: [String: Int] = [:]
    /// Templates deleted in this preview run (`deleteMesoTemplate`).
    private var deletedTemplates: Set<String> = []

    private static let mezoTemplateIds = ["7e000000-0000-4000-8000-0000000000a1", "7e000000-0000-4000-8000-0000000000a2",
                                          "7e000000-0000-4000-8000-0000000000a3"]

    private func runs(_ state: String) -> [[String: Any]] {
        if let mezoRuns { return mezoRuns }
        guard state != "empty" else { mezoRuns = []; return [] }
        var running = block
        running["startDate"] = "2026-11-16"; running["templateId"] = Self.mezoTemplateIds[0]; running["split"] = "5 napos"
        // `-previewMezo paused` (mezo-r36n9.288.28): stopped six days ago (pausedLong: sixteen), in its 3rd week.
        // detailPlanned: the next block's own page while this one is stopped.
        if state == "paused" || state == "pausedLong" || state == "paused2" || state == "detailPlanned" {
            running["status"] = "paused"; running["pausedWeek"] = 3; running["currentWeek"] = 3
            running["pausedOn"] = Self.isoDay(daysAgo: state == "pausedLong" ? 16 : 6); running["endDate"] = "2026-12-28"
        }
        func run(_ id: String, _ title: String, _ status: String, _ start: String, _ end: String?, report: Bool,
                 split: String, curve: [String], days: [[String: Any]]) -> [String: Any] {
            var r: [String: Any] = ["id": id, "title": title, "shortTitle": title, "status": status, "weeks": curve.count,
                                    "currentWeek": status == "archived" ? curve.count : 0, "phaseCurve": curve,
                                    "musclePriorities": [String: String](), "sportGroups": [String](),
                                    "techniquesEnabled": false, "weeklyReviewMode": "auto", "days": days,
                                    "startDate": start, "hasReport": report, "split": split,
                                    "templateId": Self.mezoTemplateIds[1]]
            if let end { r["endDate"] = end; r["closedAt"] = end + "T18:00:00Z" }
            return r
        }
        let base = block["days"] as? [[String: Any]] ?? []
        let curve6 = ["MEV", "MAV", "MAV", "MRV", "MRV", "Deload"]
        let all: [[String: Any]] = [
            running,
            run("b0000000-0000-4000-8000-0000000000b1", "Erő · Tél", "planned", "2027-01-05", nil, report: false,
                split: "felső-alsó", curve: curve6, days: Self.abState == nil ? Array(base.prefix(4)) : base),
            run("b0000000-0000-4000-8000-0000000000c1", "Hipertrófia · Nyár", "archived", "2026-07-07", "2026-08-17", report: true,
                split: "push-pull-láb", curve: curve6, days: base),
            run("b0000000-0000-4000-8000-0000000000c2", "Hipertrófia · Nyár", "archived", "2026-06-23", "2026-07-04", report: true,
                split: "push-pull-láb", curve: curve6, days: base),
            run("b0000000-0000-4000-8000-0000000000c3", "Váll és hát", "archived", "2026-05-05", "2026-06-15", report: false,
                split: "felső-alsó", curve: curve6, days: Array(base.prefix(3))),
        ]
        // `-previewMezo plannedOnly`: nothing runs, the next one waits.
        mezoRuns = state == "plannedOnly" ? Array(all.dropFirst()) : all
        return mezoRuns ?? all
    }

    private static func isoDay(daysAgo: Int) -> String {
        let d = Calendar(identifier: .gregorian).date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private func templates(_ state: String) -> [[String: Any]] {
        guard state != "empty" else { return [] }
        let base = block["days"] as? [[String: Any]] ?? []
        func t(_ i: Int, _ title: String, runs: Int, split: String, curve: [String], days: [[String: Any]]) -> [String: Any] {
            ["id": Self.mezoTemplateIds[i], "title": title, "shortTitle": title, "runCount": runs, "weeks": curve.count,
             "phaseCurve": curve, "split": split, "trainingStyle": "balanced", "techniquesEnabled": true,
             "musclePriorities": block["musclePriorities"] ?? [:], "sportGroups": [String](),
             "days": days.map { d in var x = d; x.removeValue(forKey: "id"); return x }]
        }
        if Self.abState != nil {
            return [t(0, block["title"] as? String ?? "", runs: 0, split: "5 napos",
                      curve: Self.abState == "egy" ? ["MEV", "MAV", "MAV", "MAV", "MRV", "Deload"] : Self.rounds(7), days: base)]
        }
        return [t(0, "V-forma és kar", runs: 3, split: "5 napos", curve: ["MEV", "MAV", "MAV", "MAV", "MRV", "Deload"], days: base),
                t(1, "Erő · Tél", runs: 0, split: "felső-alsó", curve: ["MEV", "MAV", "MRV", "MRV", "MRV", "Deload"], days: Array(base.prefix(4))),
                t(2, "Váll és hát", runs: 1, split: "felső-alsó", curve: ["MEV", "MEV", "MAV", "MAV", "MRV", "MRV", "MRV", "Deload"],
                  days: Array(base.prefix(3)))].filter { !deletedTemplates.contains($0["id"] as? String ?? "") }
    }

    // MARK: from nothing to a running block (mezo-r36n9.593)

    /// `-previewMezo nullarol`: no block and no template; the Rutin wizard makes the template he picked, his saves are
    /// kept, and its finale leaves the block waiting for next Monday, where he can start it.
    static var walking: Bool { UserDefaults.standard.string(forKey: "previewMezo") == "nullarol" }
    nonisolated(unsafe) static var walkStarted = false
    private var walkTemplate: [String: Any]?
    private static var walkId: String { "7e000000-0000-4000-8000-0000000000c\(walkCount)" }
    nonisolated(unsafe) private static var walkCount = 0   // another programme is another template

    private func walkAnswer(_ op: String, sent: [String: Any]?) -> Any? {
        switch op {
        case "createMesoTemplate", "updateMesoTemplate":
            guard var t = sent else { return nil }
            if op == "createMesoTemplate" { Self.walkCount = (Self.walkCount + 1) % 10 }
            t["id"] = Self.walkId; t["runCount"] = 0
            if t["phaseCurve"] == nil {
                let n = t["weeks"] as? Int ?? 6
                t["phaseCurve"] = (t["days"] as? [Any] ?? []).count > 7 ? Self.rounds(n) : (0..<n).map { $0 == n - 1 ? "Deload" : $0 == 0 ? "MEV" : $0 == n - 2 ? "MRV" : "MAV" }
            }
            walkTemplate = t
            return t
        case "listMesoTemplates":
            return walkTemplate.map { [$0] } ?? []
        case "listMesocycles":
            if Self.walkStarted, mezoRuns == nil, let t = walkTemplate {
                var b = t
                b["id"] = "b0000000-0000-4000-8000-0000000000f0"; b["status"] = "planned"; b["currentWeek"] = 0; b["templateId"] = Self.walkId
                b["startDate"] = Self.isoDay(daysAgo: Self.sinceMonday - 7)
                b["weeklyReviewMode"] = "manual"; b["sportGroups"] = [String]()
                b["days"] = (t["days"] as? [[String: Any]] ?? []).enumerated().map { i, d in
                    var day = d
                    day["id"] = "f\(i)"
                    day["exercises"] = (d["exercises"] as? [[String: Any]] ?? []).enumerated().map { n, e in var r = e; r["id"] = "f\(i)-\(n)"; return r }
                    return day
                }
                block = b
                mezoRuns = [b]
            }
            guard var run = mezoRuns?.first else { return [[String: Any]]() }
            for k in ["days", "trainingStyle", "techniquesEnabled", "weeklyReviewMode", "musclePriorities"] { run[k] = block[k] }
            return [run]
        case "activateMesocycle":
            guard var run = mezoRuns?.first else { return nil }
            run["status"] = "active"; run["currentWeek"] = 1; run["startDate"] = Self.isoDay(daysAgo: Self.sinceMonday)
            for k in ["status", "currentWeek", "startDate"] { block[k] = run[k] }
            mezoRuns = [run]
            return run
        case "listWeekProposals":
            return [[String: Any]]()
        default:
            return nil
        }
    }

    /// Full rounds of A + B and one light week.
    private static func rounds(_ n: Int) -> [String] {
        let last = (n - 1) / 2 - 1
        return (0..<(n - 1)).map { $0 / 2 == 0 ? "MEV" : $0 / 2 == last ? "MRV" : "MAV" } + ["Deload"]
    }

    private static var sinceMonday: Int { (Calendar.current.component(.weekday, from: .now) + 5) % 7 }

    /// The mezociklus operations; nil hands the call to the builder's own answers.
    private func mezoAnswer(_ op: String, path: String?, sent: [String: Any]?, state: String) -> Any? {
        let id = path?.split(separator: "/").dropLast().last.map(String.init)
        if Self.walking, let answer = walkAnswer(op, sent: sent) { return answer }
        switch op {
        case "listMesocycles":
            return runs(state)
        case "listMesoTemplates":
            return templates(state)
        case "closeMesocycle":
            var all = runs(state)
            guard let i = all.firstIndex(where: { $0["id"] as? String == id }) else { return nil }
            all[i]["status"] = "archived"; all[i]["endDate"] = "2026-11-26"; all[i]["closedAt"] = "2026-11-26T18:00:00Z"
            all[i]["hasReport"] = true
            mezoRuns = all
            return all[i]
        case "restartMesocycle":
            var all = runs(state)
            guard let i = all.firstIndex(where: { $0["id"] as? String == id && $0["status"] as? String == "active" }) else { return nil }
            var fresh = all[i]
            all[i]["status"] = "archived"; all[i]["endDate"] = "2026-11-26"; all[i]["hasReport"] = true
            fresh["id"] = "b0000000-0000-4000-8000-0000000000d1"; fresh["currentWeek"] = 1; fresh["startDate"] = "2026-11-26"
            all.insert(fresh, at: 0)
            mezoRuns = all
            return fresh
        case "activateMesocycle":
            var all = runs(state)
            guard let i = all.firstIndex(where: { $0["id"] as? String == id }) else { return nil }
            all[i]["status"] = "active"; all[i]["currentWeek"] = 1
            mezoRuns = all
            return all[i]
        case "rerunMesocycle", "saveMesocycleToTemplate":
            return ["templateId": Self.mezoTemplateIds[1]]
        case "startMesoTemplate":
            var all = runs(state)
            let tid = path?.split(separator: "/").dropLast().last.map(String.init)
            let t = templates(state).first { $0["id"] as? String == tid } ?? [:]
            var fresh = block
            fresh["id"] = "b0000000-0000-4000-8000-0000000000e1"; fresh["title"] = t["title"] ?? "Új mezociklus"
            fresh["status"] = sent?["status"] ?? "active"; fresh["currentWeek"] = 1; fresh["startDate"] = sent?["startDate"] ?? "2026-11-26"
            all.insert(fresh, at: 0)
            mezoRuns = all
            return fresh
        case "updateMesoTemplate":
            return sent
        // The life-cycle operations (mezo-r36n9.288.28): pause, resume, delete a run or a template, weeks, a day's name.
        case "pauseMesocycle":
            var all = runs(state)
            guard let i = all.firstIndex(where: { $0["id"] as? String == id }) else { return nil }
            all[i]["status"] = "paused"; all[i]["pausedOn"] = Self.isoDay(daysAgo: 0)
            all[i]["pausedWeek"] = all[i]["currentWeek"] ?? 1; all[i]["endDate"] = all[i]["endDate"] ?? "2026-12-28"
            mezoRuns = all
            return all[i]
        case "resumeMesocycle":
            var all = runs(state)
            guard let i = all.firstIndex(where: { $0["id"] as? String == id }) else { return nil }
            all[i]["status"] = "active"; all[i].removeValue(forKey: "pausedOn"); all[i].removeValue(forKey: "pausedWeek")
            mezoRuns = all
            return all[i]
        case "deleteMesocycle":
            let target = path?.split(separator: "/").last.map(String.init)
            mezoRuns = runs(state).filter { $0["id"] as? String != target }
            return [String: Any]()
        case "deleteMesoTemplate":
            if let target = path?.split(separator: "/").last.map(String.init) { deletedTemplates.insert(target) }
            return [String: Any]()
        case "updateMesocycleWeeks":
            var all = runs(state)
            guard let i = all.firstIndex(where: { $0["id"] as? String == id }) else { return nil }
            if let w = sent?["weeks"] as? Int { all[i]["weeks"] = w }
            mezoRuns = all
            return all[i]
        case "renameMesocycleDay":
            let blockId = path?.split(separator: "/").dropLast(2).last.map(String.init)
            return runs(state).first { $0["id"] as? String == blockId } ?? block
        case "getMesocycleReport":
            guard let id = path?.split(separator: "/").dropLast().last.map(String.init) else { return nil }
            reportReads[id, default: 0] += 1
            let pending = state == "pending" && reportReads[id, default: 0] < 2
            let title = runs(state).first { $0["id"] as? String == id }?["title"] as? String ?? "Hipertrófia · Nyár"
            return Self.report(id: id, title: title, pending: pending)
        default:
            return nil
        }
    }

    private static func report(id: String, title: String, pending: Bool) -> [String: Any] {
        let planned = [36, 42, 42, 48, 48, 24], actual = [36, 40, 42, 41, 46, 18]
        func arc(_ muscle: String, _ share: Double) -> [String: Any] {
            ["muscle": muscle, "weeks": planned.indices.map { i in
                ["week": i + 1, "planned": Int(Double(planned[i]) * share), "actual": Int(Double(actual[i]) * share)] }]
        }
        return ["mesocycleId": id, "title": title, "startDate": "2026-07-07", "endDate": "2026-08-17", "weeks": 6,
                "selfEval": "Jól ment, a harmadik héten fáradt voltam.",
                "aiEval": pending ? NSNull() : "A felsőtest szépen nőtt, a láb lemaradt a terv mögött: a következő mezociklusban érdemes ott eggyel több sorozat.",
                "aiEvalStatus": pending ? "pending" : "ready", "aiEvalEnabled": true,
                "adherence": ["plannedSessions": 17, "completedSessions": 15, "plannedWeeks": 6, "completedWeeks": 6, "completionPct": 88],
                "volume": ["muscles": [arc("back", 0.4), arc("chest", 0.3), arc("quad", 0.3)]],
                "strength": [
                    ["exerciseName": "Chest Supported Row", "muscle": "back", "firstTopKg": 60, "lastTopKg": 67.5, "firstTopReps": 8, "lastTopReps": 8, "deltaKg": 7.5],
                    ["exerciseName": "Leg Press", "muscle": "quad", "firstTopKg": 140, "lastTopKg": 150, "firstTopReps": 10, "lastTopReps": 10, "deltaKg": 10],
                    ["exerciseName": "Preacher Curl", "muscle": "biceps", "firstTopKg": 30, "lastTopKg": 27.5, "firstTopReps": 10, "lastTopReps": 12, "deltaKg": -2.5]],
                "records": ["medalCount": 2, "top": [["exerciseName": "Leg Press", "kind": "weight", "date": "2026-08-12", "value": 150]]]]
    }

    // MARK: fixtures

    private static func ex(_ id: String, _ name: String, _ muscle: String, _ sets: Int, type: String = "compound",
                           cat: String? = nil, counts: Bool = true, technique: String? = nil,
                           source: String = "owner") -> [String: Any] {
        var e: [String: Any] = ["id": id, "name": name, "muscle": muscle, "warmupSets": 1, "workingSets": sets,
                                "repMin": type == "isolation" ? 10 : 6, "repMax": type == "isolation" ? 15 : 10,
                                "targetRIR": 2, "type": type, "countsTowardVolume": counts, "challenge": false]
        if let cat { e["catalogId"] = cat }
        if let technique { e["technique"] = technique; e["techniqueSource"] = source }
        return e
    }

    static func initialBlock() -> [String: Any] {
        if abState == "tervezett" { return plannedOneWeek() }
        if abState != nil, abState != "egy" { return abBlock() }
        return UserDefaults.standard.string(forKey: "previewBlokkHiany") == nil ? baseBlock() : hianyBlock()
    }

    // MARK: two alternating weeks (mezo-r36n9.593)

    static var abState: String? { UserDefaults.standard.string(forKey: "previewBlokkAB") }
    static let abTemplateId = "7e000000-0000-4000-8000-0000000000ab"

    static func abTemplate() -> [String: Any]? {
        guard abState == "sablon" || abState == "egy" else { return nil }
        var b = abBlock()
        b["id"] = abTemplateId; b["status"] = "template"; b["currentWeek"] = 0; b["runCount"] = 0
        if abState == "egy" { b.merge(oneWeek(b)) { $1 } }
        return b
    }

    private static func oneWeek(_ b: [String: Any]) -> [String: Any] {
        let days = (b["days"] as? [[String: Any]] ?? []).prefix(7).map { d in var x = d; x.removeValue(forKey: "weekVariant"); x.removeValue(forKey: "workoutKey"); return x }
        return ["days": days, "weeks": 8, "phaseCurve": ["MEV", "MEV", "MAV", "MAV", "MAV", "MAV", "MRV", "Deload"]]
    }

    private static func plannedOneWeek() -> [String: Any] {
        var b = abBlock()
        b.merge(oneWeek(b)) { $1 }
        let weekday = (Calendar.current.component(.weekday, from: .now) + 5) % 7
        b["status"] = "planned"; b["currentWeek"] = 0; b["startDate"] = isoDay(daysAgo: weekday - 9)
        return b
    }

    private static func abBlock() -> [String: Any] {
        func x(_ name: String, _ muscle: String, _ lo: Int, _ hi: Int, iso: Bool = false, cat: String? = nil) -> [String: Any] {
            ex("x", name, muscle, 3, type: iso ? "isolation" : "compound", cat: cat).merging(["repMin": lo, "repMax": hi]) { $1 }
        }
        let plans: [String: (String, String, [[String: Any]])] = [
            "1": ("Egész test 1", "quad", [
                x("DB Lateral Lunge to Overhead Press", "quad", 8, 8, cat: "c-free-compound"), x("Pull-Up", "back-wide", 8, 10, cat: "c-free-compound"),
                x("Romanian Deadlift", "ham", 8, 10, cat: "c-free-compound"), x("Face Pull", "shoulder-rear", 12, 15, iso: true, cat: "c-stable"),
                x("Lateral Raise", "shoulder-side", 12, 15, iso: true, cat: "c-free-iso"), x("DB Kneeling Halo", "core", 10, 10, iso: true)]),
            "2": ("Egész test 2", "back", [
                x("DB Side Lunge Gorilla Row", "back-mid", 8, 8, cat: "c-free-compound"), x("Seated DB Shoulder Press", "shoulder-front", 8, 10, cat: "c-free-compound"),
                x("Bulgarian Split Squat", "quad", 8, 10, cat: "c-free-compound"), x("DB Pullover", "back-wide", 10, 12, iso: true, cat: "c-free-iso"),
                x("Lateral Raise", "shoulder-side", 12, 15, iso: true, cat: "c-free-iso"), x("Hanging Leg Raise", "core", 8, 12, iso: true)]),
            "k1": ("Kar 1", "biceps", [
                x("Incline DB Press", "chest-upper", 8, 10, cat: "c-free-compound"), x("Cable Fly", "chest-mid", 12, 15, iso: true, cat: "c-long"),
                x("Incline DB Curl", "biceps-long", 8, 12, iso: true, cat: "c-free-iso"), x("Hammer Curl", "biceps-brachialis", 10, 12, iso: true, cat: "c-free-iso"),
                x("Cable Overhead Extension", "triceps-long", 10, 12, iso: true, cat: "c-long"), x("Tricep Pushdown", "triceps-lateral", 10, 12, iso: true, cat: "c-stable")]),
            "k2": ("Kar 2", "triceps", [
                x("DB Bench Press", "chest-mid", 8, 10, cat: "c-free-compound"), x("Low-to-High Cable Fly", "chest-upper", 12, 15, iso: true, cat: "c-long"),
                x("EZ-Bar Curl", "biceps-short", 8, 10, iso: true, cat: "c-free-iso"), x("Preacher Curl", "biceps-short", 10, 12, iso: true, cat: "c-long"),
                x("Skullcrusher", "triceps-long", 8, 10, iso: true, cat: "c-free-iso"), x("Single-Arm Pushdown", "triceps-lateral", 12, 15, iso: true, cat: "c-stable")])]
        let names = ["Hét", "Ked", "Sze", "Csü", "Pén", "Szo", "Vas"]
        func week(_ letter: String, _ keys: [String?]) -> [[String: Any]] {
            names.indices.map { i in
                var d: [String: Any] = ["id": "ab-\(letter)\(i)", "day": names[i], "type": "Pihenőnap", "muscle": "core", "exercises": [[String: Any]](), "weekVariant": letter]
                if let k = keys[i], let p = plans[k] {
                    d["type"] = p.0; d["muscle"] = p.1; d["workoutKey"] = "w-\(k)"
                    d["exercises"] = p.2.enumerated().map { n, e in var r = e; r["id"] = "ab-\(letter)\(i)-\(n)"; return r }
                }
                return d
            }
        }
        var b = baseBlock()
        b["title"] = "Egész test és kar"; b["shortTitle"] = "Egész test és kar"
        let now = abState == "konnyu" ? 7 : 3
        b["weeks"] = 7; b["phaseCurve"] = rounds(7)
        b["currentWeek"] = now
        let weekday = (Calendar.current.component(.weekday, from: .now) + 5) % 7
        b["startDate"] = isoDay(daysAgo: weekday + 7 * (now - 1))
        b["musclePriorities"] = ["back": "grow", "biceps": "emphasize", "shoulder": "emphasize", "chest": "grow", "triceps": "grow", "quad": "grow", "ham": "grow"]
        b["days"] = week("A", ["1", "k1", "2", "k2", "1", nil, nil]) + week("B", ["2", "k1", "1", "k2", "2", nil, nil])
        return b
    }

    /// `-previewBlokkHiany`: the hamstrings at Építés trained only with hip hinges (Kedd 4, Csütörtök 2), the back only
    /// with rows (no pulldown on Monday) — the two gaps the coverage fixture reports.
    private static func hianyBlock() -> [String: Any] {
        var b = baseBlock()
        var tiers = b["musclePriorities"] as? [String: String] ?? [:]
        tiers["ham"] = "grow"
        b["musclePriorities"] = tiers
        var days = b["days"] as? [[String: Any]] ?? []
        func edit(_ id: String, _ change: (inout [[String: Any]]) -> Void) {
            guard let i = days.firstIndex(where: { $0["id"] as? String == id }) else { return }
            var list = days[i]["exercises"] as? [[String: Any]] ?? []
            change(&list)
            days[i]["exercises"] = list
        }
        edit("d-h") { $0.removeAll { $0["id"] as? String == "h2" } }
        edit("d-k") { list in
            if let i = list.firstIndex(where: { $0["id"] as? String == "k2" }) {
                list[i] = ex("k2", "Romanian Deadlift", "ham", 4, cat: "c-free-compound")
            }
        }
        edit("d-c") { $0.insert(ex("c5", "45° Back Extension", "ham", 2, type: "isolation", cat: "c-stable"), at: 3) }
        b["days"] = days
        return b
    }

    /// FIXTURE for the coverage read (mezo-r36n9.114): the server's fixed phrases (`CoverageRules`), one proposal each
    /// from the fixture catalogue. A gap closes once its proposed exercise is in the sent week.
    static func coverage(_ req: [String: Any]) -> [String: Any] {
        guard UserDefaults.standard.string(forKey: "previewBlokkHiany") != "none" else { return ["findings": []] }
        let days = req["days"] as? [[String: Any]] ?? []
        let ids = Set(days.flatMap { ($0["catalogIds"] as? [String]) ?? [] }.map { $0.lowercased() })
        func item(_ name: String) -> [String: Any] { catalog.first { $0["name"] as? String == name } ?? [:] }
        func on(_ weekday: Int) -> Int {
            days.contains { $0["dayIndex"] as? Int == weekday } ? weekday : (days.first?["dayIndex"] as? Int ?? 0)
        }
        func finding(group: String, code: String, pattern: String, muscles: [String], verdict: String, why: String,
                     exercise: String, reason: String, day: Int, reps: (Int, Int)) -> [String: Any]? {
            let e = item(exercise)
            guard let id = e["id"] as? String, !ids.contains(id.lowercased()) else { return nil }
            return ["group": group, "code": code, "missingPattern": pattern, "muscles": muscles, "verdictText": verdict, "whyText": why,
                    "proposal": ["exercise": e, "reasonText": reason, "signals": ["same-role"], "lastTopSet": NSNull(),
                                 "prescription": ["workingSets": 3, "repMin": reps.0, "repMax": reps.1, "targetRIR": 2, "restSec": 90],
                                 "dayIndex": on(day)]]
        }
        let findings = [
            finding(group: "ham", code: "HAM_NO_KNEE_FLEXION", pattern: "knee-flexion", muscles: ["ham"],
                    verdict: "Hiányzik a lábhajlítás — a combhajlítót most csak csípőből hajlítással edzed.",
                    why: "A combhajlító két ízületen dolgozik: a csípőből hajlítás a csípő felől, a lábhajlítás a térd felől terheli. A kettő együtt adja a teljes munkát.",
                    exercise: "Leg Curl", reason: "Stabil, könnyű benne terhelni — izomépítéshez jó.", day: 3, reps: (10, 15)),
            finding(group: "back", code: "BACK_NO_VERTICAL_PULL", pattern: "vertical-pull", muscles: ["back-wide"],
                    verdict: "Hiányzik a felülről húzás — a hátadat most csak evezéssel edzed.",
                    why: "Az evezés inkább a hát közepét, a felülről húzás inkább a hát szélességét építi. A kettő együtt adja a teljes hátat.",
                    exercise: "Lat Pulldown · Pronated", reason: "Ezen a héten kevés jut erre az izomra.", day: 0, reps: (8, 12)),
        ].compactMap { $0 }
        return ["findings": findings]
    }

    private static func baseBlock() -> [String: Any] {
        ["id": "b0000000-0000-4000-8000-0000000000aa", "title": "V-forma és kar", "shortTitle": "V-forma és kar", "status": "active",
         "weeks": 6, "currentWeek": 2, "phaseCurve": ["MEV", "MAV", "MAV", "MAV", "MRV", "Deload"],
         "musclePriorities": ["back": "emphasize", "biceps": "emphasize", "shoulder": "maintain", "chest": "maintain",
                              "triceps": "maintain", "quad": "maintain", "ham": "maintain", "glute": "maintain"],
         "sportGroups": [], "techniquesEnabled": true, "weeklyReviewMode": "manual",
         "days": [
            ["id": "d-h", "day": "Hét", "type": "Hát és bicepsz", "muscle": "back", "exercises": [
                ex("h1", "Chest Supported Row", "back-mid", 4, cat: "c-stable").merging(
                    ["repMin": 6, "repMax": 8, "overrides": ["repRange"], "anchorWeightKg": 62.5]) { $1 },
                ex("h2", "Lat Pulldown · Neutral", "back-wide", 2, cat: "c-long", technique: "rest_drop", source: "planner"),
                ex("h3", "Preacher Curl", "biceps-short", 3, type: "isolation", cat: "c-long"),
                ex("h4", "Hammer Curl", "biceps-brachialis", 3, type: "isolation", cat: "c-free-iso"),
                ex("h5", "Cable Lateral Raise", "shoulder-side", 2, type: "isolation", cat: "c-stable"),
                ex("h6", "Pallof Press", "core", 2, type: "isolation")]],
            ["id": "d-k", "day": "Ked", "type": "Láb és kar", "muscle": "quad", "exercises": [
                ex("k1", "Leg Press", "quad", 3, cat: "c-stable"),
                ex("k2", "Seated Leg Curl", "ham", 2, type: "isolation", cat: "c-long"),
                ex("k3", "Hip Thrust", "glute", 2, cat: "c-free-compound"),
                ex("k4", "Tricep Pushdown", "triceps-lateral", 2, type: "isolation", cat: "c-stable")]],
            ["id": "d-s", "day": "Sze", "type": "Ugrás és stabilitás", "muscle": "core", "exercises": [
                ex("s1", "Side Plank", "core", 2, type: "isolation"),
                ex("s2", "Pogo Hops", "quad", 2, type: "plyo", counts: false)]],
            ["id": "d-c", "day": "Csü", "type": "Bicepsz és hát", "muscle": "biceps", "exercises": [
                ex("c1", "One-Arm Cable Row", "back-mid", 3, cat: "c-stable"),
                ex("c2", "Chest Supported Row", "back-mid", 2, cat: "c-stable", technique: "rest_drop"),
                ex("c3", "Incline DB Curl", "biceps-long", 3, type: "isolation", cat: "c-long"),
                ex("c4", "Machine Chest Press", "chest-mid", 2, cat: "c-stable")]],
            ["id": "d-p", "day": "Pén", "type": "Könnyű kar", "muscle": "triceps", "exercises": [
                ex("p1", "Cable Overhead Extension", "triceps-long", 2, type: "isolation", cat: "c-long"),
                ex("p2", "Bird Dog", "core", 2, type: "isolation")]],
            // Rest days: the editor can put exercises on them.
            ["id": "d-sz", "day": "Szo", "type": "Pihenőnap", "muscle": "core", "exercises": []],
            ["id": "d-v", "day": "Vas", "type": "Pihenőnap", "muscle": "core", "exercises": []]]]
    }

    static var catalog: [[String: Any]] {
        // `gear` + `challengeAllowed` follow the server's rule (decision #72): every non-plyo exercise but a free-weight
        // compound may take the day's challenge.
        [["id": "c-stable", "name": "stable", "stability": "stable", "lengthenedFriendly": false, "gear": ["machine"], "challengeAllowed": true,
          "allowedTechniques": ["rest_drop", "drop", "myo", "rest_pause"]],
         ["id": "c-long", "name": "lengthened", "stability": "stable", "lengthenedFriendly": true, "gear": ["cable"], "challengeAllowed": true,
          "allowedTechniques": ["rest_drop", "drop", "myo", "rest_pause", "partials"]],
         ["id": "c-free-iso", "name": "free isolation", "type": "isolation", "stability": "free", "lengthenedFriendly": false,
          "gear": ["dumbbell"], "challengeAllowed": true, "allowedTechniques": ["myo", "rest_drop", "drop"]],
         ["id": "c-free-compound", "name": "free compound", "type": "compound", "stability": "free", "lengthenedFriendly": false,
          "gear": ["barbell"], "challengeAllowed": false, "allowedTechniques": ["top_pause"]]]
        + listed.enumerated().map { n, e in
            ["id": String(format: "c0000000-0000-4000-8000-%012d", 100 + n), "name": e.0, "muscle": e.1, "type": e.2,
             "stability": e.3 ? "stable" : "free", "lengthenedFriendly": false,
             "gear": e.3 ? ["machine"] : [e.2 == "compound" ? "barbell" : "dumbbell"],
             "secondaryMuscles": e.0 == "Chest Supported Row" ? ["biceps", "shoulder"] : [],
             "challengeAllowed": e.2 != "plyo" && !(e.2 == "compound" && !e.3),
             "allowedTechniques": e.0 == "Hammer Curl" ? ["myo", "rest_drop", "drop"]
                : e.0 == "Hip Thrust" ? ["top_pause"]
                : e.3 ? ["rest_drop", "drop", "myo", "rest_pause"] : [],
             "imageStartUrl": pictures[e.0].map { "/exercises/\($0)-a.jpg" } as Any? ?? NSNull()]
        }
    }

    /// The real catalogue's demo stills for the rows that have one (the others draw the quiet tile).
    private static let pictures: [String: String] = [
        "Seated Cable Row · Neutral": "seated-cable-row-neutral", "Machine High Row": "machine-high-row",
        "Chest-Supported T-Bar Row": "chest-supported-t-bar-row", "Single-Arm DB Row": "single-arm-db-row",
        "T-Bar Row": "t-bar-row", "Barbell Row": "barbell-row", "Lat Pulldown · Pronated": "lat-pulldown-pronated",
        "Single-Arm Lat Pulldown": "single-arm-lat-pulldown", "Straight-Arm Pulldown": "straight-arm-pulldown",
        "Pull-Up": "pull-up", "Pec Deck": "pec-deck", "Cable Fly": "cable-fly", "DB Bench Press": "db-bench-press",
        "Incline DB Press": "incline-db-press", "Low-to-High Cable Fly": "low-to-high-cable-fly",
        "Cable Curl": "cable-curl", "Spider Curl": "spider-curl", "Hack Squat": "hack-squat",
        "Leg Extension": "leg-extension"]

    /// The day editor's full list (FIXTURE: real catalogue names).
    private static let listed: [(String, String, String, Bool)] = [
        ("Seated Cable Row · Neutral", "back-mid", "compound", true), ("Machine High Row", "back-mid", "compound", true),
        ("Chest-Supported T-Bar Row", "back-mid", "compound", true), ("Single-Arm DB Row", "back-mid", "compound", false),
        ("T-Bar Row", "back-mid", "compound", false), ("Barbell Row", "back-mid", "compound", false),
        ("Lat Pulldown · Pronated", "back-wide", "compound", true), ("Single-Arm Lat Pulldown", "back-wide", "compound", true),
        ("Straight-Arm Pulldown", "back-wide", "isolation", true), ("Pull-Up", "back-wide", "compound", false),
        ("Pec Deck", "chest-mid", "isolation", true), ("Incline Machine Press", "chest-upper", "compound", true),
        ("Incline DB Press", "chest-upper", "compound", false), ("Low-to-High Cable Fly", "chest-upper", "isolation", true),
        ("Cable Fly", "chest-mid", "isolation", true), ("DB Bench Press", "chest-mid", "compound", false),
        ("Machine Lateral Raise", "shoulder-side", "isolation", true), ("Reverse Pec Deck", "shoulder-rear", "isolation", true),
        ("Cable Curl", "biceps-long", "isolation", true), ("Spider Curl", "biceps-short", "isolation", false),
        ("Single-Arm Pushdown", "triceps-medial", "isolation", true), ("Hack Squat", "quad", "compound", true),
        ("Leg Extension", "quad", "isolation", true), ("Leg Curl", "ham", "isolation", true),
        ("Machine Hip Abduction", "glute", "isolation", true), ("Cable Kickback", "glute", "isolation", true),
        ("Seated Calf Raise", "calf", "isolation", true), ("Cable Crunch", "core", "isolation", true),
        ("Chest Supported Row", "back-mid", "compound", true), ("Cable Lateral Raise", "shoulder-side", "isolation", true)]

    /// FIXTURE for the add/swap read: real catalogue names, reasons only from the server's fixed phrase table
    /// (`SubstituteReason`). Swap: five for the back (the approved spike's picks), else three of the muscle. Add: the
    /// picked fine tokens (`muscles`, mezo-r36n9.127) dealt round-robin like the server's `rankForTokens`; a legacy
    /// coarse `muscle` takes its group's tokens; nothing picked = the fixture week's under-band groups (back, chest, shoulder — what its evaluator marks below).
    static func suggestions(_ req: [String: Any]) -> [String: Any] {
        func pick(_ name: String, _ reason: String, top: [String: Any]? = nil, rx: Bool = true) -> [String: Any]? {
            guard let item = catalog.first(where: { $0["name"] as? String == name }) else { return nil }
            let prescription: [String: Any] = ["workingSets": 3, "repMin": 8, "repMax": 12, "targetRIR": 2, "restSec": 90]
            return ["exercise": item, "reasonText": reason, "signals": ["same-role"],
                    "lastTopSet": top as Any? ?? NSNull(), "prescription": rx ? prescription : NSNull()]
        }
        let picks: [[String: Any]?]
        if req["mode"] as? String == "add" {
            let underBand: Set<String> = ["back", "chest", "shoulder"]
            let tokens: [String] = {
                if let m = req["muscles"] as? [String], !m.isEmpty { return SubMuscles.ordered(Set(m)) }
                if let g = req["muscle"] as? String { return SubMuscles.order.filter { coarseMuscle($0) == g } }
                return SubMuscles.order.filter { underBand.contains(coarseMuscle($0)) }
            }()
            let taken = Set((req["dayCatalogIds"] as? [String]) ?? [])
            var buckets = tokens.map { t in listed.filter { $0.1 == t && $0.2 != "plyo" } }
            var dealt: [(String, String, String, Bool)] = []
            while dealt.count < 5, buckets.contains(where: { !$0.isEmpty }) {
                for i in buckets.indices where !buckets[i].isEmpty && dealt.count < 5 { dealt.append(buckets[i].removeFirst()) }
            }
            let tops: [String: [String: Any]] = ["Seated Cable Row · Neutral": ["weightKg": 55, "reps": 10],
                                                 "Incline DB Press": ["weightKg": 30, "reps": 8],
                                                 "Single-Arm Lat Pulldown": ["weightKg": 32.5, "reps": 12]]
            let plain = ["Stabil, könnyű benne terhelni — izomépítéshez jó.", "Megnyújtott helyzetben is jól terhel.",
                         "Illik ehhez a naphoz.", "Ehhez van eszközöd."]
            picks = dealt.enumerated().compactMap { i, e in
                let id = catalog.first { $0["name"] as? String == e.0 }?["id"] as? String ?? ""
                if taken.contains(id.lowercased()) { return nil }
                let reason = underBand.contains(coarseMuscle(e.1)) ? "Ezen a héten kevés jut erre az izomra."
                    : tops[e.0] != nil ? "Ezt már csináltad, így látod, hol tartasz." : plain[i % plain.count]
                return pick(e.0, reason, top: tops[e.0])
            }
        } else {
            let muscle = coarseMuscle((req["outgoing"] as? [String: Any])?["muscle"] as? String ?? "")
            if muscle == "back" {
                picks = [
                    pick("Seated Cable Row · Neutral", "Ugyanazt a munkát végzi a tervben, ezt már csináltad, így látod, hol tartasz.",
                         top: ["weightKg": 55, "reps": 10]),
                    pick("Chest-Supported T-Bar Row", "Ugyanazt a munkát végzi a tervben, stabil, könnyű benne terhelni — izomépítéshez jó."),
                    pick("Machine High Row", "Ugyanazt a munkát végzi a tervben, vezetett mozgás, kíméletesebb az ízületnek."),
                    pick("Single-Arm DB Row", "Ugyanazt a munkát végzi a tervben, és ehhez van eszközöd.", top: ["weightKg": 30, "reps": 10]),
                    pick("Straight-Arm Pulldown", "Ugyanazt az izmot éri, de izolált mozgásként, megnyújtott helyzetben is jól terhel.",
                         top: ["weightKg": 25, "reps": 15], rx: false)]
            } else {
                picks = listed.filter { coarseMuscle($0.1) == muscle }.prefix(3).map {
                    pick($0.0, "Ugyanazt a munkát végzi a tervben, és ehhez van eszközöd.")
                }
            }
        }
        let noKit = catalog.first { $0["name"] as? String == "T-Bar Row" }?["id"] as? String ?? ""
        let hurt = catalog.first { $0["name"] as? String == "Barbell Row" }?["id"] as? String ?? ""
        return ["suggestions": picks.compactMap { $0 },
                "labels": [["catalogId": noKit, "label": "NO_EQUIPMENT"], ["catalogId": hurt, "label": "HURT_BEFORE"]]]
    }

    private static let landmarks: [String: (Int, Int, Int)] = [
        "back": (10, 16, 22), "biceps": (6, 10, 14), "shoulder": (8, 12, 18), "chest": (8, 14, 20),
        "triceps": (6, 10, 14), "quad": (8, 12, 18), "ham": (6, 10, 14), "glute": (8, 12, 18)]
    private static let order = ["back", "biceps", "shoulder", "chest", "triceps", "quad", "ham", "glute"]

    /// FIXTURE evaluator — imitates the server so the review can be walked offline.
    static func evaluate(_ req: [String: Any]) -> [String: Any] {
        let days = req["days"] as? [[String: Any]] ?? []
        let tiers = req["musclePriorities"] as? [String: String] ?? [:]
        // Two alternating weeks: the answer is the asked week's, the day indices stay the whole plan's.
        let asked = req["weekVariant"] as? String ?? "A"
        func inWeek(_ d: Int, _ letter: String) -> Bool { (days[d]["weekVariant"] as? String).map { $0 == letter } ?? true }
        func counted(_ letter: String) -> [String: Int] {
            days.indices.filter { inWeek($0, letter) }.flatMap { (days[$0]["exercises"] as? [[String: Any]]) ?? [] }
                .filter { $0["countsTowardVolume"] as? Bool != false && $0["type"] as? String != "plyo" }
                .reduce(into: [:]) { $0[coarseMuscle($1["muscle"] as? String ?? ""), default: 0] += $1["workingSets"] as? Int ?? 0 }
        }
        var perDay: [String: [Int: Int]] = [:]
        var rows: [String: [(Int, Int, Int)]] = [:] // muscle → (day, exercise, sets)
        for (d, day) in days.enumerated() where inWeek(d, asked) {
            for (e, ex) in ((day["exercises"] as? [[String: Any]]) ?? []).enumerated() {
                guard ex["countsTowardVolume"] as? Bool != false, ex["type"] as? String != "plyo" else { continue }
                let m = coarseMuscle(ex["muscle"] as? String ?? "")
                let sets = ex["workingSets"] as? Int ?? 0
                perDay[m, default: [:]][d, default: 0] += sets
                rows[m, default: []].append((d, e, sets))
            }
        }
        var muscles: [[String: Any]] = []
        for m in order {
            guard let (mev, mav, mrv) = landmarks[m], let list = rows[m] else { continue }
            let tier = tiers[m] ?? "grow"
            let low = tier == "maintain" ? Int((Double(mev) / 3).rounded(.up)) : (tier == "emphasize" ? mav - 2 : mev)
            let high = tier == "maintain" ? mev - 1 : (tier == "emphasize" ? mrv : mav)
            let weekly = list.map(\.2).reduce(0, +)
            let fit = weekly < low ? "below" : (weekly > high ? "above" : "inside")
            var proposal: [[String: Any]] = []
            if fit == "below", let first = list.min(by: { $0.2 < $1.2 }) {
                proposal = [["dayIndex": first.0, "exerciseIndex": first.1, "delta": min(5 - first.2, low - weekly)]]
                    .filter { ($0["delta"] as? Int ?? 0) > 0 }
            } else if fit == "above", let top = list.max(by: { $0.2 < $1.2 }) {
                proposal = [["dayIndex": top.0, "exerciseIndex": top.1, "delta": -min(top.2 - 1, weekly - high)]]
            }
            muscles.append(["muscle": m, "tier": tier, "band": ["low": low, "high": high, "limit": mrv, "sportAdjusted": false],
                            "weeklySets": weekly, "fit": fit, "diff": fit == "below" ? low - weekly : (fit == "above" ? high - weekly : 0),
                            "spread": (perDay[m] ?? [:]).sorted { $0.key < $1.key }.map { ["dayIndex": $0.key, "sets": $0.value] },
                            "proposal": proposal, "proposalBlocked": proposal.isEmpty && fit != "inside",
                            "basis": ["source": tier == "maintain" ? "maintain_third" : "landmarks_rp"]])
        }
        let dayEvals: [[String: Any]] = days.enumerated().filter { inWeek($0.offset, asked) }.map { d, day in
            let ex = (day["exercises"] as? [[String: Any]]) ?? []
            let sets = ex.map { $0["workingSets"] as? Int ?? 0 }.reduce(0, +)
            let caps = perDay.compactMap { m, byDay -> [String: Any]? in
                guard let s = byDay[d], s > 8 else { return nil }
                return ["muscle": m, "sets": s, "cap": 8]
            }
            return ["dayIndex": d, "day": day["day"] as? String ?? "", "minutesEstimate": ex.isEmpty ? 0 : Self.minutes(ex, styled: req["trainingStyle"] != nil),
                    "sessionCapWarnings": caps, "exerciseCapWarnings": [], "sportSameDay": ["Hét", "Sze", "Pén"].contains(day["day"] as? String ?? "")]
        }
        let known = Set(order.filter { landmarks[$0] != nil })
        let weeks = ["A", "B"].map { counted($0).filter { known.contains($0.key) } }
        let phases = req["phaseCurve"] as? [String] ?? []
        // The server's path starts at the current week; only the A–B review needs that here.
        let first = abState == "fut" ? 2 : abState == "konnyu" ? 6 : 0
        let path: [[String: Any]] = phases.enumerated().dropFirst(first).map { w, phase in
            let ms = weeks[w % 2].reduce(into: [String: Int]()) { out, kv in
                let tier = tiers[kv.key] ?? "grow"
                // The first round is the base for A and for B; the sets grow from the third week on.
                let up = days.count > 7 ? max(0, w - 1) : w
                let climb = tier == "emphasize" ? up : (tier == "grow" ? (days.count > 7 ? (up + 1) / 2 : w / 2) : 0)
                out[kv.key] = phase == "Deload" ? (kv.value + 1) / 2 : kv.value + climb
            }
            return ["week": w + 1, "phase": phase, "total": ms.values.reduce(0, +), "muscles": ms]
        }
        // FIXTURE recommendations: stable + lengthened → half reps, stable → rest-drop.
        // Like the server's TechniqueRules: a technique only on a stable (machine / cable) row.
        let catalog = Dictionary(uniqueKeysWithValues: Self.catalog.filter { $0["stability"] as? String == "stable" }
            .map { ($0["id"] as! String, $0["lengthenedFriendly"] as? Bool ?? false) })
        var recs: [[String: Any]] = []
        for (d, day) in days.enumerated() {
            for (e, ex) in ((day["exercises"] as? [[String: Any]]) ?? []).enumerated() {
                guard let cat = ex["catalogId"] as? String, let long = catalog[cat] else { continue }
                recs.append(["dayIndex": d, "exerciseIndex": e, "technique": long ? "partials" : "rest_drop",
                             "reason": long ? "lengthened_safe" : "stable_machine", "challengeFit": long])
            }
        }
        var out: [String: Any] = ["deficit": true, "sportDays": [0, 2, 4], "suggestedSportGroups": [], "muscles": muscles, "days": dayEvals,
                                  "path": path, "recommendations": recs]
        if let target = req["sessionMinutesTarget"] as? Int {
            let peak = path.filter { $0["phase"] as? String != "Deload" }.compactMap { $0["total"] as? Int }.max() ?? 0
            let trainingDays = days.indices.filter { inWeek($0, asked) && !((days[$0]["exercises"] as? [[String: Any]]) ?? []).isEmpty }.count
            out["budget"] = ["capacitySets": Self.capacity(target, days: trainingDays), "usedSets": peak,
                             "emphasizeCount": tiers.values.filter { $0 == "emphasize" }.count, "emphasizeMax": 2,
                             "raiseCost": muscles.reduce(into: [String: Int]()) { r, m in
                                 let t = m["tier"] as? String
                                 if t == "maintain" { r[m["muscle"] as! String] = 4 } else if t == "grow" { r[m["muscle"] as! String] = 6 }
                             }]
        }
        return out
    }

    /// The server's session-minutes model (`mezo.train.evaluator`): unstyled = 2.4 per working set + 1 per warm-up set
    /// + 6; styled = per set 40 s + its rest (else the flat figure) + 1 per exercise + 1 per warm-up set + 6.
    static func minutes(_ exercises: [[String: Any]], styled: Bool) -> Int {
        let working = exercises.map { $0["workingSets"] as? Int ?? 0 }.reduce(0, +)
        let warmups = exercises.map { $0["warmupSets"] as? Int ?? 0 }.reduce(0, +)
        var work = 2.4 * Double(working), transitions = 0.0
        if styled {
            work = exercises.map { e in
                Double(e["workingSets"] as? Int ?? 0) * (40 + Double(e["restSec"] as? Int ?? Int(2.4 * 60 - 40))) / 60
            }.reduce(0, +)
            transitions = Double(exercises.count)
        }
        return Int((work + Double(warmups) + transitions + 6).rounded(.toNearestOrAwayFromZero))
    }

    /// The server's capacity (`TierBudget`, unstyled): per day floor((target − 6 − 2) / (2.4 + 1/3)).
    static func capacity(_ target: Int, days: Int) -> Int {
        days * max(0, Int((Double(target - 8) / (2.4 + 1.0 / 3.0) + 1e-9).rounded(.down)))
    }

    // MARK: the candidates FIXTURE (mezo-r36n9.113)

    /// Weekly working sets per muscle at Tartás · Építés · Hangsúly (the spike's numbers).
    private static let tierSets: [String: (Int, Int, Int)] = [
        "back": (4, 9, 14), "chest": (4, 8, 13), "shoulder": (3, 8, 13), "biceps": (2, 6, 10), "triceps": (2, 6, 10),
        "quad": (4, 8, 13), "ham": (3, 6, 10), "glute": (2, 5, 9), "calf": (3, 6, 10), "core": (2, 4, 6)]
    private static let upper: Set<String> = ["back", "chest", "shoulder", "biceps", "triceps"]
    private static let names: [String: String] = [
        "back": "Seated Cable Row · Neutral", "chest": "Incline Machine Press", "shoulder": "Machine Lateral Raise",
        "biceps": "Cable Curl", "triceps": "Single-Arm Pushdown", "quad": "Hack Squat", "ham": "Leg Curl",
        "glute": "Machine Hip Abduction", "calf": "Seated Calf Raise", "core": "Cable Crunch"]

    private static func sets(_ muscle: String, _ tier: String) -> Int {
        let t = tierSets[muscle] ?? (2, 5, 8)
        return tier == "maintain" ? t.0 : (tier == "emphasize" ? t.2 : t.1)
    }

    /// The walk's days look like his: at most four sets of one exercise, another one each day, from the catalogue.
    private static func walkRows(_ row: [String: Any], day: Int) -> [[String: Any]] {
        let muscle = row["muscle"] as? String ?? "", total = row["workingSets"] as? Int ?? 0
        let pool = listed.enumerated().filter { coarseMuscle($0.element.1) == muscle && $0.element.2 != "plyo" }
        guard !pool.isEmpty else { return [row] }
        let n = min(pool.count, max(1, Int((Double(total) / 4).rounded(.up))))
        return (0..<n).map { k in
            let (at, e) = pool[(day * n + k) % pool.count]
            var r = row
            r["name"] = e.0; r["muscle"] = e.1; r["type"] = e.2
            r["catalogId"] = String(format: "c0000000-0000-4000-8000-%012d", 100 + at)
            r["workingSets"] = total / n + (k < total % n ? 1 : 0)
            r["warmupSets"] = k == 0 ? row["warmupSets"] : 0
            if e.2 == "isolation" { r["repMin"] = 10; r["repMax"] = 15 }
            return r
        }
    }

    /// FIXTURE for POST /meso-plans/candidates: Felső / Alsó and Teljes test built from the tiers, evaluated with the
    /// fixture evaluator (server minutes formula); a split whose longest day passes the target is offered, else the
    /// closest one comes back with the fixes. Peak week = week 1 + 2 sets per Hangsúly muscle.
    static func candidates(_ req: [String: Any]) -> [String: Any] {
        let days = req["daysOfWeek"] as? [String] ?? []
        let weeks = req["weeks"] as? Int ?? 6
        let tiers = req["priorities"] as? [String: String] ?? [:]
        let target = req["sessionMinutesTarget"] as? Int ?? 60
        let muscles = Array(tierSets.keys).sorted()
        func tier(_ m: String) -> String { tiers[m] ?? "grow" }
        func build(_ key: String) -> (label: String, days: [[String: Any]]) {
            let full = key == "full"
            let dayMuscles: [[String]] = days.indices.map { i in
                full ? muscles : muscles.filter { upper.contains($0) == (i % 2 == 0) }
            }
            let built: [[String: Any]] = days.enumerated().map { i, token in
                let ms = dayMuscles[i]
                let exercises: [[String: Any]] = ms.compactMap { m in
                    let hits = dayMuscles.filter { $0.contains(m) }.count
                    let before = dayMuscles[..<i].filter { $0.contains(m) }.count
                    let total = sets(m, tier(m))
                    let share = total / hits + (before < total % hits ? 1 : 0)
                    guard share > 0 else { return nil }
                    return ["name": names[m] ?? m, "muscle": m, "warmupSets": ["back", "chest", "quad"].contains(m) ? 1 : 0,
                            "workingSets": share, "repMin": 8, "repMax": 12, "targetRIR": 2, "type": "compound",
                            "countsTowardVolume": true]
                }.flatMap { walking ? walkRows($0, day: i) : [$0] }
                return ["day": token, "type": full ? "Teljes test" : (i % 2 == 0 ? "Felső" : "Alsó"), "muscle": ms.first ?? "back",
                        "muscleAccent": false, "exercises": exercises]
            }
            return (full ? "Teljes test ×\(days.count)" : "Felső / Alsó", built)
        }
        let phases = (0..<weeks).map { $0 == weeks - 1 ? "Deload" : ($0 == 0 ? "MEV" : ($0 == weeks - 2 ? "MRV" : "MAV")) }
        let emphasized = tiers.values.filter { $0 == "emphasize" }.count
        let week1 = muscles.map { sets($0, tier($0)) }.reduce(0, +)
        let used = week1 + 2 * emphasized
        let budget: [String: Any] = [
            "capacitySets": capacity(target, days: days.count), "usedSets": used, "emphasizeCount": emphasized, "emphasizeMax": 2,
            "raiseCost": muscles.reduce(into: [String: Int]()) { r, m in
                switch tier(m) {
                case "maintain": r[m] = sets(m, "grow") - sets(m, "maintain")
                case "grow": r[m] = sets(m, "emphasize") - sets(m, "grow") + 2
                default: break
                }
            }]
        // The intake's week-1 keret: a raise is allowed while its cost still fits (the server re-ranks instead).
        let room = capacity(target, days: days.count) - week1
        let costs = budget["raiseCost"] as? [String: Int] ?? [:]
        let intake: [String: Any] = [
            "capacitySets": capacity(target, days: days.count), "usedSets": week1, "emphasizeCount": emphasized, "emphasizeMax": 2,
            "raiseAllowed": costs.reduce(into: [String: Bool]()) { r, kv in
                r[kv.key] = (tier(kv.key) == "grow" && emphasized >= 2) ? false : kv.value <= room
            }]
        let scored: [(key: String, c: [String: Any], longest: Int, warmups: Int)] = ["ul", "full"].map { key in
            let b = build(key)
            var evaluation = evaluate(["days": b.days, "musclePriorities": tiers, "phaseCurve": phases, "sessionMinutesTarget": target])
            evaluation["budget"] = budget
            let longest = (evaluation["days"] as? [[String: Any]] ?? []).compactMap { $0["minutesEstimate"] as? Int }.max() ?? 0
            let warmups = b.days.flatMap { ($0["exercises"] as? [[String: Any]]) ?? [] }.map { $0["warmupSets"] as? Int ?? 0 }.reduce(0, +)
            let template: [String: Any] = ["title": b.label, "weeks": weeks, "days": b.days]
            return (key, ["splitKey": key, "splitLabel": b.label, "template": template, "evaluation": evaluation], longest, warmups)
        }
        let fitting = scored.filter { $0.longest <= target }
        if fitting.isEmpty {
            let closest = scored.min { $0.longest < $1.longest }!
            var c = closest.c; c["recommended"] = false; c["reasons"] = []
            var fixes: [[String: Any]] = [["code": "more_minutes", "value": Int((Double(closest.longest) / 15).rounded(.up)) * 15]]
            if emphasized > 0 { fixes.append(["code": "fewer_emphasis"]) }
            if days.count < 6 { fixes.append(["code": "more_days"]) }
            return ["candidates": [c], "nothingFits": true, "fixes": fixes, "intakeBudget": intake]
        }
        let base = fitting.first!.warmups
        let offered: [[String: Any]] = fitting.enumerated().map { i, s in
            var c = s.c
            c["recommended"] = i == 0
            var reasons: [[String: Any]] = [["code": "fits_time", "value": s.longest]]
            if s.key == "full" { reasons.append(["code": "freq_high", "value": days.count]) } else { reasons.append(["code": "freq_2x"]) }
            if s.warmups > base { reasons.append(["code": "more_warmups", "value": (s.warmups - base) * 2]) }
            c["reasons"] = reasons
            return c
        }
        return ["candidates": offered, "nothingFits": false, "fixes": [], "intakeBudget": intake]
    }

    struct Line { let id, exercise, exerciseName, day, muscle, kind: String; let from, to: Double; let reasons: [String]; let dayIndex: Int }

    static let lines: [Line] = [
        Line(id: "a", exercise: "h2", exerciseName: "Lat Pulldown · Neutral", day: "Hét", muscle: "back", kind: "sets", from: 2, to: 3,
             reasons: ["all_sets_done", "felt_easy", "deficit_pace"], dayIndex: 0),
        Line(id: "b", exercise: "h1", exerciseName: "Chest Supported Row", day: "Hét", muscle: "back", kind: "weight", from: 62.5, to: 65,
             reasons: ["top_of_rep_range", "reserve_left"], dayIndex: 0),
        Line(id: "f", exercise: "c1", exerciseName: "One-Arm Cable Row", day: "Csü", muscle: "back", kind: "weight", from: 27.5, to: 30,
             reasons: ["top_of_rep_range", "next_plate"], dayIndex: 3),
        Line(id: "e", exercise: "c3", exerciseName: "Incline DB Curl", day: "Csü", muscle: "biceps", kind: "sets", from: 3, to: 4,
             reasons: ["room_in_band", "soreness_cleared"], dayIndex: 3),
        Line(id: "c", exercise: "k1", exerciseName: "Leg Press", day: "Ked", muscle: "quad", kind: "reps", from: 10, to: 11,
             reasons: ["tier_maintain"], dayIndex: 1),
        Line(id: "d", exercise: "k4", exerciseName: "Tricep Pushdown", day: "Ked", muscle: "triceps", kind: "reps", from: 13, to: 12,
             reasons: ["grind"], dayIndex: 1)]

    private func proposal() -> [String: Any] {
        let changing = Set(Self.lines.map(\.muscle))
        let before: [String: Int] = ["back": 11, "biceps": 9, "shoulder": 2, "chest": 2, "triceps": 4, "quad": 3, "ham": 2, "glute": 2]
        return ["id": "p0000000-0000-4000-8000-0000000000aa", "mesocycleId": "b0000000-0000-4000-8000-0000000000aa", "week": 3,
                "kind": "weekly", "status": proposalStatus, "mode": "manual", "createdAt": "2026-11-30T06:00:00Z",
                "lines": Self.lines.map { l -> [String: Any] in
                    var row: [String: Any] = ["id": l.id, "exerciseId": l.exercise, "exerciseName": l.exerciseName, "dayIndex": l.dayIndex,
                                              "dayName": l.day, "muscleGroup": l.muscle, "kind": l.kind, "from": l.from, "to": l.to,
                                              "reasons": l.reasons]
                    if l.id == "a" { row["note"] = "A lehúzásnál a hát a sorozat végén még friss — itt fér el a legjobban egy pihenős drop." }
                    if proposalStatus == "auto_applied" { row["decision"] = "accepted" } else if let d = decisions[l.id] { row["decision"] = d }
                    return row
                },
                "muscles": Self.order.map { m -> [String: Any] in
                    let n = Self.lines.filter { $0.muscle == m }.count
                    let tier = ["back": "emphasize", "biceps": "emphasize"][m] ?? "maintain"
                    return ["muscle": m, "tier": tier, "sportAdjusted": false, "setsBefore": before[m] ?? 0,
                            "setsAfter": before[m] ?? 0, "lineCount": n, "reasons": changing.contains(m) ? [] : ["tier_maintain"]]
                }]
    }
}

/// The preview pushes the terhelés page for a block (mezo-r36n9.358); a block is identified by its id.
extension BlockPlan: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif
