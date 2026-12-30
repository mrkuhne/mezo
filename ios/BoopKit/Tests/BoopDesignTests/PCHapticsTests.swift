import SwiftUI
import Testing
@testable import BoopDesign

/// The one rule of the app's haptics (mezo-r36n9.590): one touch = one haptic, and the strongest one wins.
struct PCHapticGateTests {
    /// Which of these asks (haptic, moment) are played.
    private func played(_ asks: [(PCHaptic, TimeInterval)]) -> [Bool] {
        var gate = PCHapticGate()
        return asks.map { gate.admits($0.0, at: $0.1) }
    }

    @Test func aTapAndTheChoiceItMakesAreOneHaptic() {
        #expect(played([(.tap, 0), (.step, 0.01), (.tap, 0.03)]) == [true, false, false])
        #expect(played([(.choice, 0), (.tap, 0.02)]) == [true, false])
    }

    @Test func aStrongerOneStillComesThroughRightAfterATap() {
        #expect(played([(.tap, 0), (.success, 0.02), (.tap, 0.04)]) == [true, true, false])
    }

    @Test func aTapAndTheSamelyStrongChoiceAreNotTwoClicks() {
        #expect(played([(.tap, 0), (.choice, 0.02)]) == [true, false])
    }

    @Test func aNotchAndTheTapOfTheSameTouchAreOneHaptic() {
        #expect(played([(.step, 0), (.tap, 0.02), (.choice, 0.04), (.primary, 0.06)]) == [true, false, false, true])
    }

    @Test func anErrorIsNeverHiddenByASuccess() {
        #expect(played([(.success, 0), (.error, 0.02), (.success, 0.04)]) == [true, true, false])
    }

    @Test func theNextTouchIsFeltAgain() {
        #expect(played([(.tap, 0), (.tap, PCHapticGate.sameTouch + 0.01)]) == [true, true])
    }

    @Test func everyNotchOfAFastDragIsFelt() {
        #expect(played((0..<10).map { (.step, Double($0) * 0.03) }) == Array(repeating: true, count: 10))
    }

    @Test func notchesFasterThanTheMotorAreThinnedOut() {
        #expect(played([(.step, 0), (.step, 0.005), (.step, PCHapticGate.sameNotch + 0.001)]) == [true, false, true])
    }
}

/// How strong each one is. The owner did not feel anything below the check-in dial's rigid 1.0 on his phone
/// (mezo-r36n9.356), so nothing may be weaker than that; and for a tap even that was a little too weak (2026-12-30).
struct PCHapticStrengthTests {
    @Test func nothingIsWeakerThanTheCheckInDial() {
        for haptic in PCHaptic.allCases {
            switch haptic.feel {
            case .impact(let weight): #expect(weight >= .rigid, "\(haptic)")
            case .notification: break
            }
        }
    }

    @Test func aTapIsHeavierThanANotchAndTheMainActionIsHeavierThanATap() {
        #expect(PCHaptic.step.feel == .impact(.rigid))
        #expect(PCHaptic.tap.feel == .impact(.heavy))
        #expect(PCHaptic.choice.feel == .impact(.heavy))
        #expect(PCHaptic.primary.feel == .impact(.full))
    }

    @Test func theOutcomesFeelDifferent() {
        #expect(PCHaptic.success.feel == .notification(.success))
        #expect(PCHaptic.warning.feel == .notification(.warning))
        #expect(PCHaptic.error.feel == .notification(.error))
    }
}

/// The binding of a switch, a stepper or a page strip: felt when he changes it, silent when the page does.
@MainActor struct PCHapticBindingTests {
    @Test func onlyARealChangeIsFelt() {
        var felt: [PCHaptic] = []
        var value = 3
        let binding = Binding(get: { value }, set: { value = $0 }).haptic(.choice) { felt.append($0) }
        binding.wrappedValue = 3
        #expect(felt.isEmpty)
        binding.wrappedValue = 4
        #expect(value == 4)
        #expect(felt == [.choice])
    }

    @Test func aStripSettlingOnItsFirstPageIsSilent() {
        var felt: [PCHaptic] = []
        var page: String?
        let binding = Binding(get: { page }, set: { page = $0 }).hapticPage(.choice) { felt.append($0) }
        binding.wrappedValue = "a"
        #expect(page == "a")
        #expect(felt.isEmpty)
        binding.wrappedValue = "b"
        #expect(felt == [.choice])
    }
}
