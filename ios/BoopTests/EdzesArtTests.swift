import Testing
import UIKit
@testable import Boop

/// The drawn Edzés icons (owner 2026-12-08, `mezo-r36n9.288.17`): an SF Symbol maps to its picture, and every mapped
/// picture is in the app's catalog.
struct EdzesArtTests {
    @Test func mapsKnownSymbols() {
        #expect(EdzesArt.name(for: "dumbbell.fill") == "edzes-dumbbell")
        #expect(EdzesArt.name(for: "sparkles") == "edzes-spark")
        #expect(EdzesArt.name(for: "chart.bar.fill") == "edzes-blocks")
        #expect(EdzesArt.name(for: "xmark") == nil)
    }

    @Test func everyMappedArtHasAnAsset() {
        for name in Set(EdzesArt.bySymbol.values) {
            #expect(UIImage(named: "kaja-" + name) != nil, "missing kaja-\(name)")
        }
    }
}
