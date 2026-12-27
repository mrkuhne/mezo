import Testing
@testable import BoopDesign

struct PCToastTests {
    @Test func aToastWithAnActionStaysLongEnoughToReachIt() {
        #expect(PCToast.seconds(action: nil) == 2.2)
        #expect(PCToast.seconds(action: "Visszavonom") == 6)
    }
}
