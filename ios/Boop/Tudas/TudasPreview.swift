import Foundation
import HTTPTypes
import OpenAPIRuntime
import SwiftUI
import BoopCore
import BoopDesign

// Fixture answers for „Mit tud rólam Boop” (mezo-r36n9.319). Invented data, „például” only.
// `-tudas empty|offline|error` picks the state; `-previewTudas page|deck|review` opens the page on its own.

enum TudasPreview {
    static let ops: Set<String> = ["getLearningPause", "startLearningPause", "endLearningPause", "listFacts", "getPeopleBootstrap", "getKnowledgePortrait", "getFactUsage", "getFactEvidence",
                                   "updateFact", "confirmFact", "reopenFact", "forgetFact", "forgetFactVersion", "updatePersonFact", "undoPersonFact", "restorePersonFact"]

    private static let lock = NSLock()
    nonisolated(unsafe) private static var facts: [[String: Any]] = seedFacts()
    nonisolated(unsafe) private static var pauseState: [String: Any] =
        UserDefaults.standard.bool(forKey: "tudasPaused") ? ["paused": true, "plannedEndAt": NSNull(), "startedAt": "2026-12-10T10:00:00Z"] : ["paused": false]
    nonisolated(unsafe) private static var personFacts: [String: [[String: Any]]] = seedPeople()

    static var state: String? { UserDefaults.standard.string(forKey: "tudas") }

    static func reply(_ op: String, _ request: HTTPRequest, sent: String) -> (HTTPResponse, HTTPBody?)? {
        guard ops.contains(op) else { return nil }
        if state == "error" { return (HTTPResponse(status: .internalServerError), nil) }
        let path = request.path ?? ""
        let parts = path.split(separator: "?").first.map { $0.split(separator: "/").map(String.init) } ?? []
        let body = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any] ?? [:]
        return lock.withLock { () -> (HTTPResponse, HTTPBody?) in
            switch op {
            case "getLearningPause": return json(pauseState)
            case "startLearningPause":
                let d = body["duration"] as? String ?? "UNTIL_RESUMED"
                let midnight = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
                let end: Any = switch d {
                case "TODAY": ISO8601DateFormatter().string(from: midnight)
                case "UNTIL_MORNING": ISO8601DateFormatter().string(from: midnight.addingTimeInterval(7 * 3600))
                default: NSNull()
                }
                pauseState = ["paused": true, "plannedEndAt": end, "startedAt": day(0)]
                return json(pauseState)
            case "endLearningPause":
                pauseState = ["paused": false]
                return json(pauseState)
            case "listFacts": return json(state == "empty" ? [] : facts)
            case "getPeopleBootstrap":
                return json(["persons": state == "empty" ? [] : people.map { p in
                    var p = p; let mine = personFacts[p["id"] as! String] ?? []
                    p["facts"] = mine.filter { $0["active"] as? Bool == true }; p["letGoFacts"] = mine.filter { $0["active"] as? Bool == false }; return p }, "mentions": []])
            case "getKnowledgePortrait":
                return json(state == "empty" ? ["text": NSNull(), "groups": []] : ["text": portrait, "groups": groups,
                                                                               "generatedAt": "2026-12-10T06:00:00Z"])
            case "getFactUsage": return json(state == "empty" ? [] : usage)
            case "getFactEvidence": return json(evidence(parts.dropLast().last ?? ""))
            case "updateFact", "confirmFact":
                let id = op == "confirmFact" ? parts.dropLast().last ?? "" : parts.last ?? ""
                guard let i = facts.firstIndex(where: { $0["id"] as? String == id }) else { return (HTTPResponse(status: .notFound), nil) }
                if op == "confirmFact" {
                    facts[i]["reinforcementCount"] = (facts[i]["reinforcementCount"] as? Int ?? 0) + 1
                    facts[i]["ownerConfirmedAt"] = "2026-12-10T12:00:00Z"
                }
                if let t = body["factText"] as? String { facts[i]["factText"] = t }
                if let u = body["includeInPrompt"] as? Bool { facts[i]["includeInPrompt"] = u; facts[i]["mutedReason"] = u ? NSNull() : "user" }
                return json(facts[i])
            case "reopenFact":
                guard let i = facts.firstIndex(where: { $0["id"] as? String == parts.dropLast().last }) else { return (HTTPResponse(status: .notFound), nil) }
                for k in ["validTo", "endedHow", "canReopen"] { facts[i][k] = nil }
                facts[i]["ended"] = false
                return json(facts[i])
            case "forgetFact", "forgetFactVersion":
                facts.removeAll { $0["id"] as? String == parts.last }
                return (HTTPResponse(status: .noContent), nil)
            case "restorePersonFact":
                let pid = parts.count >= 3 ? parts[2] : ""
                guard let i = personFacts[pid]?.firstIndex(where: { $0["id"] as? String == parts.dropLast().last }) else { return (HTTPResponse(status: .notFound), nil) }
                personFacts[pid]?[i]["active"] = true
                return json(personFacts[pid]![i])
            case "updatePersonFact", "undoPersonFact":
                let pid = parts.count >= 3 ? parts[2] : "", fid = parts.last ?? ""
                guard let i = personFacts[pid]?.firstIndex(where: { $0["id"] as? String == fid }) else { return (HTTPResponse(status: .notFound), nil) }
                if op == "undoPersonFact" { personFacts[pid]?.remove(at: i); return (HTTPResponse(status: .noContent), nil) }
                if let t = body["factText"] as? String { personFacts[pid]?[i]["factText"] = t }
                return json(personFacts[pid]![i])
            default: return (HTTPResponse(status: .notFound), nil)
            }
        }
    }

    private static func json(_ object: Any) -> (HTTPResponse, HTTPBody?) {
        var h = HTTPFields(); h[.contentType] = "application/json"
        let data = (try? JSONSerialization.data(withJSONObject: object)) ?? Data("{}".utf8)
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(data))
    }

    // MARK: Fixtures

    private static func day(_ d: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: -d, to: Date()) ?? Date()
        return ISO8601DateFormatter().string(from: date)
    }

    private static func fact(_ id: String, _ text: String, _ cat: String, _ source: String = "chat", r: Int = 0, age: Int = 40,
                             muted: Bool = false, autoLearned: String? = nil) -> [String: Any] {
        ["id": id, "factText": text, "category": cat, "source": source, "includeInPrompt": !muted, "reinforcementCount": r,
         "mutedReason": muted ? "user" : NSNull(), "createdAt": day(age), "autoLearned": autoLearned ?? NSNull()]
    }

    /// Atlas 3.3 (mezo-r36n9.485.11): a fact whose validity is over (`ended`, `validTo`, `endedHow`).
    private static func ended(_ id: String, _ text: String, _ cat: String, to: String, how: String) -> [String: Any] {
        var f = fact(id, text, cat, age: 80); f["validFrom"] = "2026-09-01"; f["validTo"] = to; f["ended"] = true; f["endedHow"] = how; f["canReopen"] = true; return f
    }

    /// Earlier versions of a current fact, newest first.
    private static func withHistory(_ f: [String: Any], _ h: [[String: Any]]) -> [String: Any] {
        var f = f; f["validFrom"] = "2026-10-03"; f["ended"] = false; f["history"] = h; return f
    }

    private static func seedFacts() -> [[String: Any]] {
        [
            ended("x1", "Novemberben két hétig Lisszabonból dolgozol.", "life", to: "2026-11-28", how: "expired"),
            ended("x2", "Kedden és csütörtökön úszni jársz.", "train", to: "2026-10-31", how: "closed"),
            fact("h1", "Reggelente érzékeny a gyomrod, ezért 9 előtt nem eszel sokat.", "health", r: 2, age: 3),
            fact("h2", "A tejet növényire cseréled, mert nem bírod.", "health", "manual", age: 60),
            fact("h3", "A csípős étel este megfekszi a gyomrod.", "health", age: 55),
            fact("h4", "A bal térded hosszú futás után fáj, ezért 8 km fölé nem mész.", "health", r: 4, age: 37),
            fact("h5", "Lépcsőzés után jegeled a térded.", "health", age: 50),
            fact("h6", "Guggolásnál térdszalagot használsz.", "health", "weekly_review", r: 1, age: 58),
            fact("h7", "Kevés alvás után délután elfáradsz, és több édességet kívánsz.", "health", "pattern", r: 3, age: 44),
            fact("h8", "A kávét délután 2 után már nem iszod.", "health", "weekly_review", age: 58, muted: true),
            fact("h9", "Tavasszal pollenallergiád van.", "health", "question", age: 79),
            withHistory(fact("t1", "Hetente háromszor edzel, hétfőn, szerdán és pénteken.", "train", r: 5, age: 20), [
                ["text": "Hetente kétszer edzel, kedden és csütörtökön.", "from": "2026-09-14", "until": "2026-11-28", "how": "replaced"],
                ["text": "Hetente egyszer edzel, szombaton.", "until": "2026-09-14", "how": "corrected"],
            ]),
            fact("t2", "Reggel edzel, munka előtt.", "train", age: 1, autoLearned: "auto"),
            fact("t3", "A guggolás a kedvenc gyakorlatod.", "train", r: 1, age: 39),
            fact("t4", "A futópadot unod, inkább kint futsz.", "train", age: 59),
            fact("t5", "Hétvégén szívesen kirándulsz.", "train", "weekly_review", age: 51),
            fact("f1", "Napi 140 g fehérjét célzol meg.", "fuel", "manual", age: 30),
            fact("f2", "Hétköznap ebédre előre főzött ételt viszel.", "fuel", age: 6),
            fact("f3", "Szombatonként Annával főztök.", "fuel", r: 1, age: 53),
            fact("l1", "Korán kelő vagy, hétköznap 6:15-kor kelsz.", "life", r: 6, age: 25),
            fact("l2", "Este olvasással vezeted le a napot.", "life", age: 9, autoLearned: "remember"),
            fact("l3", "10 után már nem nézel képernyőt.", "life", "manual", age: 65),
            fact("l4", "Kedden és csütörtökön otthonról dolgozol.", "life", "manual", age: 63),
        ]
    }

    nonisolated(unsafe) private static let groups: [[String: Any]] = [
        ["topic": "health", "name": "Gyomor", "art": "meal-breakfast", "factIds": ["h1", "h2", "h3"]],
        ["topic": "health", "name": "Térd", "art": "ikon-hike", "factIds": ["h4", "h5", "h6"]],
        ["topic": "health", "name": "Alvás", "art": "ikon-sleep", "factIds": ["h7", "h8"]],
        ["topic": "train", "name": "Heti rend", "art": "edzes-dumbbell", "factIds": ["t1", "t2"]],
        ["topic": "train", "name": "Kedvencek", "art": "ikon-target", "factIds": ["t3", "t4"]],
        ["topic": "fuel", "name": "Célok", "art": "meal-main", "factIds": ["f1"]],
        ["topic": "fuel", "name": "Szokások", "art": "meal-snack", "factIds": ["f2", "f3"]],
        ["topic": "life", "name": "Reggel", "art": "ikon-morning", "factIds": ["l1"]],
        ["topic": "life", "name": "Este", "art": "ikon-evening", "factIds": ["l2", "l3"]],
    ]

    private static let portrait = "Korán kelő vagy, aki hetente háromszor edz, és a guggolást szereti a legjobban. Figyelsz a fehérjére, a térdedet kíméled, és ha keveset alszol, délutánra elfáradsz."

    nonisolated(unsafe) private static let usage: [[String: Any]] = [
        ["factId": "h4", "total": 14, "places": ["morning": 9, "chat": 3, "weekly": 2], "lastUsedAt": day(1),
         "recent": [["date": String(day(1).prefix(10)), "place": "chat", "question": "Mire figyeljek ma az edzésen?"],
                    ["date": String(day(2).prefix(10)), "place": "morning"],
                    ["date": String(day(5).prefix(10)), "place": "daySummary"]]],
        ["factId": "l1", "total": 22, "places": ["morning": 18, "weekly": 4], "lastUsedAt": day(0),
         "recent": [["date": String(day(0).prefix(10)), "place": "morning"]]],
        ["factId": "t1", "total": 11, "places": ["morning": 6, "chat": 4, "learning": 1], "lastUsedAt": day(1),
         "recent": [["date": String(day(1).prefix(10)), "place": "chat", "question": "Holnap mit edzek?"]]],
        ["factId": "h1", "total": 5, "places": ["morning": 3, "background": 2], "lastUsedAt": day(3)],
        ["factId": "h6", "total": 2, "places": ["background": 2], "lastUsedAt": day(10)],
        ["factId": "f1", "total": 7, "places": ["daySummary": 4, "chat": 3], "lastUsedAt": day(1)],
    ]

    private static func evidence(_ id: String) -> [[String: Any]] {
        switch id {
        case "h4": [["type": "record", "source": "chat", "date": String(day(37).prefix(10)),
                     "quote": "Megint fáj a térdem a 10 km után, inkább maradok 8 alatt."],
                    ["type": "record", "source": "journal", "date": String(day(23).prefix(10)),
                     "quote": "Rövid futás, a térd most nem jelzett."]]
        case "h5": [["type": "record", "source": "chat", "date": String(day(50).prefix(10)), "quote": "Lépcső után mindig jegelek egy kicsit."]]
        default: []
        }
    }

    nonisolated(unsafe) private static let people: [[String: Any]] = [
        ["id": "p1", "name": "Anna", "relationshipHu": "párod"],
        ["id": "p2", "name": "Bence", "relationshipHu": "barátod"],
        ["id": "p3", "name": "Éva", "relationshipHu": "édesanyád"],
    ]

    private static func seedPeople() -> [String: [[String: Any]]] {
        func pf(_ id: String, _ p: String, _ t: String) -> [String: Any] {
            ["id": id, "personId": p, "factText": t, "active": true, "includeInPrompt": true, "createdAt": day(30)]
        }
        /// What Atlas let go about them (mezo-r36n9.485.52).
        func letGo(_ id: String, _ p: String, _ t: String, age: Int, how: String, now: String? = nil) -> [String: Any] {
            var f = pf(id, p, t); f["active"] = false; f["retiredAt"] = day(age); f["retiredHow"] = how; f["replacedByText"] = now ?? NSNull(); return f
        }
        return ["p1": [letGo("g1", "p1", "Hétfőnként úszik.", age: 2, how: "replaced", now: "Keddenként úszik."), pf("a4", "p1", "Keddenként úszik."), pf("a1", "p1", "Vegetáriánus."), pf("a2", "p1", "Szombatonként együtt főztök."),
                       pf("a3", "p1", "Tavasszal félmaratont fut.")],
                "p2": [letGo("g2", "p2", "Új állást keres.", age: 9, how: "retracted"), pf("b1", "p2", "Vele jársz kirándulni."), pf("b2", "p2", "Ő ajánlotta a konditermet.")],
                "p3": [pf("e1", "p3", "Vasárnap hívod.")]]
    }
}

#if DEBUG
/// `-previewTudas page|deck|review`: the page alone on fixtures, no sign-in.
struct TudasPreviewRoot: View {
    let state: String
    @State private var store: TudasStore?
    @State private var pause: LearningPauseStore?

    var body: some View {
        Group {
            if let store {
                switch state {
                case "review":
                    PTudasReview(queue: store.page?.reviewQueue ?? []).environment(store)
                case "deck": TudasDeckPreview().environment(store)
                default: TudasScreen().environment(store)
                }
            } else {
                VK.ground.ignoresSafeArea()
            }
        }
        .environment(pause)
        .vkScheme()
        .task {
            let raw = RawJSONClient(transport: PreviewTransport(), baseURL: URL(string: "https://preview.invalid")!, token: { "preview" })
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("tudas-preview", isDirectory: true)
            if TudasPreview.state != "offline" { try? FileManager.default.removeItem(at: dir) }
            let s = TudasStore(client: TudasClient(raw: raw), cache: ServerCache(directory: dir))
            await s.load()
            pause = LearningPauseStore(client: LearningPauseClient(raw: raw))
            store = s
        }
    }
}

private struct TudasDeckPreview: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    var body: some View {
        // `-tudasGroup ended` opens a given group (default: the first topic's second one); `-tudasFact <id>` its start fact
        if let id = UserDefaults.standard.string(forKey: "tudasGroup") ?? store?.page?.topics.first?.groups.dropFirst().first?.id {
            TudasScreen(initialDeck: .init(groupID: id, startFactID: UserDefaults.standard.string(forKey: "tudasFact")))
        }
    }
}
#endif
