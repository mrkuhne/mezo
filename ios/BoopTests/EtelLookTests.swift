import BoopCore
import BoopDesign
import SwiftUI
import Testing
import UIKit
@testable import Boop

/// Étel's own colours, drawings and small rules (`mezo-r36n9.229`).
@MainActor struct EtelLookTests {
    /// The server's sixteen food groups; nil is „Egyéb" ("other").
    private static let groups: [String?] = NewPantryFood.categories.map(\.key).filter { $0 != "other" } + [nil]
    private static let tones: [EtelTone] = [.base, .hero, .breakfast, .morningSnack, .lunch, .afternoonSnack, .dinner, .drink]
    private static let slots: [String?] = ["breakfast", "lunch", "dinner", "snack", "drink", "other", nil]

    // MARK: Drawings

    @Test func everyArtNameHasADrawing() {
        let names = Set(etelFoodWords.map(\.art) + Self.slots.map { etelFoodArt("", slot: $0) } + Self.groups.map { EtelGroup.of($0).art })
        #expect(names.count == 21)
        for name in names.sorted() {
            #expect(UIImage(named: "food-\(name)", in: .main, with: nil) != nil, "no drawing called food-\(name)")
        }
    }

    @Test func allSixteenGroupsAndEgyebDiffer() {
        #expect(Set(Self.groups.map { EtelGroup.of($0).art }).count == 17)
    }

    @Test func anUnknownGroupIsEgyeb() {
        #expect(EtelGroup.of("other").art == EtelGroup.of(nil).art)
        #expect(EtelGroup.of("something_new").art == EtelGroup.of(nil).art)
    }

    @Test(arguments: [("Csirkés tészta salátával", "teszta"), ("Túrós zabkása áfonyával", "kasa")])
    func theDishNounWins(name: String, art: String) {
        #expect(etelFoodArt(name, slot: "lunch") == art)
    }

    @Test func aDrinkIsAlwaysADrink() {
        #expect(etelFoodArt("Tejeskávé csokival", slot: "drink") == "ital")
    }

    @Test(arguments: [("breakfast", "kasa"), ("lunch", "csirke"), ("dinner", "salata"), ("snack", "gyumolcs"), ("other", "tanyer")])
    func anUnknownDishWearsItsMeal(slot: String, art: String) {
        #expect(etelFoodArt("Valami", slot: slot) == art)
    }

    /// „rak", „mag" and „hal" start these words too, but they are no crab, seed or fish.
    @Test(arguments: ["Rakott krumpli", "Magyaros tál", "Halloumi grillen"])
    func aWordThatOnlyStartsAlikeDoesNotCount(name: String) {
        #expect(etelFoodArt(name) == "tanyer")
    }

    // MARK: Rules

    @Test func aSnackBeforeNoonIsTheMorningTone() {
        #expect(EtelTone.meal("snack", hour: 11) == .morningSnack)
        #expect(EtelTone.meal("snack", hour: 12) == .afternoonSnack)
        #expect(EtelTone.meal("snack") == .afternoonSnack)
    }

    @Test(arguments: [("breakfast", EtelTone.breakfast), ("lunch", .lunch), ("dinner", .dinner), ("drink", .drink), ("other", .base)])
    func aMealWearsItsOwnTone(slot: String, tone: EtelTone) {
        #expect(EtelTone.meal(slot, hour: 9) == tone)
    }

    @Test func macroSharesUse449() throws {
        let shares = try #require(etelMacroShares(10, 10, 10))
        #expect(shares.map(\.macro) == [.protein, .carbs, .fat])
        for (share, expected) in zip(shares.map(\.share), [4.0 / 17, 4.0 / 17, 9.0 / 17]) { #expect(abs(share - expected) < 1e-9) }
    }

    @Test func noMacrosGiveNoShares() {
        #expect(etelMacroShares(0, 0, 0) == nil)
        #expect(etelMacroShares(nil, 10, 10) == nil)
        #expect(etelMacroShares(10, nil, 10) == nil)
        #expect(etelMacroShares(10, 10, nil) == nil)
    }

    /// Least to most processed is lightest to darkest, so the scale also reads without its hue.
    @Test func theProcessingScaleGetsDarkerStepByStep() {
        let light = (1...4).map { Self.luminance(Self.rgb(etelNovaTone($0))) }
        #expect(zip(light, light.dropFirst()).allSatisfy { $0 > $1 })
    }

    // MARK: Contrast (the fills only: it does not replace measuring on screenshots)

    @Test func everyCardFillReadsAtLeast45() {
        var fills: [(name: String, fill: [Color])] = Self.groups.map { ("group \($0 ?? "other")", EtelGroup.of($0).paint.fill) }
        for tone in Self.tones {
            for quiet in [false, true] { fills.append(("\(tone) quiet=\(quiet)", tone.paint(quiet: quiet).fill)) }
        }
        #expect(fills.count == 33)
        var lowest = (ratio: 99.0, name: "")
        for (name, fill) in fills {
            #expect(fill.count == 2, "\(name)")
            for (i, end) in fill.enumerated() {
                let ratio = Self.contrast(ofSoftTextOn: end)
                if ratio < lowest.ratio { lowest = (ratio, "\(name) end \(i)") }
                #expect(ratio >= 4.5, "\(name) end \(i): \(ratio)")
            }
        }
        print("EtelLook lowest fill contrast: \(lowest.name) \(lowest.ratio)")
    }

    @Test func secondaryTextIsNinetyPercentAndFullWithIncreaseContrast() {
        #expect(abs(EtelSoft().opacity(.standard) - 0.9) < 1e-9)
        #expect(EtelSoft().opacity(.increased) == 1)
    }

    /// The measure itself: white on black is 21 : 1, and 90 % white on mid grey (#777777) is under 4.5.
    @Test func theMeasureCanFail() {
        #expect(abs(Self.ratio([1, 1, 1], [0, 0, 0]) - 21) < 1e-6)
        #expect(Self.contrast(ofSoftTextOn: Color(hex: 0x777777)) < 4.5)
    }

    /// The tinted fills are dark-look cards (the light look draws the pillow instead, §13.3).
    private static var darkEnv: EnvironmentValues { var e = EnvironmentValues(); e.colorScheme = .dark; return e }

    @Test func secondaryTextReadsOnTheLightPillow() {
        var e = EnvironmentValues(); e.colorScheme = .light
        let soft = EtelSoft().resolve(in: e), a = Double(soft.opacity)
        let pillow = [0.962, 0.962, 0.976]
        let text = zip([soft.red, soft.green, soft.blue].map(Double.init), pillow).map { $0 * a + $1 * (1 - a) }
        #expect(Self.ratio(text, pillow) >= 4.5)
    }

    private static func rgb(_ color: Color) -> [Double] {
        let c = color.resolve(in: darkEnv)
        return [c.red, c.green, c.blue].map(Double.init)
    }

    private static func luminance(_ rgb: [Double]) -> Double {
        let l = rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
    }

    private static func ratio(_ a: [Double], _ b: [Double]) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// `.etelSoft` laid over the fill, as the screen mixes it.
    private static func contrast(ofSoftTextOn fill: Color) -> Double {
        let ground = rgb(fill), soft = EtelSoft().resolve(in: darkEnv)
        let a = Double(soft.opacity)
        let text = zip([soft.red, soft.green, soft.blue].map(Double.init), ground).map { $0 * a + $1 * (1 - a) }
        return ratio(text, ground)
    }
}
