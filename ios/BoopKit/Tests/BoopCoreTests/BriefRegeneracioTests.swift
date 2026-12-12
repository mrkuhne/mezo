import Foundation
import Testing
@testable import BoopCore

/// The server's Regeneráció breakdown on the app's brief model (`mezo-r36n9.288.21`). Invented numbers.
struct BriefRegeneracioTests {
    private func brief(_ block: String) throws -> Brief { try Brief(json: Data(briefJSON(conflict: block).utf8)) }

    @Test func theBlockMaps() throws {
        let r = try #require(try brief(#""regeneracio":{"state":"ok","usedSignals":3,"possibleSignals":4,"warning":null,"sleepWeekAvgMin":409,"sleepTargetMin":480,"contributors":[{"key":"alvas","label":"Alvás","points":4,"detail":"Tegnap 6 ó 40 p","status":"used"},{"key":"pulzus","label":"Nyugalmi pulzus","points":null,"detail":"Ma még nem jött pulzus az órádról","status":"missing"}]},"#).regeneracio)
        #expect(r.state == .ok)
        #expect(r.usedSignals == 3)
        #expect(r.possibleSignals == 4)
        #expect(r.warning == nil)
        #expect(r.sleepWeekAvgMin == 409)
        #expect(r.contributors.map(\.points) == [4, nil])
    }

    @Test func anOlderServerSendsNone() throws {
        #expect(try brief("").regeneracio == nil)
    }

    @Test func aFutureSignalOrStatusDoesNotBreakTheBrief() throws {
        let r = try #require(try brief(#""regeneracio":{"state":"estimate","usedSignals":1,"possibleSignals":5,"contributors":[{"key":"hrv","label":"Szívritmus","points":2,"detail":"Új jel","status":"partial"}]},"#).regeneracio)
        #expect(r.contributors.first?.key == "hrv")
        #expect(r.contributors.first?.points == 2)
    }

    @Test func rowsSpeakAsOneSentence() {
        func row(_ p: Int?) -> String { Brief.Regeneracio.Contributor(key: "alvas", label: "Alvás", points: p, detail: "Tegnap 6 ó 40 p").spoken }
        #expect(row(4) == "Alvás: 4 pont fel. Tegnap 6 ó 40 p.")
        #expect(row(-4) == "Alvás: 4 pont le. Tegnap 6 ó 40 p.")
        #expect(row(0) == "Alvás: nem mozdította. Tegnap 6 ó 40 p.")
        #expect(row(nil) == "Alvás: nem számít bele. Tegnap 6 ó 40 p.")
    }
}
