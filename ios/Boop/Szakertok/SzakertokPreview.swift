#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime

// Fixture answers for Boop szakértői (mezo-r36n9.362). Invented data, „például” only. Launch:
// `-preview shell -szakertok confirm|confirmlong|answered|record|empty|offline|error|tick|tickhours|tickplain|offer|result|resultthin|predictionnew|predictionhit|predictionmiss|scoreboard|waiting|ready|rich|pageempty`
// (+ `-szakertokPage YES` opens the page, `-szakertokScroll futo|joslat|merleg|velemeny`). The default is the open
// question. `rich` fills every page section (running + closed experiments, pending and resolved predictions, records,
// a long opinion); `pageempty` is an available page with nothing in it yet (every section's calm card). The experiment states answer the tick, the measurement and the decision like the server does.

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

    private static var opinions: [(id: String, expert: String, text: String)] {
        switch state {
        case "confirmlong": [longOpinion] + baseOpinions.dropFirst()
        case "rich": baseOpinions + [longOpinion, ("c-edzo-2", "edzo", "Pihenőnap után rendre több ismétlést csinálsz.")]
        case "pageempty": []
        default: baseOpinions
        }
    }

    /// A real-length opinion (150+ characters) — the phone walk 2026-12-11 showed these overflowing the card.
    private static let longOpinion = (id: "c-pszichologus-long", expert: "pszichologus", text: "A hét eleji reggeleken a fáradtság láthatóan rányomja a bélyegét az egész napodra, és ilyenkor a naplódban is gyakrabban írsz feszültségről, mint a hét többi napján.")

    private static let baseOpinions: [(id: String, expert: String, text: String)] = [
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
                if state == "waiting" {
                    return json(["available": true, "day": today, "cards": [waitingCard]])
                }
                if state == "ready" {
                    let first = opinions[0]
                    return json(["available": true, "day": today, "cards": [[
                        "kind": "CONFIRM", "expertKey": first.expert, "claimId": first.id, "answered": answered.contains(first.id),
                        "title": "Boop · a Táplálkozód szerint", "body": first.text] as [String: Any], readyCard]])
                }
                if state == "pageempty" {
                    return json(["available": true, "day": today, "cards": [[
                        "kind": "RECORD", "expertKey": "boop", "answered": false, "title": "Hét szakértő figyel rád",
                        "body": "0 véleményük van rólad"] as [String: Any]]])
                }
                if state == "record" {
                    return json(["available": true, "day": today, "cards": [[
                        "kind": "RECORD", "expertKey": "boop", "answered": false, "title": "Hét szakértő figyel rád",
                        "body": "\(remaining.count) véleményük van rólad"] as [String: Any]]])
                }
                if state.hasPrefix("tick") || state.hasPrefix("offer") || state.hasPrefix("result") || state == "rich" {
                    return json(["available": true, "day": today, "cards": experimentCards()])
                }
                if state.hasPrefix("prediction") || state == "scoreboard" {
                    return json(["available": true, "day": today, "cards": predictionCards()])
                }
                if state.hasPrefix("weekly") {
                    return json(["available": true, "day": today, "cards": weeklyCards()])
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
                                           "opinionCount": remaining.count,
                                           "closed": state == "pageempty" ? [] : closedExperiments, "records": pageRecords,
                                           "predictions": pagePredictions,
                             "opinions": remaining.map { ["claimId": $0.id, "expertKey": $0.expert, "text": $0.text] }]
                if state == "waiting" { page["dataStatus"] = waitingStatus }
                if state == "ready" { page["dataStatus"] = readyStatus }
                if state.hasPrefix("tick") || state == "rich" {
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

    private static var readyStatus: [String: Any] { [
        "needed": 4, "waiting": false,
        "metrics": [["key": "sleep_avg", "label": "alvás", "covered": 4],
                    ["key": "sleep_quality", "label": "alvásminőség", "covered": 4],
                    ["key": "energy", "label": "energia", "covered": 1]]] }

    /// Enough data, nothing proposed yet: the 05:40 job brings the first experiment and prediction tomorrow morning.
    private static var readyCard: [String: Any] {
        ["kind": "WAITING", "expertKey": "boop", "answered": false, "ready": true, "title": "Boop · holnap reggel érkezik",
         "value": "Az első kísérlet és jóslat úton van",
         "body": "Holnap reggel 6 óra körül egy szakértő javasol egy kéthetes kísérletet, és tesz egy jóslatot.",
         "dataStatus": readyStatus]
    }

    /// The page's predictions: pending first (soonest deadline), then the resolved ones (newest first).
    private static var pagePredictions: [[String: Any]] {
        guard state.hasPrefix("prediction") || state.hasPrefix("weekly") || state == "scoreboard" || state == "rich" else { return [] }
        let weekly: [[String: Any]] = state.hasPrefix("weekly") || state == "rich" ? [
            ["id": "w-2", "expertKey": "boop", "status": "pending", "weekly": true,
             "sentence": "A heti alvásátlagod 7 óra fölé megy, mert idén kevesebb késő esti edzésed van.",
             "value": "> 7", "metricLabel": "óra alvás · heti átlag", "baseline": "múlt héten 6,9",
             "note": "hétfő reggel kiderül"],
            ["id": "w-3", "expertKey": "boop", "status": "pending", "weekly": true,
             "sentence": "Legalább 5 edzést megcsinálsz, ahogy a tervben áll.",
             "value": "> 4", "metricLabel": "edzés a héten", "baseline": "múlt héten 4",
             "note": "hétfő reggel kiderül"],
        ] : []
        let weeklyDone: [[String: Any]] = state.hasPrefix("weekly") || state == "rich" ? [
            ["id": "w-1", "expertKey": "boop", "status": state == "weeklymiss" ? "miss" : "hit", "weekly": true,
             "sentence": "A heti alvásátlagod 7 óra alatt marad a sok esti röplabda miatt.",
             "value": "< 7", "metricLabel": "óra alvás · heti átlag", "note": "6,8 óra lett"],
        ] : []
        if state == "weeklydone" { return weeklyDone }
        return weekly + [
            ["id": "p-1", "expertKey": "edzo", "status": "pending",
             "sentence": "Ha ma 6 óránál kevesebbet alszol, holnap gyengébb lesz az edzésed.",
             "value": "< 6", "metricLabel": "óra alvás", "note": "Holnapután reggel kiderül."],
            ["id": "p-3", "expertKey": "szomnologus", "status": "pending",
             "sentence": "A hétvégén legalább fél órával tovább alszol.", "value": "> 7,5", "metricLabel": "óra alvás",
             "note": "december 15-én reggel kiderül."],
            ["id": "p-2", "expertKey": "doki", "status": "hit",
             "sentence": "A nehéz edzés utáni reggelen fáradtabbnak érzed magad.", "value": "< 6", "metricLabel": "energia",
             "note": "mért: 5,0"],
            ["id": "p-4", "expertKey": "pszichologus", "status": "miss",
             "sentence": "A barátokkal töltött este után jobb lesz a kedved.", "value": "> 7", "metricLabel": "energia",
             "note": "mért: 6,2"],
        ] + weeklyDone
    }

    /// Monday (mezo-r36n9.457): Boop's weekly card — last week closed, this week's new one — then an expert's card.
    private static func weeklyCards() -> [[String: Any]] {
        var weekly: [String: Any] = ["kind": "WEEKLY", "expertKey": "boop", "answered": false, "more": 1,
            "prediction": ["predictionId": "w-2", "value": "> 7", "metricLabel": "óra alvás · heti átlag",
                           "sentence": "A heti alvásátlagod 7 óra fölé megy, mert kevesebb késő esti edzésed van.",
                           "baseline": "múlt héten 6,9", "note": "hétfő reggel kiderül"] as [String: Any]]
        if state != "weeklynew" {
            let hit = state != "weeklymiss"
            weekly["result"] = ["predictionId": "w-1", "hit": hit,
                                "sentence": "A heti alvásátlagod 7 óra alatt marad a sok esti röplabda miatt.",
                                "note": hit ? "6,8 óra lett" : "7,3 óra lett"] as [String: Any]
        }
        let first = opinions[0]
        return [weekly, ["kind": "CONFIRM", "expertKey": first.expert, "claimId": first.id,
                         "answered": answered.contains(first.id), "title": "Boop · a Táplálkozód szerint",
                         "body": first.text] as [String: Any]]
    }

    private static var waitingStatus: [String: Any] { [
        "needed": 4, "waiting": true,
        "metrics": [["key": "sleep_avg", "label": "alvás", "covered": 2],
                    ["key": "sleep_quality", "label": "alvásminőség", "covered": 2],
                    ["key": "energy", "label": "energia", "covered": 1]]] }

    /// Nothing to start from yet: a pending-free, experiment-free account with two nights of sleep.
    private static var waitingCard: [String: Any] {
        ["kind": "WAITING", "expertKey": "boop", "answered": false, "title": "Boop · a kísérlet és a jóslat adatra vár",
         "value": "2/4", "body": "Két hétből legalább 4 napnyi alvás vagy reggeli kérdés kell. Most a legtöbb: 2 nap alvás.",
         "dataStatus": waitingStatus]
    }

    private static func days(ticked: Bool?) -> [String] {
        var d = ["done", "done", "missed", "done", "done", "pending"] + Array(repeating: "future", count: 8)
        if let ticked { d[5] = ticked ? "done" : "missed" }
        return d
    }

    /// Each expert's record on the page: one with ten or more (percentage), one with five, one with two.
    private static var pageRecords: [[String: Any]] {
        guard state.hasPrefix("prediction") || state.hasPrefix("weekly") || state == "scoreboard" || state == "rich" else { return [] }
        let boop: [[String: Any]] = state.hasPrefix("weekly") || state == "rich"
            ? [["expertKey": "boop", "total": 8, "hits": 5, "recent": [true, false, true, true, false, true, false, true]]] : []
        return boop + [
            ["expertKey": "edzo", "total": 12, "hits": 9, "percent": 75,
             "recent": [true, true, false, true, true, true, false, true, true, true]],
            ["expertKey": "szomnologus", "total": 5, "hits": 3, "recent": [true, false, true, true, false]],
            ["expertKey": "doki", "total": 2, "hits": 1, "recent": [true, false]],
        ]
    }

    /// The prediction states: a new prediction, a result that came true / did not, the best expert's record.
    private static func predictionCards() -> [[String: Any]] {
        switch state {
        case "predictionnew":
            return [["kind": "PREDICTION_NEW", "expertKey": "edzo", "predictionId": "p-1", "answered": false,
                     "title": "Boop · az Edződ jósol", "body": "Ha ma 6 óránál kevesebbet alszol, holnap gyengébb lesz az edzésed.",
                     "value": "< 6", "metricLabel": "óra alvás", "note": "Holnapután reggel kiderül."]]
        case "scoreboard":
            return [["kind": "RECORD", "expertKey": "edzo", "answered": false, "title": "Edző mérlege: 4/5 bejött",
                     "recent": [true, true, false, true, true], "total": 12, "hits": 9]]
        default:
            let hit = state == "predictionhit"
            return [["kind": "PREDICTION_RESULT", "expertKey": "edzo", "predictionId": "p-2", "answered": false,
                     "title": "Boop · az Edződ jóslata", "body": "Ha ma 6 óránál kevesebbet alszol, holnap gyengébb lesz az edzésed.",
                     "value": hit ? "Bejött" : "Nem jött be", "note": "mért: 5,7 óra",
                     "recent": hit ? [true, true, false, true, true] : [true, true, false, true, false],
                     "total": 12, "hits": hit ? 9 : 8]]
        }
    }

    private static var closedExperiments: [[String: Any]] { [
        ["id": "e-c1", "expertKey": "szomnologus", "title": "Képernyő nélkül 22:30 után", "status": "completed",
         "totalDays": 14, "verdict": "better", "decision": "kept", "yesMean": 7.4, "noMean": 6.6,
         "outcome": "A te adataidban az Igen napokon alvásminőség átlag 7,4 volt, a Nem napokon 6,6."],
        ["id": "e-c2", "expertKey": "edzo", "title": "Reggeli séta edzés előtt", "status": "completed", "totalDays": 14,
         "verdict": "same", "decision": "dropped", "yesMean": 6.1, "noMean": 6.0,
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
