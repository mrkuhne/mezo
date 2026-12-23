import AVFoundation
import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Porcelán recipe list and review (row 14b, `mezo-r36n9.421.61`): what the new screens decide on their own. The
/// review, the save and the filters are the shared logic, tested where they live.
@MainActor struct PReceptekTests {
    private func line(_ name: String, _ amount: Double = 100, catalog: UUID? = UUID(), confidence: Double = 1) -> ImportedLine {
        ImportedLine(name: name, amount: amount, unit: "g", catalogId: catalog, confidence: confidence, needsReview: confidence <= 0.6, sourceText: nil)
    }
    private func draft(_ lines: [ImportedLine]) -> RecipeImportDraft {
        RecipeImportDraft(name: "Görög csirkesaláta", category: "lunch", servings: 4, steps: ["Keverd össze."], lines: lines,
                          sourceUrl: nil, needsReview: true, cookedWeightG: nil)
    }

    @Test func onlyWhatNeedsHimIsAsked() {
        var r = RecipeReview(draft: draft([line("Csirkemell"), line("Feta", confidence: 0.5), line("Só", 0), line("Ismeretlen", catalog: nil)]))
        #expect(r.lines.filter(PRecipeReview.asking).map(\.line.name) == ["Feta", "Só", "Ismeretlen"])
        r.confirm(r.lines[1].id)
        r.remove(r.lines[3].id)   // taken out: it asks nothing any more, and stays in the list to be put back
        #expect(r.lines.filter(PRecipeReview.asking).map(\.line.name) == ["Só"])
        #expect(r.lines.count == 4)
    }

    /// Whatever holds the save back is a card in front of him, never something he has to look for.
    @Test func everyWaitingRowIsInFront() {
        let r = RecipeReview(draft: draft([line("A", confidence: 0.3), line("B", 0), line("C", catalog: nil), line("D")]))
        #expect(Set(r.pendingConfirmation.map(\.id)).isSubset(of: Set(r.lines.filter(PRecipeReview.asking).map(\.id))))
    }

    @Test func aTypedAmountIsReadInBothForms() {
        #expect(PRecipeAmount.parse("1,5") == 1.5)
        #expect(PRecipeAmount.parse("1.5") == 1.5)
        #expect(PRecipeAmount.parse("1 200") == 1200)
        #expect(PRecipeAmount.parse("") == nil)
        #expect(PRecipeAmount.parse("-2") == nil)
        #expect(PRecipeAmount.parse("nan") == nil)
        #expect(PRecipeAmount.parse("inf") == nil)
    }

    /// 400 deleted to be retyped passes through 40 and 4; the empty field means 400 again, not 4.
    @Test func anEmptiedFieldKeepsWhatStoodThere() {
        #expect(PRecipeAmount.typed("4", before: 400, in: 0...1000) == 4)
        #expect(PRecipeAmount.typed("", before: 400, in: 0...1000) == 400)
        #expect(PRecipeAmount.typed(",", before: 400, in: 0...1000) == 400)
        #expect(PRecipeAmount.typed("0", before: 4, in: 1...12) == nil)
        #expect(PRecipeAmount.typed("120", before: 4, in: 1...12) == nil)
    }

    @Test func aSmallAmountKeepsItsDecimals() {
        #expect(PRecipeAmount.show(0.25) == "0,25")
        #expect(PRecipeAmount.show(0.04) == "0,04")
        #expect(PRecipeAmount.show(0.3) == "0,3")
        #expect(PRecipeAmount.show(1.1) == "1,1")
        #expect(PRecipeAmount.show(400) == "400")
    }

    @Test func aRefusedCameraIsNotAMissingOne() {
        #expect(PRecipeCamera.state(available: false, status: .authorized) == .missing)
        #expect(PRecipeCamera.state(available: true, status: .denied) == .refused)
        #expect(PRecipeCamera.state(available: true, status: .restricted) == .refused)
        #expect(PRecipeCamera.state(available: true, status: .notDetermined) == .ready)
        #expect(PRecipeCamera.state(available: true, status: .authorized) == .ready)
    }

    @Test func theOldNameNeverShows() {
        #expect(pRecipeText("Boop most nem elérhető.") == "Atlas most nem elérhető.")
    }

    /// Reviewed through the model the new screens drive, the save carries what today's review sends.
    @Test func theSaveIsTodays() async throws {
        let chicken = UUID(), feta = UUID()
        let model = RecipeImportModel(mode: .text, food: nil, review: RecipeReview(draft: draft([line("Csirkemell", 400, catalog: chicken), line("Feta", 90, catalog: feta, confidence: 0.5)])))
        let id = try #require(model.review?.lines.last?.id)
        model.setAmount(id, 120)
        model.confirmAll()
        model.review?.servings = 3
        model.review?.category = "dinner"
        let body = try #require(model.review?.request())
        #expect(model.review?.canSave == true)
        #expect(body.servings == 3)
        #expect(body.category == "dinner")
        #expect(body.lines.map(\.catalogId) == [chicken, feta])
        #expect(body.lines.map(\.amount) == [400, 120])
    }
}
