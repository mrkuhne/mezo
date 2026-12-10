import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Egyedi edzés builder (`mezo-r36n9.288.6`). Invented values only.
@Suite struct EdzesFulWeekPlanTests {
    @Test func customWorkoutCard() throws {
        let json = #"[{"id":"w1","name":"Gyors felsőtest","exercises":[{"name":"Fekvenyomás","muscle":"chest","workingSets":3},{"name":"Húzódzkodás","muscle":"lats","workingSets":4}]},{"id":"w2","exercises":[]}]"#
        let ws = try JSONDecoder().decode([WireCustomWorkout].self, from: Data(json.utf8))
        let a = EdzesFulBuild.customWorkout(ws[0])
        #expect(a.name == "Gyors felsőtest" && a.detail == "2 gyakorlat · 7 sorozat" && a.muscles == "Mell, hát")
        let b = EdzesFulBuild.customWorkout(ws[1])
        #expect(b.name == "Saját edzés" && b.detail == "Még nincs benne gyakorlat")
    }
}

@Suite struct EdzesFulRecoveryTests {
    @Test func groupsTakeTheirMostTiredMuscleAndItsSplit() {
        let r = WireSportRecovery(muscles: [
            WireMuscleRecovery(muscle: "quad", fatigue: 0.9, gymPart: 0.3, sportPart: 0.6),
            WireMuscleRecovery(muscle: "ham", fatigue: 0.4, gymPart: 0.4, sportPart: 0),
            WireMuscleRecovery(muscle: "biceps-long", fatigue: 0.25, gymPart: 0.25, sportPart: 0),
        ])
        let m = EdzesFulBuild.muscles(recovery: r)
        #expect(m.count == 8)
        let comb = m.first { $0.name == "Comb" }
        #expect(comb?.level == 0.9 && comb?.gymShare == 33 && comb?.sportShare == 67)
        #expect(m.first { $0.name == "Bicepsz" }?.level == 0.25)
        #expect(m.first { $0.name == "Mell" }?.level == 0 && m.first { $0.name == "Mell" }?.gymShare == 0)
        #expect(EdzesFulBuild.muscles(recovery: WireSportRecovery(muscles: [])).allSatisfy { $0.level == 0 })
    }
}
