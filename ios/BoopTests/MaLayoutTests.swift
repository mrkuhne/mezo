import Testing
import BoopDesign
@testable import Boop

/// The layout exploration (mezo-r36n9.415): the whole experiment is one table. These pin what must not move — the
/// control is all cards, the day carousel stays cards everywhere, and a layout never decides *which* blocks exist.
@MainActor
struct MaLayoutTests {
    @Test func theControlIsAllCards() {
        for block in MaBlock.allCases { #expect(MaLayout.kartyak.form(block) == .card) }
    }

    @Test func theDayCarouselStaysCardsInEveryLayout() {
        for layout in MaLayout.allCases { #expect(layout.form(.napCarousel) == .card) }
    }

    @Test func eachVariantIsItsOwnComposition() {
        // Fluid: everything but the carousel lives on the canvas
        for block in MaBlock.allCases where block != .napCarousel { #expect(MaLayout.fluid.form(block) == .open) }
        // Bento: modules, with the experts kept as the second focal card
        #expect(MaLayout.bento.form(.szakertok) == .card)
        for block in MaBlock.allCases where block != .napCarousel && block != .szakertok { #expect(MaLayout.bento.form(block) == .module) }
        // Hybrid: canvas for the dials, the routine and the timeline; tiles for the weekly learning and the habits;
        // cards for Boop's message and the experts
        #expect(MaLayout.hibrid.form(.dials) == .open)
        #expect(MaLayout.hibrid.form(.rutin) == .open)
        #expect(MaLayout.hibrid.form(.timeline) == .open)
        #expect(MaLayout.hibrid.form(.tanulas) == .module)
        #expect(MaLayout.hibrid.form(.szokasok) == .module)
        #expect(MaLayout.hibrid.form(.boop) == .card)
        #expect(MaLayout.hibrid.form(.szakertok) == .card)
    }

    @Test func theSwitchParsesItsLaunchArguments() {
        #expect(MaLayout.parse("cards") == .kartyak)
        #expect(MaLayout.parse("fluid") == .fluid)
        #expect(MaLayout.parse("bento") == .bento)
        #expect(MaLayout.parse("hybrid") == .hibrid)
        #expect(MaLayout.parse("nonsense") == nil)
    }

    /// Outside the illustrated look there is only the control, whatever is stored.
    @Test func onlyTheIllustratedLookExplores() {
        let look = VKLook.current, stored = MaLayout.stored
        defer { VKLook.current = look; MaLayout.stored = stored }
        MaLayout.stored = .fluid
        VKLook.current = .eredeti
        #expect(MaLayout.current == .kartyak)
        VKLook.current = .atlasz
        #expect(MaLayout.current == .kartyak)
        VKLook.current = .atlaszRajz
        #expect(MaLayout.current == .fluid)
    }
}
