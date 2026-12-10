#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime

// Fixture answers for Boop szakértői (mezo-r36n9.362). Invented data, „például” only. Launch:
// `-preview shell -szakertok confirm|answered|record|empty|offline|error|tick|tickhours|tickplain|offer|result|resultthin`
// (+ `-szakertokPage YES` opens the page, `-szakertokScroll futo|lezart|velemeny|merleg`). The default is the open
// question. The experiment states answer the tick, the measurement and the decision like the server does.

enum SzakertokPreview {
    static let ops: Set<String> = ["getSzakertokToday", "getSzakertokPage", "submitCharacterClaimFeedback",
                                   "tickSzakertokExperiment", "decideSzakertokExperiment"]

    private static let lock = NSLock()
    nonisolated(unsafe) private static var answered: Set<String> = []
    nonisolated(unsafe) private static var retired: Set<String> = []
    nonisolated(unsafe) private static var ticked: Bool?
    nonisolated(unsafe) private static var measured = false
    nonisolated(unsafe) private static var decided: String?

    static var state: String { UserDefaults.standard.string(forKey: "szakertok") ?? "confirm" }

    private static let opinions: [(id: String, expert: String, text: String)] = [
        ("c-taplalkozo", "taplalkozo", "A hét közepén rendre kevesebb fehérjét eszel."),
        ("c-edzo", "edzo", "A hét második felében erősebb vagy, mint hétfőn."),
        ("c-szomnologus", "szomnologus", "Hétvégén átlag másfél órával később fekszel le."),
        ("c-pszichologus", "pszichologus", "Edzés utáni estéken nyugodtabbnak írod magad."),
        ("c-doki", "doki", "A pulzusod a nehéz hetek után két napig magasabb marad."),
        ("c-drill", "drill", "A reggeli naplót a hét végén szoktad kihagyni."),
        ("c-antropologus", "antropologus", "A barátokkal töltött esték után jobb kedvvel kelsz."),
    ]

    static func reply(_ op: String, _ request: HTTPRequest, sent: String) -> (HTTPResponse, HTTPBody?)? {
        guard ops.contains(op) else { return nil }
        if state == "error" { return (HTTPResponse(status: .internalServerError), nil) }
        let body = (try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any]
        let kind = body?["kind"] as? String
        return lock.withLock { () -> (HTTPResponse, HTTPBody?) in
            let remaining = opinions.filter { !retired.contains($0.id) }
            switch op {
            case "getSzakertokToday":
                if state == "empty" { return json(["available": false, "day": today, "cards": []]) }
                if state == "record" {
                    return json(["available": true, "day": today, "cards": [[
                        "kind": "RECORD", "expertKey": "boop", "answered": false, "title": "Hét szakértő figyel rád",
                        "body": "\(remaining.count) véleményük van rólad"] as [String: Any]]])
                }
                if state.hasPrefix("tick") || state.hasPrefix("offer") || state.hasPrefix("result") {
                    return json(["available": true, "day": today, "cards": experimentCards()])
                }
                let first = opinions[0]
                return json(["available": true, "day": today, "cards": [[
                    "kind": "CONFIRM", "expertKey": first.expert, "claimId": first.id,
                    "answered": state == "answered" || answered.contains(first.id),
                    "title": "Boop · a Táplálkozód szerint", "body": first.text] as [String: Any]]])
            case "getSzakertokPage":
                if state == "empty" {
                    return json(["available": false, "experts": [], "opinionCount": 0, "closed": [], "records": [], "opinions": []])
                }
                var page: [String: Any] = ["available": true, "experts": SzakertokPreview.opinions.map(\.expert),
                                           "opinionCount": remaining.count, "closed": closedExperiments, "records": [],
                             "opinions": remaining.map { ["claimId": $0.id, "expertKey": $0.expert, "text": $0.text] }]
                if state.hasPrefix("tick") {
                    page["running"] = ["id": "e-1", "expertKey": "szomnologus", "title": "Képernyő nélkül 22:30 után",
                                       "metricLabel": "alvásminőség", "status": "active", "dayIndex": 6, "totalDays": 14,
                                       "days": days(ticked: ticked)] as [String: Any]
                }
                return json(page)
            case "tickSzakertokExperiment":
                if let did = body?["did"] as? Bool { ticked = did }
                if body?["value"] != nil { measured = true }
                return json(["id": "e-1"])
            case "decideSzakertokExperiment":
                decided = body?["decision"] as? String
                return json(["id": "e-1"])
            default:
                let id = request.path?.split(separator: "/").dropLast().last.map(String.init) ?? ""
                answered.insert(id)
                if kind == "NEM_IGAZ" { retired.insert(id) }
                return json(["id": id])
            }
        }
    }

    private static func days(ticked: Bool?) -> [String] {
        var d = ["done", "done", "missed", "done", "done", "pending"] + Array(repeating: "future", count: 8)
        if let ticked { d[5] = ticked ? "done" : "missed" }
        return d
    }

    private static var closedExperiments: [[String: Any]] { [
        ["id": "e-c1", "expertKey": "szomnologus", "title": "Képernyő nélkül 22:30 után", "status": "completed",
         "totalDays": 14, "verdict": "better", "decision": "kept",
         "outcome": "A te adataidban az Igen napokon alvásminőség átlag 7,4 volt, a Nem napokon 6,6."],
        ["id": "e-c2", "expertKey": "edzo", "title": "Reggeli séta edzés előtt", "status": "completed", "totalDays": 14,
         "verdict": "same", "decision": "dropped",
         "outcome": "A te adataidban az Igen napokon energia átlag 6,1 volt, a Nem napokon 6,0."],
    ] }

    /// The experiment states: the running experiment's tick (+ an opinion behind it), an offer, a finished result.
    private static func experimentCards() -> [[String: Any]] {
        switch state {
        case "offer":
            return [["kind": "EXPERIMENT_OFFER", "expertKey": "szomnologus", "experimentId": "e-2", "answered": decided != nil,
                     "title": "Képernyő nélkül 22:30 után",
                     "body": "Ha 22:30 után nem nézel képernyőt, nyugodtabban alszol el és jobb lesz az alvásod.",
                     "metricLabel": "alvásminőség", "totalDays": 14]]
        case "result", "resultthin":
            let thin = state == "resultthin"
            var card: [String: Any] = ["kind": "EXPERIMENT_RESULT", "expertKey": "szomnologus", "experimentId": "e-3",
                                       "answered": decided != nil, "title": "Képernyő nélkül 22:30 után",
                                       "metricLabel": "alvásminőség", "totalDays": 14, "verdict": thin ? "insufficient" : "better",
                                       "canExtend": thin,
                                       "body": thin ? "Kevés adat: 4 Igen és 9 Nem nap volt mérve."
                                                    : "A te adataidban az Igen napokon alvásminőség átlag 7,4 volt, a Nem napokon 6,6."]
            if !thin { card["value"] = "7,4 vs 6,6" }
            return [card]
        default:
            var tick: [String: Any] = ["kind": "TICK", "expertKey": "szomnologus", "experimentId": "e-1", "answered": ticked != nil,
                                       "title": "Képernyő nélkül 22:30 után", "body": "Képernyő nélkül voltál 22:30 után tegnap?",
                                       "metricLabel": state == "tickhours" ? "alvás (óra)" : "alvásminőség", "dayIndex": 6,
                                       "totalDays": 14, "days": days(ticked: ticked)]
            if state != "tickplain" && !measured {
                tick["ask"] = state == "tickhours"
                    ? ["metric": "sleep_avg", "label": "Hány órát aludtál?", "input": "hours", "day": today]
                    : ["metric": "sleep_quality", "label": "Milyen volt az alvásod minősége?", "input": "scale", "day": today]
            }
            let first = opinions[0]
            return [tick, ["kind": "CONFIRM", "expertKey": first.expert, "claimId": first.id, "answered": false,
                           "title": "Boop · a Táplálkozód szerint", "body": first.text]]
        }
    }

    private static var today: String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 12, c.day ?? 11)
    }

    private static func json(_ object: Any) -> (HTTPResponse, HTTPBody?) {
        var h = HTTPFields(); h[.contentType] = "application/json"
        let data = (try? JSONSerialization.data(withJSONObject: object)) ?? Data("{}".utf8)
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(data))
    }
}
#endif
