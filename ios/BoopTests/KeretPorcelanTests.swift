import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 1 · Keret (`mezo-r36n9.421.10`): the pure choices of the Porcelán „+" panel, bell and account sheet.
@MainActor struct KeretPorcelanTests {
    /// Every door of the panel shows its own icon: two doors with the same picture read as one (the look round caught
    /// the recipe chip and the journal door both wearing the book).
    @Test func everyPanelDoorHasItsOwnIcon() {
        let picks = CaptureSheet.foodChips.map(\.pick) + CaptureSheet.doors.map(\.pick)
        let symbols = picks.map(PCapturePanel.symbol)
        #expect(Set(symbols).count == symbols.count)
        #expect(PCapturePanel.symbol(.quick(.journal)) == "book.fill")
        #expect(PCapturePanel.symbol(.meal(.recipe, text: "")) == "text.book.closed.fill")
    }

    /// The doors wear the clay icon family wherever it has one (`kanon.md` §7); only text and barcode stay drawn.
    @Test func panelDoorsUseTheClayIcons() {
        let drawn = CaptureSheet.doors.map(\.pick).map(PCapturePanel.symbol).filter { PCIconSet.keys[$0] == nil }
        #expect(drawn.isEmpty, "doors without a clay icon: \(drawn)")
    }

    /// A to-do wears the hue of the page it opens: food lists honey, the week and the evening blue, measuring violet.
    @Test func bellToDosWearTheirPagesHue() {
        #expect(PCsengoSheet.hue(.menu) == .food)
        #expect(PCsengoSheet.hue(.lista) == .food)
        #expect(PCsengoSheet.hue(.heted) == .sky)
        #expect(PCsengoSheet.hue(.este) == .sky)
        #expect(PCsengoSheet.hue(.meres) == .lavender)
        for kind in CsengoKind.allCases { _ = PCsengoSheet.hue(kind) }
    }

    /// The look choices keep the old sheet's words.
    @Test func appearanceFootnotesMatchTheOldSheet() {
        #expect(PAccountSheet.footnote(.dark) == "Az app mindig sötét.")
        #expect(PAccountSheet.footnote(.light) == "Az app mindig világos.")
        #expect(PAccountSheet.footnote(.system).hasPrefix("Követi a telefonod beállítását"))
    }
}
