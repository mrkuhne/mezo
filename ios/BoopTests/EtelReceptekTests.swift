import Testing
@testable import Boop

/// The Receptek tab in the Étel colours (mezo-r36n9.229, step 5).
struct EtelReceptekTests {
    /// The library's slot labels wear their meal's tone; a recipe's snack has no time, so it is the afternoon coral.
    @Test func slotLabelsMapToTheirMealTone() {
        #expect(etelSlotTone(label: etelSlotLabel("breakfast")) == .breakfast)
        #expect(etelSlotTone(label: etelSlotLabel("lunch")) == .lunch)
        #expect(etelSlotTone(label: etelSlotLabel("dinner")) == .dinner)
        #expect(etelSlotTone(label: etelSlotLabel("snack")) == .afternoonSnack)
        #expect(etelSlotTone(label: "Egyéb") == .base)
        #expect(etelSlotTone(label: "") == .base)
    }
}
