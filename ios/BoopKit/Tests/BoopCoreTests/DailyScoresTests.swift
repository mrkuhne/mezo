import Foundation
import Testing
@testable import BoopCore

/// The three daily rings of the new Ma page (spec §5.2–5.4, `mezo-r36n9.288.3`).
struct DailyScoresTests {
    private func brief(terheles: String = "", state: String = "okay", nights: Int = 20,
                       forma: String = #"{"key":"forma","score":78,"display":"78","caption":"A szokásod felett","headline":"Kipihent","sentence":"Jól pihentél."}"#,
                       alvas: String = #"{"key":"alvas","score":84,"display":"84","headline":"Jó éjszaka","sentence":"Hosszú alvás."}"#,
                       sleepMin: Int? = 466) throws -> Brief {
        var json = briefJSON(conflict: terheles)
        json = json.replacingOccurrences(of: #""state":"okay","nightsKnown":9"#, with: #""state":"\#(state)","nightsKnown":\#(nights)"#)
        json = json.replacingOccurrences(of: #"{"key":"forma","score":72,"display":"72","caption":"jó","headline":"Formában vagy","sentence":"Jól pihentél."}"#, with: forma)
        json = json.replacingOccurrences(of: #"{"key":"alvas","score":null,"display":"–","headline":"Nincs adat","sentence":"Az éjszaka nem látszik."}"#, with: alvas)
        if let sleepMin {
            json = json.replacingOccurrences(of: #""day":{"#, with: #""day":{"sleep":{"bedtime":"23:12","wakeup":"06:58","totalMin":\#(sleepMin),"hypnogram":[]},"#)
        }
        return try Brief(json: Data(json.utf8))
    }

    private func ring(_ rings: [ScoreRing], _ kind: ScoreKind) -> ScoreRing { rings.first { $0.kind == kind }! }

    @Test func nilBriefGivesThreeNoDataRings() {
        let rings = dailyScores(nil)
        #expect(rings.map(\.kind) == [.terheles, .regeneracio, .alvas])
        #expect(rings.allSatisfy { $0.percent == nil && $0.caption == "Nincs mai adat" })
    }

    @Test func terhelesBandCaption() throws {
        let r = ring(dailyScores(try brief(terheles: #""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in"},"#)), .terheles)
        #expect(r.percent == 34)
        #expect(r.band == 20...40)
        #expect(r.caption == "Mai cél 20–40 %")
        #expect(r.fraction == 0.34)
        #expect(!r.over)
    }

    @Test func terhelesOver100KeepsRealNumber() throws {
        let r = ring(dailyScores(try brief(terheles: #""terheles":{"score":112,"targetMin":45,"targetMax":75,"state":"over"},"#)), .terheles)
        #expect(r.percent == 112)
        #expect(r.fraction == 1)
        #expect(r.over)
        #expect(r.accessibility.contains("112"))
    }

    @Test func terhelesAbsentIsNoData() throws {
        let r = ring(dailyScores(try brief()), .terheles)
        #expect(r.percent == nil)
        #expect(r.caption == "Nincs mai adat")
    }

    @Test func terhelesLearningHasNoBand() throws {
        let r = ring(dailyScores(try brief(terheles: #""terheles":{"score":28,"state":"learning"},"#)), .terheles)
        #expect(r.percent == 28)
        #expect(r.band == nil)
        #expect(r.caption == "Ma még nincs cél")
    }

    private let noForma = #"{"key":"forma","score":null,"display":"–","headline":"Ma még nincs elég adatom","sentence":"Nem látom az éjszakát."}"#

    /// The bug the owner saw: a missing night with plenty of known ones read „Még tanulja a szokásod, 14/14".
    @Test(arguments: [5, 14, 20]) func regeneracioWithoutAScoreIsNoDataNeverACounter(nights: Int) throws {
        let r = ring(dailyScores(try brief(state: "learning", nights: nights, forma: noForma)), .regeneracio)
        #expect(r.percent == nil)
        #expect(r.caption == "Nincs mai adat")
        #expect(!r.accessibility.contains("14"))
    }

    @Test func regeneracioEstimateSaysSoUnderTheRing() throws {
        let b = try brief(terheles: #""regeneracio":{"state":"estimate","usedSignals":2,"possibleSignals":4,"contributors":[]},"#,
                          forma: #"{"key":"forma","score":77,"display":"77","caption":"Becslés, 2 adatból","headline":"Jó alap","sentence":"Becsülök."}"#)
        let r = ring(dailyScores(b), .regeneracio)
        #expect(r.percent == 77)
        #expect(r.caption == "Becslés") // the whole sentence does not fit under the ring; the page has it
        #expect(r.accessibility.contains("Becslés"))
    }

    @Test func regeneracioCaptionFromServer() throws {
        let r = ring(dailyScores(try brief()), .regeneracio)
        #expect(r.percent == 78)
        #expect(r.caption == "A szokásod felett")
    }

    @Test func alvasCaptionIsDuration() throws {
        let r = ring(dailyScores(try brief()), .alvas)
        #expect(r.percent == 84)
        #expect(r.caption == "7 ó 46 p")
        #expect(sleepDuration(466) == "7 ó 46 p")
        #expect(sleepDuration(45) == "45 p")
    }

    @Test func noDataIsNeverZero() throws {
        let b = try brief(alvas: #"{"key":"alvas","score":null,"display":"–","headline":"Nincs adat","sentence":"Nincs."}"#, sleepMin: nil)
        let r = ring(dailyScores(b), .alvas)
        #expect(r.percent == nil)
        #expect(r.fraction == nil)
        #expect(r.caption == "Nincs mai adat")
    }
}
