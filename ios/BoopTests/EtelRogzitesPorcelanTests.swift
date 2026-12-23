import Foundation
import Testing
import UIKit
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 13 · Étkezés rögzítése (`mezo-r36n9.421.41`): the Porcelán capture shares the old sheet's model and its
/// opening moves; these pin the shared opening and the new face's pure choices.
@MainActor struct EtelRogzitesPorcelanTests {
    struct NoDrafter: MealDrafting {
        func draft(date: Date, text: String?, photo: Data?, barcode: String?) async throws -> MealDraft {
            MealDraft(date: "2026-12-21", slot: "lunch", title: nil, items: [])
        }
    }

    private func model() -> MealComposerModel {
        MealComposerModel(drafter: NoDrafter(), saver: { _, _, _ in throw FoodFetchError.offline }, outbox: nil)
    }

    /// Every entrance opens the same step in both looks (`MealComposerModel.begin`, shared by the two sheets).
    @Test func everyEntranceOpensItsStep() async {
        let photo = model(); #expect(await photo.begin(MealStart(entrance: .photo)) == .photo); #expect(photo.stage == .pick)
        let text = model(); #expect(await text.begin(MealStart(entrance: .text)) == .type)
        let pick = model(); #expect(await pick.begin(MealStart(entrance: .pick)) == .none); #expect(pick.stage == .pick)
        let barcode = model(); _ = await barcode.begin(MealStart(entrance: .barcode)); #expect(barcode.stage == .barcode)
        let pantry = model(); _ = await pantry.begin(MealStart(entrance: .pantry)); #expect(pantry.stage == .pantry)
        let recipe = model(); _ = await recipe.begin(MealStart(entrance: .recipe)); #expect(recipe.stage == .recipes)
        let usual = model(); _ = await usual.begin(MealStart(entrance: .usual)); #expect(usual.stage == .usuals)
        let facts = LookupItem(name: "Joghurt", per: 100, unit: "g", kcal: 60, proteinG: 4, carbsG: 5, fatG: 3, allergens: [:])
        let serving = model(); _ = await serving.begin(MealStart(entrance: .serving, serving: facts))
        #expect(serving.stage == .serving)
        #expect(serving.scanned?.item.name == "Joghurt")
    }

    /// The folded „Mikor" row says the window, and the moment only when it is not now (owner: the time of a logged
    /// meal does not matter; here it is the value being set).
    @Test func whenRowSaysTheWindowAndOnlyAnOtherMoment() {
        let cal = Calendar.current
        let now = Date()
        #expect(PMealWhenRow.label(slot: "Ebéd", at: now, now: true) == "Most · Ebéd")
        let yesterday = cal.date(bySettingHour: 19, minute: 30, second: 0, of: cal.date(byAdding: .day, value: -1, to: now)!)!
        #expect(PMealWhenRow.label(slot: "Vacsora", at: yesterday, now: false) == "Vacsora · tegnap 19:30")
        let earlier = cal.date(bySettingHour: 0, minute: 5, second: 0, of: now)!
        #expect(PMealWhenRow.label(slot: "Reggeli", at: earlier, now: false) == "Reggeli · ma 00:05")
    }

    /// „Most" only for a stamp that is now: a card opened later keeps its capture's moment until he picks another.
    @Test func anEarlierCaptureNeverSaysNow() {
        let earlier = Date().addingTimeInterval(-5 * 3600)
        let draft = MealDraft(date: "2026-12-21", slot: "breakfast", title: nil, items: [])
        let day = DateFormatter(); day.locale = Locale(identifier: "en_US_POSIX"); day.dateFormat = "yyyy-MM-dd"
        func card(_ at: Date, _ state: PendingDraft.State) -> PendingDraft {
            PendingDraft(id: UUID(), capturedAt: at, date: day.string(from: at), text: nil, barcode: nil, photoRef: nil, state: state)
        }
        let fresh = model(); #expect(fresh.isNow)
        fresh.setTime(earlier); #expect(!fresh.isNow)
        fresh.setTime(nil); #expect(fresh.isNow)
        let adopted = model(); adopted.adopt(card(earlier, .ready(draft)), photo: nil)
        #expect(!adopted.isNow && adopted.capturedAt == earlier)
        adopted.setTime(nil); #expect(adopted.isNow)
        let tooOld = model(); tooOld.adopt(card(Date().addingTimeInterval(-9 * 86400), .ready(draft)), photo: nil)
        #expect(tooOld.isNow && tooOld.redated, "dated today, and the sheet says so")
        let failed = model(); failed.adoptFailed(card(earlier, .failed("x")), photo: nil)
        #expect(!failed.isNow && failed.redoesOldCapture)
    }

    /// The amount is typed over a field that also holds the unit and grouping spaces.
    @Test func aTypedAmountKeepsItsNumber() {
        #expect(PMealServingPage.amount("250 g") == 250)
        #expect(PMealServingPage.amount("1\u{00A0}250 ml") == 1250)
        #expect(PMealServingPage.amount("12,5") == 12.5)
        #expect(PMealServingPage.amount(" g") == nil)
    }

    /// Return in a line's name never becomes part of the saved name.
    @Test func returnNeverBreaksALinesName() {
        #expect(PMealDraftLine.typedName("csirke\n", was: "csirke") == "csirke")
        #expect(PMealDraftLine.typedName("csir\nke", was: "csirke") == "csirke")
        #expect(PMealDraftLine.typedName("barna\nrizs", was: "") == "barna rizs")
        #expect(PMealDraftLine.typedName("csirkemell", was: "csirke") == "csirkemell")
    }

    /// Four equal values; a value the label lacks reads „–", never a made-up zero, and VoiceOver hears it in words.
    @Test func macroTilesNeverMakesUpAZero() {
        #expect(PMealMacroTiles.text(.kcal, 612.4) == "612 kcal")
        #expect(PMealMacroTiles.text(.protein, 41.6) == "42 g")
        #expect(PMealMacroTiles.text(.fat, nil) == "–")
        #expect(PMealMacroTiles.spoken(kcal: 612, p: 41, c: nil, f: 22)
                == "612 kilokalória, szénhidrát nincs adat, fehérje 41 gramm, zsír 22 gramm")
    }

    /// A usual meal shows the sum of its lines; without lines only the server's energy, never made-up macros.
    @Test func usualMealSumsItsLines() {
        let shelf = PantryRow(id: UUID(), name: "Zabpehely", kind: "food", per: 100, unit: "g", kcal: 370, proteinG: 13, carbsG: 60, fatG: 7,
                              allergens: [:], onShelf: true)
        let item = DraftItem(pantry: shelf)!
        let full = PMealListPage.total(UsualMeal(key: "a", title: "Kása", slot: "breakfast", count: 3, lastLoggedAt: .now, items: [item, item]))
        #expect(full.p == item.contribution.p * 2)
        #expect(full.kcal == item.contribution.kcal * 2)
        let bare = PMealListPage.total(UsualMeal(key: "b", title: "Kávé", slot: "snack", count: 3, lastLoggedAt: .now, kcal: 90))
        #expect(bare.kcal == 90); #expect(bare.p == nil)
    }

    /// Every pantry group has its picture, and no two groups share one.
    @Test func everyFoodGroupHasItsOwnPicture() {
        let pictures = NewPantryFood.categories.map { PMealGroupArt.picture($0.key) }
        #expect(Set(pictures).count == pictures.count)
        for p in pictures { #expect(UIImage(named: p) != nil, "\(p) is missing") }
    }

    /// The capture's doors wear the „+" panel's icons, so a door looks the same wherever it opens from; all but the
    /// barcode (drawn on the panel too) are clay pictures.
    @Test func doorsWearThePanelsIcons() {
        #expect(PMealDoorRow.recipe == PCapturePanel.symbol(.meal(.recipe, text: "")))
        #expect(PMealDoorRow.pantry == PCapturePanel.symbol(.meal(.pantry, text: "")))
        #expect(PMealDoorRow.barcode == PCapturePanel.symbol(.meal(.barcode, text: "")))
        #expect(PMealDoorRow.photo == PCapturePanel.symbol(.meal(.photo, text: "")))
        for symbol in [PMealDoorRow.recipe, PMealDoorRow.pantry, PMealDoorRow.usual, PMealDoorRow.photo, PMealDoorRow.gallery] {
            #expect(PCIconSet.keys[symbol] != nil, "\(symbol) has no clay icon")
        }
    }

    /// The working step reads the same steps as the old sheet.
    @Test func workingStepsAreShared() {
        #expect(MealScanView.steps(photo: true).first == "Megnézem a képet…")
        #expect(MealScanView.steps(photo: false).count == 3)
    }
}
