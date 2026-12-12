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

    /// The final composition (owner decision 2026-12-13): C · Hibrid with the symmetric instruments and B's Boop surface.
    @Test func theFinalCompositionIsTheOwnersChoice() {
        let f = MaLayout.vegleges
        #expect(f.form(.dials) == .card)        // the symmetric row of instruments, labels outside
        #expect(f.form(.boop) == .module)       // B: the second thought under a rule, no box in the box
        #expect(f.form(.tanulas) == .module)
        #expect(f.form(.napCarousel) == .card)
        #expect(f.form(.szokasok) == .module)
        #expect(f.form(.rutin) == .open)
        #expect(f.form(.szakertok) == .card)
        #expect(f.form(.timeline) == .open)     // no cards of its own
        // apart from the two owner changes it is C
        for block in MaBlock.allCases where block != .dials && block != .boop { #expect(f.form(block) == MaLayout.hibrid.form(block)) }
    }

    /// The illustrated look opens on the final composition; the four earlier ones stay for comparison.
    @Test func theFinalCompositionIsTheStandardAndTheEarlierOnesStay() {
        #expect(MaLayout.standard == .vegleges)
        #expect(MaLayout.allCases == [.vegleges, .kartyak, .fluid, .bento, .hibrid])
        #expect(MaLayout.parse("final") == .vegleges)
        #expect(MaLayout.parse("vegleges") == .vegleges)
        #expect(Set(MaLayout.allCases.map(\.label)).count == MaLayout.allCases.count)
    }

    /// Every block is built from one of the five primitives, every primitive is used, and the form follows it.
    @Test func theFinalCompositionUsesAllFivePrimitives() {
        #expect(Set(MaBlock.allCases.map(\.primitive)) == Set(ATPrimitive.allCases))
        for block in MaBlock.allCases {
            let form = MaLayout.vegleges.form(block)
            switch block.primitive {
            case .instrument, .card: #expect(form == .card)
            case .bento: #expect(form == .module)
            case .canvas: #expect(form == .open)
            case .narrative: #expect(form != .open)   // a narrative surface always has a surface
            }
        }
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
