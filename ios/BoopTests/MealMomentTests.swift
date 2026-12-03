import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Testing
import BoopCore
@testable import Boop

/// The meal moment (mezo-r36n9.240, step 6): which saves open the meal sheet and which keep today's toast (spec §5.1),
/// and when the one shared presenter may open it (§5.4).
@MainActor
struct MealMomentTests {
    private func meal(score: Double?, slot: String = "lunch", date: String = "2026-11-13") -> BoopCore.Meal {
        BoopCore.Meal(id: UUID(), slot: slot, loggedAt: Date(timeIntervalSince1970: 1_794_000_000), mealDate: date,
                      title: "Csirkés rizs", macros: Macros(kcal: 469, p: 38, c: 52, f: 11), score: score)
    }

    // MARK: Which saves open the sheet

    @Test func scoreDecides() {
        for score in [0, 0.83] {
            let m = meal(score: score)
            #expect(MealSaved.of(m, toast: "t", quiet: ["q"]) == .moment(MealMoment(meal: m, quiet: ["q"]), toast: "t"))
        }
        #expect(MealSaved.of(meal(score: nil), toast: "t", quiet: ["q"]) == .toast("t"))
    }

    @Test func drinkIsAToast() {
        #expect(MealSaved.of(meal(score: 0.9, slot: "drink"), toast: "Kávé rögzítve", quiet: []) == .toast("Kávé rögzítve"))
    }

    @Test func everyMomentKeepsTodaysToast() {
        let m = meal(score: 0.5)
        #expect(MealSaved.of(m, toast: "Csirkés rizs rögzítve · 469 kcal", quiet: []).toast == "Csirkés rizs rögzítve · 469 kcal")
        #expect(MealMoment(meal: m, quiet: []).id == m.id)
    }

    // MARK: When the presenter opens it

    @Test func waitsForTheComposerToGo() {
        let moment = MealMoment(meal: meal(score: 0.83), quiet: [])
        var gate = MealMomentGate()
        gate.surface = .closing
        #expect(gate.arrive(.moment(moment, toast: "t")) == .none)
        #expect(gate.surfaceClosed() == .present(moment))
        #expect(gate.surfaceClosed() == .none, "presented once")
    }

    @Test func aClearPagePresentsAtOnce() {
        let moment = MealMoment(meal: meal(score: 0.83), quiet: [])
        var gate = MealMomentGate()
        #expect(gate.arrive(.moment(moment, toast: "t")) == .present(moment))
        #expect(gate.surface == .open, "the sheet itself is now up")
        #expect(gate.surfaceClosed() == .none)
        #expect(gate.surface == .clear)
    }

    @Test func lateSaveIsAToast() {
        let moment = MealMoment(meal: meal(score: 0.83), quiet: [])
        var gate = MealMomentGate()
        gate.surface = .closing          // the composer was swiped away …
        _ = gate.surfaceClosed()
        gate.surface = .open             // … and something else opened before the save answered
        #expect(gate.arrive(.moment(moment, toast: "Csirkés rizs rögzítve")) == .toast("Csirkés rizs rögzítve"))
        #expect(gate.surfaceClosed() == .none)
    }

    @Test func anotherPageOpened() {
        var gate = MealMomentGate()
        gate.surface = .open
        #expect(gate.arrive(.moment(MealMoment(meal: meal(score: 1), quiet: []), toast: "t")) == .toast("t"))
    }

    @Test func plainToastsAlwaysPass() {
        for surface in [MealMomentGate.Surface.clear, .open, .closing] {
            var gate = MealMomentGate()
            gate.surface = surface
            #expect(gate.arrive(.toast("Kávé rögzítve")) == .toast("Kávé rögzítve"))
        }
    }

    /// A save answer for a composer that is no longer the open one (swiped away, back on a clear page) is only a toast.
    @Test func aStaleComposerAnswerIsAToast() {
        let model = MealMomentModel()
        var toasts: [String] = []
        model.onToast = { toasts.append($0) }
        let moment = MealMoment(meal: meal(score: 0.83), quiet: [])
        model.composerDone(.moment(moment, toast: "Csirkés rizs rögzítve"), current: false)
        #expect(model.presented == nil && toasts == ["Csirkés rizs rögzítve"])
    }

    @Test func theOpenComposerWaitsThenPresents() {
        let model = MealMomentModel()
        var toasts: [String] = []
        model.onToast = { toasts.append($0) }
        let moment = MealMoment(meal: meal(score: 0.83), quiet: [])
        model.composerDone(.moment(moment, toast: "t"), current: true)
        #expect(model.presented == nil, "the composer is still on screen")
        model.surfaceClosed()
        #expect(model.presented == moment && toasts.isEmpty)
    }

    @Test func backingOutPresentsNothing() {
        let model = MealMomentModel()
        model.composerDone(nil, current: true)
        model.surfaceClosed()
        #expect(model.presented == nil)
    }
}

// MARK: - A sheet SwiftUI dropped (review I1)

@MainActor
struct MealMomentDropTests {
    private let meal = BoopCore.Meal(id: UUID(), slot: "lunch", loggedAt: Date(), mealDate: "2026-11-13", title: "Tál",
                                     macros: Macros(kcal: 400, p: 20, c: 40, f: 10), score: 0.7)

    /// Another sheet or cover of the host was up when the moment came: SwiftUI never showed it. The toast comes instead
    /// and the page is clear again for the next one.
    @Test func aDroppedSheetFallsBackToTheToast() async {
        let model = MealMomentModel()
        model.shownTimeout = 0.2
        var toasts: [String] = []
        model.onToast = { toasts.append($0) }
        let m = MealMoment(meal: meal, quiet: [])
        model.arrive(.moment(m, toast: "Tál rögzítve"))
        #expect(model.presented == m)
        for _ in 0..<50 where model.presented != nil { try? await Task.sleep(for: .milliseconds(100)) }   // a busy suite
        #expect(model.presented == nil && toasts == ["Tál rögzítve"])
        model.arrive(.moment(m, toast: "Tál rögzítve"))
        #expect(model.presented == m, "not stuck")
    }

    @Test func aShownSheetStays() async {
        let model = MealMomentModel()
        model.shownTimeout = 0.2
        var toasts: [String] = []
        model.onToast = { toasts.append($0) }
        let m = MealMoment(meal: meal, quiet: [])
        model.arrive(.moment(m, toast: "t"))
        model.sheetShown()
        try? await Task.sleep(for: .milliseconds(500))
        #expect(model.presented == m && toasts.isEmpty)
    }
}

// MARK: - The saves (spec §5.1), one per row

@MainActor
struct MealMomentSaveTests {
    let calls = MealCalls()
    let dir: URL = {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("boop-moment-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    let moment = Date(timeIntervalSince1970: 1_794_000_000)
    let transport = ScriptedTransport()

    private func box() -> FoodOutbox {
        let outbox = Outbox(directory: dir, sender: MealDraftSender(drafter: MealDrafter(calls: calls), directory: dir))
        return FoodOutbox(outbox: outbox, directory: dir)
    }

    private func composer(score: Double?, outbox: FoodOutbox? = nil) -> MealComposerModel {
        let c = calls
        return MealComposerModel(
            drafter: MealDrafter(calls: calls),
            saver: { d, ref, at in
                try await c.save(ref, at)
                let lands = await c.photoLands
                return BoopCore.Meal(id: UUID(), slot: d.slot, loggedAt: at, mealDate: d.date, title: d.title,
                                     macros: d.total, score: score, hasPhoto: d.photo != nil && lands)
            },
            outbox: outbox ?? box(), online: { true }, clock: { moment })
    }

    @Test func aScoredComposerSaveIsAMoment() async {
        let m = composer(score: 0.74)
        m.text = "csirke rizzsel"
        await m.submit()
        guard case .saved(.moment(let mm, let toast)) = await m.save() else { Issue.record("expected a moment"); return }
        #expect(toast == "csirke rizzsel rögzítve · 221 kcal")
        #expect(mm.quiet.isEmpty && mm.meal.score == 0.74 && mm.meal.mealDate == "2026-11-13")
    }

    @Test func aComposerSaveWithoutAScoreIsAToast() async {
        let m = composer(score: nil)
        m.text = "csirke rizzsel"
        await m.submit()
        #expect(await m.save() == .saved(.toast("csirke rizzsel rögzítve · 221 kcal")))
    }

    private func png() throws -> Data {
        let ctx = try #require(CGContext(data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let data = NSMutableData()
        let dest = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, try #require(ctx.makeImage()), nil); CGImageDestinationFinalize(dest)
        return data as Data
    }

    @Test func aPhotoLeftOnThePhoneIsAQuietLine() async throws {
        await calls.setPhotoLands(false)
        let m = composer(score: 0.6)
        await m.setPhoto(try png())
        m.text = "tál"
        await m.submit()
        guard case .saved(.moment(let mm, let toast)) = await m.save() else { Issue.record("expected a moment"); return }
        #expect(mm.quiet == ["a fotó még a telefonon vár"])
        #expect(toast.hasSuffix(" · a fotó még a telefonon vár"))
    }

    @Test func offlineAndRefusedKeepTodaysText() async {
        let m = composer(score: 0.6)
        m.text = "tál"
        await m.submit()
        await calls.setFailSave(.offline)
        #expect(await m.save() == .failed("Nincs net — a vázlat itt marad, próbáld újra, amint van."))
        await calls.setFailSave(.server)
        #expect(await m.save() == .failed("Nem sikerült elmenteni — próbáld újra."))
    }

    // MARK: Ready card and recipe (the store's own saves)

    private func store() async -> (EtelStore, FoodClient) {
        transport.on("getFuelDay", 200, #"{"date":"2026-11-13","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":0,"p":0,"c":0,"f":0,"water":0},"meals":[],"skippedKcal":0}"#)
        transport.on("getFuelPlan", 200, #"{"date":"2026-11-13","windows":[],"remaining":{"kcal":2400,"p":150,"c":260,"f":70}}"#)
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport))
        let s = EtelStore()
        await s.load(food: food, now: moment, extras: false)
        return (s, food)
    }

    private func created(score: String, date: String = "2026-11-13", slot: String = "lunch") -> String {
        #"{"id":"5b0e8a52-1c3d-4e0e-9a52-7d9d4c1a0b01","slot":"\#(slot)","loggedAt":"2026-11-13T12:40:00+01:00","mealDate":"\#(date)","title":"Lencsefőzelék","macros":{"kcal":512,"p":28,"c":60,"f":14},\#(score)"items":[],"hasPhoto":false}"#
    }

    private func card(date: String = "2026-11-13") -> PendingDraft {
        let rice = DraftItem(source: .estimate, name: "Lencse", amount: 300, unit: "g", per: 100, basisUnit: "g",
                             kcal: 170, proteinG: 9, carbsG: 20, fatG: 4, confidence: 0.6, needsReview: false)
        return PendingDraft(id: UUID(), capturedAt: moment, date: date, text: "lencse", barcode: nil, photoRef: nil,
                            state: .ready(MealDraft(date: date, slot: "lunch", title: "Lencsefőzelék", items: [rice])))
    }

    @Test func aScoredReadyCardIsAMoment() async {
        let (s, _) = await store()
        transport.on("createMeal", 201, created(score: #""score":{"value":0.8},"#))
        guard case .saved(.moment(let mm, let toast)) = await s.saveCard(card(), box: box()) else { Issue.record("expected a moment"); return }
        #expect(toast == "Lencsefőzelék rögzítve · 512 kcal")
        #expect(mm.meal.id == UUID(uuidString: "5b0e8a52-1c3d-4e0e-9a52-7d9d4c1a0b01") && mm.quiet.isEmpty)
    }

    @Test func aReadyCardWithoutAScoreIsAToast() async {
        let (s, _) = await store()
        transport.on("createMeal", 201, created(score: #""score":{"value":null},"#))
        #expect(await s.saveCard(card(), box: box()) == .saved(.toast("Lencsefőzelék rögzítve · 512 kcal")))
    }

    @Test func anEarlierDaysCardKeepsItsDay() async {
        let (s, _) = await store()
        transport.on("createMeal", 201, created(score: #""score":{"value":0.8},"#, date: "2026-11-11"))
        guard case .saved(.moment(let mm, _)) = await s.saveCard(card(date: "2026-11-11"), box: box()) else { Issue.record("expected a moment"); return }
        #expect(mm.meal.mealDate == "2026-11-11")
    }

    @Test func aReadyCardOfflineKeepsTodaysText() async {
        let (s, _) = await store()
        transport.on("createMeal") { _ in throw URLError(.notConnectedToInternet) }
        #expect(await s.saveCard(card(), box: box()) == .failed("Nincs net — a kártya megvár"))
    }

    private let recipe = Recipe(id: UUID(), name: "Lencsefőzelék", category: "lunch", servings: 2,
                                macros: Macros(kcal: 1024, p: 56, c: 120, f: 28))

    @Test func aOneTapRecipeIsAMoment() async {
        let (s, _) = await store()
        transport.on("createMeal", 201, created(score: #""score":{"value":0.52},"#))
        guard case .saved(.moment(let mm, let toast)) = await s.logRecipe(recipe, clientRef: UUID()) else { Issue.record("expected a moment"); return }
        #expect(toast == "Lencsefőzelék rögzítve · 512 kcal" && mm.quiet.isEmpty)
    }

    @Test func aOneTapRecipeKeepsItsFailureText() async {
        let (s, _) = await store()
        transport.on("createMeal") { _ in throw URLError(.notConnectedToInternet) }
        #expect(await s.logRecipe(recipe, clientRef: UUID()) == .failed("Nincs net — próbáld újra, ha van"))
        transport.on("createMeal", 500)
        #expect(await s.logRecipe(recipe, clientRef: UUID()) == .failed("Nem sikerült rögzíteni — próbáld újra"))
    }

    /// „Mentem, és rögzítem mára": the recipe's own save becomes a quiet line; a failed log is today's combined toast.
    @Test func saveAndLogNamesTheRecipeQuietly() {
        let m = BoopCore.Meal(id: UUID(), slot: "lunch", loggedAt: moment, mealDate: "2026-11-13", title: "Lencsefőzelék",
                              macros: Macros(kcal: 512, p: 28, c: 60, f: 14), score: 0.8)
        let logged = MealSaveOutcome.saved(.moment(MealMoment(meal: m, quiet: []), toast: "Lencsefőzelék rögzítve · 512 kcal"))
        guard case .moment(let mm, let toast) = savedAndLoggedResult(recipeName: "Lencsefőzelék", logged) else {
            Issue.record("expected a moment"); return
        }
        #expect(mm.quiet == ["Lencsefőzelék elmentve"])
        #expect(toast == "Lencsefőzelék elmentve · Lencsefőzelék rögzítve · 512 kcal")
        #expect(savedAndLoggedResult(recipeName: "Lencsefőzelék", .failed("Nincs net — próbáld újra, ha van"))
                == .toast("Lencsefőzelék elmentve — nincs net — próbáld újra, ha van"))
    }
}
