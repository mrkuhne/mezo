import BoopCore
import Foundation
import Testing
@testable import Boop

struct NapiMozgasPageTests {
    private func day(burned: DayMovement.Burned? = nil, ratio: Double? = nil,
                     cross: [DayMovement.CrossEffect] = []) -> DayMovement {
        DayMovement(date: "2026-11-10", workoutCount: 1, movementMinutes: 60, burned: burned,
                    muscular: .init(volumeKg: 8400, loadKg: 8400, ratio: ratio, level: ratio.map { $0 / 2 },
                                    basisDays: ratio == nil ? 2 : 6, bodyweightKnown: true),
                    cardio: nil, muscles: [], crossEffects: cross, blocks: [])
    }

    @Test func loadBarReplacedByVolume_whenRatioNil() {
        #expect(!NapiMozgasPage.showsLoadBar(day()))
        #expect(NapiMozgasPage.showsLoadBar(day(ratio: 1.2)))
        #expect(NapiMozgasPage.weight(8400) == "8,4 t")
        #expect(NapiMozgasPage.weight(640) == "640 kg")
    }

}

@MainActor
struct NapiMozgasMuscleLineTests {
    @Test func musclesSharingANameMergeIntoOneLine() {
        let lines = NapiMozgasSummaryCard.lines([
            .init(muscle: "lats", sets: 9, level: 0.9, sportOnly: false),
            .init(muscle: "traps", sets: 3, level: 0.5, sportOnly: false),
            .init(muscle: "quads", sets: 0, level: 0.45, sportOnly: true)])
        #expect(lines.count == 2)
        #expect(lines.first == NapiMozgasSummaryCard.Line(name: "Hát", sets: 12, level: 0.9))
        #expect(lines.last?.sets == 0)
    }
}
