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

    @Test func burnedStatHidden_whenNoBurned() {
        #expect(!NapiMozgasPage.showsBurnedStat(day()))
        #expect(NapiMozgasPage.showsBurnedStat(day(burned: .init(kcal: 300, source: .day))))
        #expect(NapiMozgasPage.burnedLabel(.init(kcal: 300, source: .estimate)) == "kcal (becslés)")
        #expect(NapiMozgasPage.burnedLabel(.init(kcal: 300, source: .day)) == "kcal égetés")
    }

    @Test func loadBarReplacedByVolume_whenRatioNil() {
        #expect(!NapiMozgasPage.showsLoadBar(day()))
        #expect(NapiMozgasPage.showsLoadBar(day(ratio: 1.2)))
        #expect(NapiMozgasPage.weight(8400) == "8,4 t")
        #expect(NapiMozgasPage.weight(640) == "640 kg")
    }

    @Test func crossEffectsHidden_whenEmpty() {
        #expect(!NapiMozgasPage.showsCrossEffects(day()))
        let c = DayMovement.CrossEffect(kind: .eatenBurned, eatenKcal: 2420, burnedKcal: 1010, proteinG: nil, proteinTargetG: nil)
        #expect(NapiMozgasPage.showsCrossEffects(day(cross: [c])))
        #expect(NapiMozgasPage.eatenBurnedLine(c) == "Evett 2420 · égetett 1010 → +1410 kcal")
    }

    @Test func starsHidden_whenNil() {
        var b = MovementBlock(id: "gym:x", kind: .gym, minutes: 60, records: [], exercises: [])
        #expect(!NapiMozgasPage.showsStars(b))
        b.stars = 4
        #expect(NapiMozgasPage.showsStars(b))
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
