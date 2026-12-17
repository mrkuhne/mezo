import BoopDesign
import Testing
@testable import Boop

/// Atlas · Zúzmara Étel's drawn foods (mezo-r36n9.439): which drawing a name wears, and each factor's object.
struct ZMEtelFoodTests {
    @Test func theNounPicksTheDrawing() {
        #expect(ZMFood.match("Zabkása áfonyával") == .porridge)
        #expect(ZMFood.match("Túrós zabkása áfonyával") == .porridge)
        #expect(ZMFood.match("Csirkés tészta") == .pasta)
        #expect(ZMFood.match("Tonhalas tészta") == .pasta)
        #expect(ZMFood.match("Görög joghurt 2%") == .yoghurt)
        #expect(ZMFood.match("Zabpehely") == .oats)
        #expect(ZMFood.match("Áfonya") == .blueberries)
        #expect(ZMFood.match("Brokkoli") == .broccoli)
        #expect(ZMFood.match("Lazac") == .fish)
        #expect(ZMFood.match("Csirkemell") == .drumstick)
        #expect(ZMFood.match("Rizs") == .rice)
        #expect(ZMFood.match("Borsófőzelék") == .soup)
        #expect(ZMFood.match("Rakott krumpli") != .fish)   // „rakott" only starts like „rák"
    }

    @Test func withoutAWordTheSlotThenThePlainBowl() {
        #expect(ZMFood.match("Kurkuma, őrölt") == .bowl)
        #expect(ZMFood.match("Valami", slot: "breakfast") == .porridge)
        #expect(ZMFood.match("Valami", slot: "snack") == .apple)
        #expect(ZMFood.match("Zabkása", slot: "drink") == .drink)
        #expect(ZMFood.match("") == .bowl)
    }

    @Test func everyFactorHasItsOwnObject() {
        let keys = KVFactor.order + ["sensitivity"]
        for k in keys { #expect(ZMEtelFactorTile.art(k) != .bowl || k == "macro-balance", "\(k)") }
        #expect(ZMEtelFactorTile.art("fiber") == .leaf)
        #expect(ZMEtelFactorTile.art("late-eating") == .moon)
    }
}
