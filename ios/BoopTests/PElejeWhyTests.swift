import Testing
import Foundation
import BoopCore
@testable import Boop

/// „Miért ez?" in the new look: whole Hungarian sentences from the plan's own numbers, never the engine's shorthand
/// (owner, 2026-12-22). The engine texts below are the server's own wordings (`ProgressionDecider` and its callers).
@MainActor
struct PElejeWhyTests {
    func mission(_ why: String, kind: TrainMissionKind = .overload, to: (Double?, Int?) = (12.5, 8),
                 from: (Double?, Int?) = (10, 8)) -> PElejeWhy {
        PElejeWhy(TrainMission(exerciseId: UUID(), kind: kind, exerciseName: "Evezés", muscle: "back-mid",
                               targetKg: to.0, targetReps: to.1, fromKg: from.0, fromReps: from.1, why: why))
    }

    nonisolated static let engineTexts = [
        "Múlt hét 8×10 kg, RIR 4 — sok tartalék → +5 kg (+50%)",
        "Múlt hét 8×10 kg a tartomány tetején → +2.5 kg (+25%)",
        "14 ismétlés 10 kg-mal megvan → 12.5 kg (+25%)",
        "Új tartomány (6–8): a 12×10 kg alapján → 12.5 kg × 8",
        "A 12.5 kg +25% ugrás lenne → előbb 11 ismétlés 10 kg-mal",
        "Múlt hét 8 rep a tartományban → +1 rep",
        "Testsúlyos — ismétlésre progresszálunk",
        "Múlt hét RIR 0 a cél alatt → tartás, konszolidálás",
        "Súly tart, cél a tartomány alja",
        "Súly tart — nincs nehezebb súly",
        "Nincs könnyebb súly → maradunk, 6 ismétlés a cél",
        "A 7.5 kg −25% lenne → maradunk, 6 ismétlés a cél",
        "Múlt hét 5 rep a cél alatt, grind → −2.5 kg",
        "Deload hét — visszaveszünk",
        "Könnyített nap — a múlt heti súly marad",
        "Visszatérő edzés — kb. 10%-kal könnyebb",
        "Kezdő súly (anchor)",
        "Első alkalom — add meg a súlyt",
        "Fáj a vállad — a nehéz szettek kimaradnak, egy könnyebb munkaszett",
        "Három hete emelkedik a legnehezebb szett → +2,5 kg.",
        "Valami új gépi jelölés RIR 2 → +1 rep",
    ]

    @Test(arguments: engineTexts) func neverTheShorthand(_ engine: String) {
        for record in [false, true] {
            let text = mission(engine, kind: record ? .record : .overload).text
            for bad in ["→", "+", "−", "RIR", " rep ", "anchor", "grind", "Deload", "%", "×", "  "] {
                #expect(!text.contains(bad), "\(engine) → \(text)")
            }
            #expect(text.hasSuffix("."))
            #expect(text.contains("új rekord") == record)
        }
    }

    /// Every wording the server has today is known; only the last two fall back to the plain fact.
    @Test func everyServerWordingIsKnown() {
        let unknown = Self.engineTexts.filter { PElejeReason($0) == .unknown }
        #expect(unknown == Array(Self.engineTexts.suffix(2)))
    }

    @Test func topOfTheRange() {
        #expect(mission("Múlt hét 8×10 kg a tartomány tetején → +2.5 kg (+25%)").text
            == "Legutóbb 10 kg-mal 8 ismétlés ment, ezzel elérted a tervezett ismétlésszám tetejét. "
             + "Jöhet a következő súly. Ma 12,5 kg-mal 8 ismétlés a cél.")
    }

    @Test func unknownTextSaysWhatChanges() {
        #expect(mission("Három hete emelkedik a legnehezebb szett → +2,5 kg.").text
            == "2,5 kg-mal nagyobb súlyt kapsz, mint legutóbb. Ma 12,5 kg-mal 8 ismétlés a cél.")
        #expect(mission("X → Y", from: (nil, nil)).text
            == "Nagyobb súlyt kapsz, mint legutóbb. Ma 12,5 kg-mal 8 ismétlés a cél.")
    }

    @Test func bodyweightIsNeverZeroKilos() {
        let w = mission("Testsúlyos — ismétlésre progresszálunk", kind: .reps, to: (nil, 11), from: (0, 10))
        #expect(!w.text.contains("kg"))
        #expect(w.last == "10 ismétlés")
        #expect(w.today == "11 ismétlés")
    }

    @Test func aRealSentenceStaysAndTheGapIsExplained() {
        #expect(mission("Ezen a napon most csinálod először, ezért a közös előzményedből indulunk.").text
            == "Ezen a napon most csinálod először, ezért a közös előzményedből indulunk.")
        #expect(mission("Múlt hét 8×10 kg a tartomány tetején → +2.5 kg (+25%) · 12.5 kg nincs a gépen → 15 kg").text
            .contains("nincs meg a gépen"))
    }

    /// The plan's „last week" set and the set the engine decided from can differ: the sentence and the „Legutóbb" cell
    /// follow the engine's.
    @Test func theEnginesOwnSetWins() {
        let top = mission("Múlt hét 8×10 kg a tartomány tetején → +2.5 kg (+25%)", from: (10, 7))
        #expect(top.text.hasPrefix("Legutóbb 10 kg-mal 8 ismétlés ment"))
        #expect(top.last == "10 kg × 8")
        let earned = mission("14 ismétlés 12.5 kg-mal megvan → 15 kg (+20%)", from: (10, 8))
        #expect(earned.last == "12,5 kg × 14")
        let reps = mission("Múlt hét 9 rep a tartományban → +1 rep", kind: .reps, to: (20, 10), from: (22.5, 6))
        #expect(reps.last == "20 kg × 9")
        #expect(mission("Múlt hét 9 rep a tartományban → +1 rep", kind: .reps, to: (20, 10), from: (20, 9)).last == "20 kg × 9")
    }

    /// A step up or a lighter weight is said only when the numbers show it.
    @Test func neverAgainstItsOwnNumbers() {
        let capped = mission("Testsúlyos — ismétlésre progresszálunk", kind: .reps, to: (nil, 12), from: (0, 15)).text
        #expect(!capped.contains("lépünk előre"))
        #expect(mission("Deload hét — visszaveszünk", to: (10, 8), from: (10, 8)).text.contains("nem emelünk"))
        #expect(mission("Deload hét — visszaveszünk", to: (18, 8), from: (20, 8)).text.contains("könnyebb súlyt"))
        #expect(mission("Visszatérő edzés — kb. 10%-kal könnyebb", to: (18, 8), from: (20, 8)).text.contains("könnyebb súllyal"))
    }
}
