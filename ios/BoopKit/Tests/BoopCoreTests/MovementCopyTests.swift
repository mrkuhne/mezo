import Foundation
import Testing
@testable import BoopCore

struct MovementCopyTests {

    private func day(cardio: DayMovement.Cardio?, blocks: [MovementBlock]) -> DayMovement {
        DayMovement(date: "2026-11-10", workoutCount: blocks.count, movementMinutes: 0, burned: nil,
                    muscular: .init(volumeKg: 0, loadKg: 0, ratio: nil, level: nil, basisDays: 0, bodyweightKnown: true),
                    cardio: cardio, muscles: [], crossEffects: [], blocks: blocks)
    }

    private func block(_ kind: MovementBlock.Kind, device: MovementBlock.Device?) -> MovementBlock {
        MovementBlock(id: "x", kind: kind, minutes: 30, device: device, records: [], exercises: [])
    }

    @Test func energyLabelNamesTheSource() {
        let watch = MovementBlock.Energy(kcal: 1, source: .watch)
        #expect(MovementCopy.energyLabel(watch, device: .huawei) == "Huawei mérte")
        #expect(MovementCopy.energyLabel(watch, device: .appleWatch) == "Apple Watch mérte")
        #expect(MovementCopy.energyLabel(watch, device: .other) == "az órád mérte")
        #expect(MovementCopy.energyLabel(watch, device: nil) == "az órád mérte")
        #expect(MovementCopy.energyLabel(.init(kcal: 1, source: .estimate), device: nil) == "becslés")
        #expect(MovementCopy.energyLabel(.init(kcal: 1, source: .logged), device: nil) == "rögzítve")
    }

    @Test func heartMissingNamesHuawei() {
        #expect(MovementCopy.heartMissing(.huawei) == "A Huawei ehhez az edzéshez nem küld pulzust.")
        #expect(MovementCopy.heartMissing(.appleWatch) == "Ehhez az edzéshez nincs pulzusadat az órádtól.")
        #expect(MovementCopy.heartMissing(nil) == "Ehhez az edzéshez nincs pulzusadat az órádtól.")
    }

    @Test func durationAndClock() {
        #expect(MovementCopy.duration(minutes: 138) == "2 ó 18 p")
        #expect(MovementCopy.duration(minutes: 45) == "45 p")
        #expect(MovementCopy.clock(seconds: 5179) == "1:26:19")
        #expect(MovementCopy.clock(seconds: 745) == "12:25")
    }

    @Test func loadAndCardioWords() {
        #expect(MovementCopy.loadWord(ratio: 0.5) == "könnyű")
        #expect(MovementCopy.loadWord(ratio: 1.0) == "közepes")
        #expect(MovementCopy.loadWord(ratio: 1.3) == "erős")
        #expect(MovementCopy.loadWord(ratio: 1.6) == "nagyon erős")
        #expect(MovementCopy.cardioWord(trimp: 40) == "könnyű")
        #expect(MovementCopy.cardioWord(trimp: 100) == "közepes")
        #expect(MovementCopy.cardioWord(trimp: 150) == "erős")
        #expect(MovementCopy.cardioWord(trimp: 250) == "nagyon erős")
    }

    @Test func formulaLineExplainsMissingHeart() {
        #expect(MovementCopy.formulaLine(day(cardio: .init(trimp: 100, level: 0.4, fromSamples: false), blocks: []))
            == "Izom: szettek × ismétlés × súly. Szív: percek × pulzuszóna.")
        #expect(MovementCopy.formulaLine(day(cardio: nil, blocks: [block(.gym, device: .huawei)]))
            == "Izom: szettek × ismétlés × súly. Szív: a Huawei nem küld pulzust, ezért ez most hiányzik.")
        #expect(MovementCopy.formulaLine(day(cardio: nil, blocks: [block(.health, device: .appleWatch)]))
            == "Izom: szettek × ismétlés × súly. Szív: nincs pulzusadat ehhez a naphoz.")
        #expect(MovementCopy.formulaLine(day(cardio: nil, blocks: [block(.gym, device: nil)]))
            == "Izom: szettek × ismétlés × súly. Szív: pulzusadat csak órával mért edzésnél van.")
    }

    @Test func activityNames() {
        #expect(MovementCopy.activityName("volleyball") == "Röplabda")
        #expect(MovementCopy.activityName("running") == "Futás")
        #expect(MovementCopy.activityName("walking") == "Séta")
        #expect(MovementCopy.activityName("cycling") == "Kerékpár")
        #expect(MovementCopy.activityName("swimming") == "Úszás")
        #expect(MovementCopy.activityName("skiing") == "Síelés")
        #expect(MovementCopy.activityName("traditionalStrengthTraining") == "Edzőterem")
        #expect(MovementCopy.activityName("yoga") == "Jóga")      // a sport kind since mezo-r36n9.500
        #expect(MovementCopy.activityName("dance") == "Mozgás")
        #expect(MovementCopy.activityName(nil) == "Mozgás")
    }

    @Test func recoveryLineGradesTheDrop() {
        let fast = MovementCopy.recoveryLine(34)
        #expect(fast.title == "Pulzus-visszaállás: −34 / perc")
        #expect(fast.text == "Kiváló: a szíved gyorsan megnyugszik a terhelés után.")
        #expect(MovementCopy.recoveryLine(30).text.hasPrefix("Kiváló"))
        #expect(MovementCopy.recoveryLine(24).text == "Jó: rendben megnyugszik a szíved.")
        #expect(MovementCopy.recoveryLine(19).text == "Lassabban nyugszik meg most a szíved, ez egy fáradtabb napon előfordul.")
    }

    @Test func proteinLineDependsOnTheTarget() {
        #expect(MovementCopy.proteinLine(proteinG: 96, targetG: 150)
                == "Ma 96 g fehérje jött össze a 150 g-ból: egy fehérjés vacsora segít a regenerációban.")
        #expect(MovementCopy.proteinLine(proteinG: 150, targetG: 150) == "Ma 150 g fehérje: ez elég a regenerációhoz.")
        #expect(MovementCopy.proteinLine(proteinG: 171, targetG: 150) == "Ma 171 g fehérje: ez elég a regenerációhoz.")
    }
}
