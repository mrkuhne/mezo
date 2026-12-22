import Foundation
import Testing
import UIKit
import BoopCore
@testable import Boop

/// The small texts of the Porcelán meal and recipe pages (row 14, `mezo-r36n9.421.45`): what VoiceOver says for a card
/// that shows only its name, the rank sentence, the marks in front, and a clay picture for every dimension.
@MainActor
struct PEtelOldalakTests {
    @Test func ingredientLineNamesTheFirstThreeAndCountsTheRest() {
        #expect(PEO.ingredientLine([]) == nil)
        #expect(PEO.ingredientLine(["Csirkemell"]) == "Csirkemell")
        #expect(PEO.ingredientLine(["Csirkemell", "tortilla lap"]) == "Csirkemell és tortilla lap")
        #expect(PEO.ingredientLine(["Csirkemell", "Tortilla lap", "Saláta"]) == "Csirkemell, tortilla lap és saláta")
        #expect(PEO.ingredientLine(["Csirkemell", "Tortilla lap", "Saláta", "Joghurt", "Lime"]) == "Csirkemell, tortilla lap, saláta és még 2")
    }

    @Test func ingredientLineKeepsANameThatStartsWithACapitalAcronym() {
        #expect(PEO.ingredientLine(["Tojás", "UHT tej"]) == "Tojás és UHT tej")
    }

    @Test func everyDimensionHasItsOwnClayPicture() {
        let ids = etelDimensionOrder.map(\.id) + ["portion"]
        let pictures = ids.map(PEOScoreTiles.picture)
        #expect(Set(pictures).count == ids.count)
        for p in pictures { #expect(UIImage(named: p) != nil, "\(p)") }
    }

    @Test func rankLineTakesTheRightArticles() {
        #expect(PEO.rankLine(position: 1, of: 5) == "Az 5 recepted közül az 1. legjobb.")
        #expect(PEO.rankLine(position: 2, of: 4) == "A 4 recepted közül a 2. legjobb.")
    }

    @Test func stepsLineJoinsTheCountAndTheTime() {
        #expect(PEO.stepsLine(steps: 6, time: "35 perc") == "6 lépés, 35 perc")
        #expect(PEO.stepsLine(steps: 0, time: "35 perc") == "35 perc")
        #expect(PEO.stepsLine(steps: 3, time: nil) == "3 lépés")
        #expect(PEO.stepsLine(steps: 0, time: nil) == nil)
    }

    @Test func attentionKeepsOnlyTheMarksThatAskForIt() {
        let badges = [DraftBadge(text: "Glutén · allergia", tone: .stop), DraftBadge(text: "Tej · kerülöd", tone: .warn),
                      DraftBadge(text: "Szója · nyomokban", tone: .notice), DraftBadge(text: "Ultra-feldolgozott", tone: .processed)]
        #expect(PEO.attention(badges).map(\.text) == ["Glutén · allergia", "Tej · kerülöd", "Ultra-feldolgozott"])
    }

    @Test func historyLineIsOneSentence() {
        let cal = Calendar(identifier: .gregorian)
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let d = cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12))!
        let log = RecipeLog(mealId: UUID(), slot: "lunch", loggedAt: d, kcal: 540, score: 0.7)
        #expect(PEO.historyLine([], problem: false, now: now, calendar: cal) == "Még nem ettél belőle.")
        #expect(PEO.historyLine(nil, problem: true, now: now, calendar: cal) == "Most nem látom, mikor etted.")
        #expect(PEO.historyLine(nil, problem: false, now: now, calendar: cal) == nil)
        #expect(PEO.historyLine([log], problem: false, now: now, calendar: cal)?.hasPrefix("1× etted (utoljára") == true)
    }
}
