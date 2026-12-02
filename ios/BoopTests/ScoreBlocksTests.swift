import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

/// The score blocks and the dimension drawer the recipe page and the meal page share (mezo-r36n9.227).
struct ScoreBlocksTests {
    /// VoiceOver: a meal's drawer says the same as its tile; the recipe's drawer keeps what it said.
    @Test func missingPointsAreSpokenInTheMealsDrawer() {
        #expect(ScoreSubject.meal.spokenPoints(nil) == "nincs adat")
        #expect(ScoreSubject.recipe.spokenPoints(nil) == "—")
        #expect(ScoreSubject.meal.spokenPoints(55) == "55")
    }

    @Test func macroSharesArriveAsWholePercents() {
        #expect(macroShare(31).text == "31%")
        #expect(abs(macroShare(31).fraction - 0.31) < 0.001)
    }

    @Test func contextHasItsOwnNameAndGlyph() {
        let e = DimensionEntry(id: "context", name: "Napi helyzet", points: 80, dimension: nil)
        #expect(ScoreDimensionLook.short(e) == "Napi helyzet" && ScoreDimensionLook.glyph("context") == "clock-ink")
    }

    @Test func degradedMealKeepsTheServersReason_missingOneSaysWhatIsMissing() {
        let d = ScoreDimension(id: "nova", label: "Processing", weight: 0, score: 0, detail: "Nincs NOVA-adat.")
        let degraded = DimensionEntry(id: "nova", name: "Feldolgozottság", points: nil, dimension: d)
        let missing = DimensionEntry(id: "nova", name: "Feldolgozottság", points: nil, dimension: nil)
        #expect(scoreDimensionWhy(degraded, subject: .meal) == "Nincs NOVA-adat.")
        #expect(scoreDimensionWhy(degraded, subject: .recipe).hasPrefix("Még tanulom: ennél a receptnél"))
        #expect(scoreDimensionWhy(missing, subject: .meal).hasPrefix("Ennél az étkezésnél még nincs pontszám"))
    }

    @Test func aScoredDimensionSaysTheServersSentenceOnBothPages() {
        let d = ScoreDimension(id: "who", label: "WHO", weight: 0.1, score: 0.5, detail: "A só sok.")
        let e = DimensionEntry(id: "who", name: "WHO", points: 50, dimension: d)
        #expect(scoreDimensionWhy(e, subject: .meal) == "A só sok." && scoreDimensionWhy(e, subject: .recipe) == "A só sok.")
    }

    /// The meal's „MIT MÉR" needs only the id, so a missing dimension has its text too — the same one a scored
    /// dimension's explanation shows; the recipe keeps its own copy.
    @Test func everyMealDimensionSaysWhatItMeasures() {
        let unknown = mealDimensionMeasures("?")
        for (id, name) in etelDimensionOrder {
            let what = mealDimensionMeasures(id)
            #expect(what != unknown, "\(id) has no text of its own")
            let d = ScoreDimension(id: id, label: name, weight: 0.1, score: 0.5, detail: "")
            #expect(dimensionExplanation(d, coachNote: nil).what == what)
            #expect(ScoreSubject.meal.measures(id) == what)
            #expect(ScoreSubject.recipe.measures(id) == recipeDimensionMeasures(id))
        }
    }

    @Test func theDrawersPillsNameWhatWasScored() {
        #expect(ScoreSubject.recipe.weakest == "a recept leggyengébb pontja" && ScoreSubject.recipe.strongest == "a recept legerősebb pontja")
        #expect(ScoreSubject.meal.weakest == "az étkezés leggyengébb pontja" && ScoreSubject.meal.strongest == "az étkezés legerősebb pontja")
        #expect(ScoreSubject.recipe.seen(0.85) == "az adag 85%-át láttam" && ScoreSubject.meal.seen(0.85) == "a tányér 85%-át láttam")
    }

    /// VoiceOver reads the app's own name (never the server's label), and a missing or degraded tile says so.
    @Test func aTileReadsTheEntrysNameAndItsPoints() {
        let d = ScoreDimension(id: "fat_quality", label: "Fat quality", weight: 0.1, score: 0.74, detail: "")
        let scored = DimensionEntry(id: "fat_quality", name: "Zsírminőség", points: 74, dimension: d)
        let missing = DimensionEntry(id: "nova", name: "Feldolgozottság", points: nil, dimension: nil)
        #expect(scoreTileLabel(scored, isWeak: false, isStrong: false) == "Zsírminőség, 74")
        #expect(scoreTileLabel(scored, isWeak: true, isStrong: false) == "Zsírminőség, 74, leggyengébb")
        #expect(scoreTileLabel(scored, isWeak: false, isStrong: true) == "Zsírminőség, 74, legerősebb")
        #expect(scoreTileLabel(missing, isWeak: false, isStrong: false) == "Feldolgozottság, nincs adat")
    }

    /// Only the meal's drawer stacks its rows, and only at the accessibility text sizes; the recipe's never does.
    @Test func onlyTheMealsDrawerStacks_onlyAtTheAccessibilitySizes() {
        for size in DynamicTypeSize.allCases {
            #expect(ScoreSubject.meal.stacks(size) == size.isAccessibilitySize)
            #expect(!ScoreSubject.recipe.stacks(size))
        }
    }

    /// At its largest, the stacked name's longest word still fits a 375 pt wide phone (22 pt padding on both sides).
    @Test func everyStackedNameFitsWithoutBreakingAWord() {
        #expect(ScoreDimensionDetail.stackedNameMax == .accessibility2)
        let traits = UITraitCollection(preferredContentSizeCategory: .accessibilityLarge) // = .accessibility2
        let size = UIFontMetrics(forTextStyle: .body).scaledValue(for: ScoreDimensionDetail.nameSize, compatibleWith: traits)
        let system = UIFont.systemFont(ofSize: size)
        let font = UIFont(descriptor: system.fontDescriptor.withDesign(.serif)!, size: size)
        for (_, name) in etelDimensionOrder {
            for word in name.split(separator: " ") {
                let width = (String(word) as NSString).size(withAttributes: [.font: font]).width
                #expect(width <= 375 - 2 * 22, "\(word) is \(width) pt wide")
            }
        }
    }
}
