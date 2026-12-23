import CoreGraphics
import Testing
@testable import BoopDesign

/// Cards of the Porcelán look run the full width of the screen (`mezo-r36n9.421.70`): when a card widens, how far, and
/// where its content starts. The numbers are a 402 pt screen with the page's 20 pt margin, so a column of 362.
struct PCWideTests {
    private let screen: CGFloat = 402
    /// A card that takes every width it is offered, 100 tall.
    private func filling(_ w: CGFloat?) -> CGSize { CGSize(width: w ?? 300, height: 100) }
    /// A card that hugs its content: never wider than 120.
    private func hugging(_ w: CGFloat?) -> CGSize { CGSize(width: Swift.min(w ?? 120, 120), height: 44) }

    @Test func aCardOfferedThePagesColumnRunsOutByTheMargin() {
        #expect(PCWide.bleed(width: 362, screen: screen) == 20)
        // a page with its own narrower or wider margin, up to the reach
        #expect(PCWide.bleed(width: screen - 2 * 16, screen: screen) == 16)
        #expect(PCWide.bleed(width: screen - 2 * PCWide.reach, screen: screen) == PCWide.reach)
    }

    @Test func aCardOfferedLessThanTheColumnKeepsItsFrame() {
        #expect(PCWide.bleed(width: 175, screen: screen) == 0)                      // one of two tiles side by side
        #expect(PCWide.bleed(width: 362 * 0.9, screen: screen) == 0)                // a page of a swipe row
        #expect(PCWide.bleed(width: 362 - 2 * 18, screen: screen) == 0)             // a card inside a card
        #expect(PCWide.bleed(width: screen - 2 * (PCWide.reach + 1), screen: screen) == 0)
    }

    @Test func nothingWidensWhereTheRuleIsOff() {
        #expect(PCWide.bleed(width: 362, screen: 0) == 0)       // a sheet, a cover, the old look
        #expect(PCWide.bleed(width: nil, screen: screen) == 0)  // no width offered (an ideal-size pass)
        #expect(PCWide.bleed(width: .infinity, screen: screen) == 0)
        #expect(PCWide.bleed(width: screen, screen: screen) == 0)   // already at the edges
        #expect(PCWide.bleed(width: screen + 40, screen: screen) == 0)
    }

    @Test func aWidenedCardsContentStartsOnThePagesMargin() {
        #expect(PCWide.inset(padding: PC.tilePadding) == PC.margin - PC.tilePadding)
        #expect(PCWide.inset(padding: 16) == 4)
        #expect(PCWide.inset(padding: PC.margin) == 0)
        #expect(PCWide.inset(padding: 24) == 0)   // more padding than the margin: nothing is taken away
        #expect(PCWide.inset(padding: 0) == 0)    // a photo card fills to the edge
    }

    @Test func aFillingCardWidensAndStillReportsTheColumnsWidth() {
        var offered: [CGFloat?] = []
        let fit = PCWideLayout.fit(width: 362, screen: screen, inset: 2) { offered.append($0); return filling($0) }
        #expect(fit.bleed == 20)
        #expect(fit.inset == 2)
        #expect(fit.size == CGSize(width: 362, height: 100))   // the stack around it sees no change
        #expect(offered == [362 + 2 * 18])                       // the content gets the screen minus the inset
    }

    @Test func aCardThatHugsItsContentStaysWhereItIs() {
        let fit = PCWideLayout.fit(width: 362, screen: screen, inset: 2, measure: hugging)
        #expect(fit.bleed == 0)
        #expect(fit.inset == 0)
        #expect(fit.size == CGSize(width: 120, height: 44))
    }

    @Test func aCardInANarrowerSlotIsMeasuredOnceAndUnchanged() {
        var offered: [CGFloat?] = []
        let fit = PCWideLayout.fit(width: 175, screen: screen, inset: 2) { offered.append($0); return filling($0) }
        #expect(fit == PCWideLayout.Fit(bleed: 0, inset: 0, size: CGSize(width: 175, height: 100)))
        #expect(offered == [175])
    }

    @Test func aCardAlreadyOfferedTheWholeScreenOnlyMovesItsContentIn() {
        // inside `pcWide()` (a zoom source that runs full width itself)
        var offered: [CGFloat?] = []
        let fit = PCWideLayout.fit(width: screen, screen: screen, inset: 2) { offered.append($0); return filling($0) }
        #expect(fit == PCWideLayout.Fit(bleed: 0, inset: 2, size: CGSize(width: screen, height: 100)))
        #expect(offered == [screen - 4])
        // a photo card (no inset) there is left alone
        let photo = PCWideLayout.fit(width: screen, screen: screen, inset: 0, measure: filling)
        #expect(photo == PCWideLayout.Fit(bleed: 0, inset: 0, size: CGSize(width: screen, height: 100)))
    }

    @Test func withTheRuleOffTheCardIsExactlyWhatItWas() {
        var offered: [CGFloat?] = []
        let fit = PCWideLayout.fit(width: 362, screen: 0, inset: 2) { offered.append($0); return filling($0) }
        #expect(fit == PCWideLayout.Fit(bleed: 0, inset: 0, size: CGSize(width: 362, height: 100)))
        #expect(offered == [362])
    }

    @Test func theInsetNeverExceedsTheRoomTheCardGains() {
        // a page with a 1 pt margin: the content cannot step in further than the card runs out
        let fit = PCWideLayout.fit(width: screen - 2, screen: screen, inset: 4, measure: filling)
        #expect(fit.bleed == 1)
        #expect(fit.inset == 1)
        #expect(fit.size.width == screen - 2)
    }

    /// Content that never grows past 300 (a `frame(maxWidth:)` inside the card).
    private func capped(_ w: CGFloat?) -> CGSize { CGSize(width: Swift.min(w ?? 300, 300), height: 80) }

    @Test func placingAgreesWithMeasuring() {
        // the card is measured with the offer and placed in the size it answered: both must decide the same
        let inset: CGFloat = 2
        let kinds: [(CGFloat?) -> CGSize] = [filling, hugging, capped]
        for measure in kinds {
            for offer in [362, 370, screen, 175] as [CGFloat] {
                let sized = PCWideLayout.fit(width: offer, screen: screen, inset: inset, measure: measure)
                let placed = PCWideLayout.fit(width: sized.size.width, screen: screen, inset: inset, measure: measure)
                #expect(placed.size == sized.size)
                if sized.size.width == offer { #expect(placed == sized) }
                // a card that did not take the offer is placed as it is, never widened afterwards
                if sized.bleed == 0, sized.inset == 0 { #expect(placed.bleed == 0) }
            }
        }
    }

    @Test func aHuggingCardOfferedTheWholeScreenKeepsItsOwnWidth() {
        let fit = PCWideLayout.fit(width: screen, screen: screen, inset: 2, measure: hugging)
        #expect(fit == PCWideLayout.Fit(bleed: 0, inset: 0, size: CGSize(width: 120, height: 44)))
    }

    @Test func contentThatAnswersWiderThanOfferedStillReportsTheColumn() {
        let fit = PCWideLayout.fit(width: 362, screen: screen, inset: 2) { CGSize(width: ($0 ?? 0) + 10, height: 60) }
        #expect(fit.bleed == 20)
        #expect(fit.size.width == 372)   // 10 wider than its slot, as it was before the rule
    }

    @Test func theSmallestMarginThatCountsIsOnePoint() {
        #expect(PCWide.bleed(width: screen - 2, screen: screen) == 1)
        #expect(PCWide.bleed(width: screen - 1.9, screen: screen) == 0)
    }
}
