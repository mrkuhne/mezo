#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime

// `-preview shell`: „Boop a napról” answers with invented text (például) for every past day; `-napErtekeles none`
// answers a day with no text, `-napErtekeles error` a failed read (`mezo-r36n9.327`).
extension PreviewTransport {
    static func dayReviewReply(_ op: String, _ request: HTTPRequest) -> (HTTPResponse, HTTPBody?)? {
        guard op == "getDayEvaluation" else { return nil }
        let date = (request.path ?? "").split(separator: "/").dropLast().last.map(String.init) ?? ""
        var h = HTTPFields(); h[.contentType] = "application/json"
        switch UserDefaults.standard.string(forKey: "napErtekeles") {
        case "error": return (HTTPResponse(status: .internalServerError), nil)
        case "none":
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(#"{"date":"\#(date)","state":"thin","narrative":[],"highlights":[],"dimensions":[]}"#))
        default:
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(#"""
            {"date":"\#(date)","state":"scored","narrative":[
             "Jó nap volt. Megvolt az edzés, és a tányér is rendben volt: a fehérje alig maradt el a céltól, a feldolgozatlan étel aránya a hét legjobbja.",
             "Egy dolog lóg ki: két napja fél egy után fekszel, és ma reggel ezt az energiád is mutatta. Ma este ez a legjobb befektetés."],
             "highlights":[{"kind":"win","label":"Megvolt az edzés"},{"kind":"win","label":"Jó tányér"},{"kind":"key","label":"Késő lefekvés"}],
             "dimensions":[]}
            """#))
        }
    }
}
#endif
