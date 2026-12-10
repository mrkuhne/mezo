#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime

// Fixture answers for Boop szakértői (mezo-r36n9.362). Invented data, „például” only. Launch:
// `-preview shell -szakertok confirm|answered|record|empty|offline|error` (+ `-szakertokPage YES` opens the page,
// `-szakertokScroll velemeny|merleg`). The default is the open question.

enum SzakertokPreview {
    static let ops: Set<String> = ["getSzakertokToday", "getSzakertokPage", "submitCharacterClaimFeedback"]

    private static let lock = NSLock()
    nonisolated(unsafe) private static var answered: Set<String> = []
    nonisolated(unsafe) private static var retired: Set<String> = []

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
        let kind = ((try? JSONSerialization.jsonObject(with: Data(sent.utf8))) as? [String: Any])?["kind"] as? String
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
                let first = opinions[0]
                return json(["available": true, "day": today, "cards": [[
                    "kind": "CONFIRM", "expertKey": first.expert, "claimId": first.id,
                    "answered": state == "answered" || answered.contains(first.id),
                    "title": "Boop · a Táplálkozód szerint", "body": first.text] as [String: Any]]])
            case "getSzakertokPage":
                if state == "empty" {
                    return json(["available": false, "experts": [], "opinionCount": 0, "closed": [], "records": [], "opinions": []])
                }
                return json(["available": true, "experts": SzakertokPreview.opinions.map(\.expert), "opinionCount": remaining.count,
                             "closed": [], "records": [],
                             "opinions": remaining.map { ["claimId": $0.id, "expertKey": $0.expert, "text": $0.text] }])
            default:
                let id = request.path?.split(separator: "/").dropLast().last.map(String.init) ?? ""
                answered.insert(id)
                if kind == "NEM_IGAZ" { retired.insert(id) }
                return json(["id": id])
            }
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
