import Foundation
import Testing
@testable import BoopCore

/// „Jól tudom?” (mezo-r36n9.606): each kind of card says what it asks and what it rests on.
struct AHetedCandidateAskTests {
    private func facts(_ json: String) throws -> [FactCandidate] {
        try JSONDecoder().decode([FactCandidate].self, from: Data(json.utf8))
    }

    @Test func aMergeCardCarriesTheFactsItWouldReplace_andItsOwnEyebrow() throws {
        let f = try facts(#"[{"id":"m1","candidateText":"Későn vacsorázom.","category":"fuel","source":"merge","mergeSources":["Este eszem.","Későn eszem."]}]"#)
        let ask = try #require(aHetedCandidateAsks(facts: f, events: [], reviewed: "2026-12-21").first)
        #expect(ask.eyebrow == "Összevonnám")
        #expect(ask.mergeSources == ["Este eszem.", "Későn eszem."])
        #expect(ask.isMerge)
        #expect(aHetedMergeLine(2) == "Ez az egy mondat lépne e kettő helyére:")
        #expect(aHetedMergeLine(3) == "Ez az egy mondat lépne e három helyére:")
    }

    @Test func aMergeWhoseSourcesAreGoneIsStillAsked_withoutAnEmptyList() throws {
        let f = try facts(#"[{"id":"m1","candidateText":"Későn vacsorázom.","category":"fuel","source":"merge","mergeSources":[]}]"#)
        let ask = try #require(aHetedCandidateAsks(facts: f, events: [], reviewed: "2026-12-21").first)
        #expect(ask.isMerge)
        #expect(ask.mergeSources == [])
    }

    @Test func aChatFactShowsHisOwnWords() throws {
        let f = try facts(#"[{"id":"c1","candidateText":"Laktózérzékeny vagyok.","category":"health","source":"chat","evidence":"Ezt írtad: „a tejtől fáj a hasam”"}]"#)
        let ask = try #require(aHetedCandidateAsks(facts: f, events: [], reviewed: "2026-12-21").first)
        #expect(ask.eyebrow == "Beszélgetésből")
        #expect(ask.detail == "Ezt írtad: „a tejtől fáj a hasam”")
        #expect(!ask.isMerge)
    }

    @Test func aLifeEventAsksItsSentence_andAnOlderOneItsTitle() throws {
        let json = #"[{"id":"e1","kind":"LIFE_EVENT","title":"Új munkahely","cardSentence":"Új munkahelyen kezdtem."},{"id":"e2","kind":"LIFE_EVENT","title":"Költözés"}]"#
        let events = try JSONDecoder().decode([AHetedLifeEvent].self, from: Data(json.utf8))
        let asks = aHetedCandidateAsks(facts: [], events: events, reviewed: "2026-12-21")
        #expect(Set(asks.map(\.title)) == ["Új munkahelyen kezdtem.", "Költözés"])
        let again = try JSONDecoder().decode([AHetedLifeEvent].self, from: JSONEncoder().encode(events))
        #expect(again == events)
    }

    @Test func aWeekCachedBeforeMergeSourcesStillOpens() throws {
        let old = #"{"id":"f1","kind":"fact","eyebrow":"Beszélgetésből","title":"T.","hits":0,"misses":0,"evidence":[]}"#
        #expect(try JSONDecoder().decode(AHetedAsk.self, from: Data(old.utf8)).mergeSources == nil)
    }

    @Test func aLongWordBreaksAtItsSyllables_shortOnesAndTheTextStayAsTheyAre() {
        #expect(hungarianSyllables("nehezebben") == ["ne", "he", "zeb", "ben"])
        #expect(hungarianSyllables("Beszélgetésből") == ["Be", "szél", "ge", "tés", "ből"])
        #expect(hungarianSyllables("meggyőződés") == ["meggyő", "ző", "dés"])
        #expect(hungarianSyllables("Laktózérzékeny").last == "keny")
        #expect(hungarianSyllables("2026-12-31.") == ["2026-12-31."])
        #expect(hungarianSyllables("egészségesebben") == ["egész", "sé", "ge", "seb", "ben"])
        #expect(hungarianSyllables("igazságtalan") == ["igaz", "ság", "ta", "lan"])
        #expect(hungarianSyllables("nehézségeim").prefix(3) == ["ne", "héz", "sé"])
        #expect(hungarianSyllables("menedzserek") == ["me", "ne", "dzse", "rek"])
        #expect(hungarianSyllables("megemlítettem").first == "meg")
        #expect(hungarianSyllables("Életesemény") == ["Élet", "ese", "mény"])
        #expect(hungarianSyllables("elalszom") == ["el", "al", "szom"])
        #expect(aHetedSoftHyphens("szénhidrát-bevitelem").replacingOccurrences(of: "\u{2060}", with: "").contains("rát-bevitelem"))
        let shown = aHetedSoftHyphens("nehezebben alszom").replacingOccurrences(of: "\u{2060}", with: "")
        #expect(shown == "ne\u{00AD}he\u{00AD}zeb\u{00AD}ben alszom")
        let text = "Este nyolc után már nem iszom kávét, mert nehezebben alszom el tőle."
        #expect(aHetedSoftHyphens(text).replacingOccurrences(of: "\u{00AD}", with: "").replacingOccurrences(of: "\u{2060}", with: "") == text)
        #expect(aHetedSoftHyphens("Este nyolc után.") == "Este nyolc után.")
        #expect(aHetedSoftHyphens("") == "")
    }
}
