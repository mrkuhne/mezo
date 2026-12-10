import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.340 spec §5.7: the 15 states and their priority. Invented values.
struct CheckinMoodTests {
    private func pick(_ v: [String: Int], pain: Int? = nil, _ slot: String = "10:00") -> CheckinMood {
        CheckinMood.pick(values: v, painIntensity: pain, slot: slot)
    }

    @Test func eachRule() {
        #expect(pick([:], pain: 5) == .fajos)
        #expect(pick(["stress": 7]) == .feszult)
        #expect(pick(["energy": 3, "body": 4]) == .kimerult)
        #expect(pick(["mental": 3]) == .kodos)
        #expect(pick(["mood": 3]) == .lehangolt)
        #expect(pick(["hunger": 8]) == .ehes)
        #expect(pick(["craving": 7]) == .sovargo)
        #expect(pick(["soreness": 6], "06:30") == .izomlazas)
        #expect(pick(["rested": 3], "06:30") == .almos)
        #expect(pick(["energy": 8, "mood": 8, "stress": 3]) == .ragyogo)
        #expect(pick(["energy": 7, "motivation": 7]) == .lenduletes)
        #expect(pick(["day": 8], "20:00") == .elegedett)
        #expect(pick(["connection": 8], "20:00") == .kapcsolodo)
        #expect(pick(["stress": 3, "mood": 6]) == .nyugodt)
        #expect(pick(["energy": 5, "mood": 5, "stress": 5]) == .kiegyensulyozott)
        #expect(CheckinMood.allCases.count == 15)
    }

    @Test func priorityClash() {
        #expect(pick(["stress": 8], pain: 6) == .fajos)
        #expect(pick(["stress": 9, "energy": 2, "body": 2]) == .feszult)
    }

    @Test func soreLateDayIgnored() {
        #expect(pick(["soreness": 8], "14:00") == .kiegyensulyozott)
        #expect(pick(["day": 9], "14:00") == .kiegyensulyozott)
    }

    @Test func whyMentionsWeekAverage() {
        let line = CheckinMood.why(mood: .feszult, values: ["stress": 8], painIntensity: nil, weekAverage: ["stress": 5])
        #expect(line == "8-as feszültség, magasabb a heti 5-ös átlagodnál.")
        let near = CheckinMood.why(mood: .feszult, values: ["stress": 8], painIntensity: nil, weekAverage: ["stress": 7.6])
        #expect(near == "8-as feszültség.")
    }

    @Test func whyNamesPainRegionAndCravingKind() {
        #expect(CheckinMood.why(mood: .fajos, values: [:], painIntensity: 6, painRegions: ["TERD"])
                .hasPrefix("Fáj: térd (6)"))
        #expect(CheckinMood.why(mood: .sovargo, values: ["craving": 8], painIntensity: nil, cravingKinds: ["SOS"])
                == "Sósra vágysz (8).")
    }

    @Test func numberedSuffixes() {
        #expect((1...10).map(CheckinMood.numbered) ==
                ["1-es", "2-es", "3-as", "4-es", "5-ös", "6-os", "7-es", "8-as", "9-es", "10-es"])
    }
}
