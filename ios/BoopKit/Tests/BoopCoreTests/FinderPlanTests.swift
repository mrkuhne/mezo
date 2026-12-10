import Foundation
import Testing
@testable import BoopCore

/// The planner side of the finder (mezo-r36n9.372, plan Task 6).
struct FinderPlanTests {
    static let a = "A1000000-0000-4000-8000-000000000001", b = "A1000000-0000-4000-8000-000000000002"
    static let catalogJSON = #"[{"id":"\#(a)","name":"Evezés","muscle":"back-mid"},{"id":"\#(b)","name":"Fekvenyomás","muscle":"chest-mid"},{"id":"legacy","name":"Régi"}]"#
    static let suggestionsJSON = #"""
    {"suggestions":[
      {"exercise":{"id":"\#(b)","name":"Fekvenyomás"},"reasonText":"Mert.","signals":[],
       "prescription":{"workingSets":3,"repMin":8,"repMax":12,"targetRIR":2}},
      {"exercise":{"id":"\#(b)","name":"Fekvenyomás"},"reasonText":"Dupla.","signals":[]},
      {"exercise":{"id":"legacy","name":"Régi"},"reasonText":"x","signals":[]},
      {"exercise":{"id":"\#(a)","name":"Evezés"},"reasonText":"Kíméli.","signals":[]}],
     "labels":[{"catalogId":"\#(a)","label":"NO_EQUIPMENT"}]}
    """#

    private var catalog: [WireCatalogItem] { try! JSONDecoder().decode([WireCatalogItem].self, from: Data(Self.catalogJSON.utf8)) }
    private var suggestions: WireSuggestions { try! JSONDecoder().decode(WireSuggestions.self, from: Data(Self.suggestionsJSON.utf8)) }

    @Test func muscleTokensTakeTheWholeGroupWithoutParts() {
        #expect(finderMuscleTokens(FinderFilters(groups: ["chest"])) == ["chest-upper", "chest-mid", "chest-lower"])
        #expect(finderMuscleTokens(FinderFilters(groups: ["back", "chest"], parts: ["back-wide"]))
            == ["back-wide", "chest-upper", "chest-mid", "chest-lower"])
        #expect(finderMuscleTokens(FinderFilters()).isEmpty)
    }

    @Test func filtersOpenOnTheCallersTokens() {
        let f = FinderFilters(muscles: ["back-mid", "quad"])
        #expect(f.groups == ["back", "legs"])
        #expect(f.parts == ["back-mid", "quad"])   // the legs have part pills too
    }

    @Test func underBandCoarseKeysMapToChips() {
        #expect(finderGroups(coarse: ["back", "quad", "traps"]) == ["back", "legs"])
    }

    @Test func suggestionsAreUniqueUuidOnlyWithWords() {
        let s = finderSuggestions(suggestions)
        #expect(s.map(\.id.uuidString) == [Self.b, Self.a])
        #expect(s[0].reason == "Mert.")
        #expect(s[1].label == "nincs hozzá eszközöd")
    }

    @Test func addingSeveralKeepsPickOrderAndSuggestionPrescriptions() {
        let picks = finderPlanPicks([UUID(uuidString: Self.a)!, UUID(uuidString: Self.b)!], catalog: catalog,
                                    suggestions: suggestions)
        #expect(picks.map(\.item.name) == ["Evezés", "Fekvenyomás"])
        #expect(picks[0].prescription == nil)
        #expect(picks[1].prescription?.workingSets == 3)
    }
}
