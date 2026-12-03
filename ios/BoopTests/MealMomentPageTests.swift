import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

/// mezo-r36n9.240 step 7: the shared presenter on screen — the sheet opens only after the composer is gone, the recipe
/// page presents its own over a full-screen cover, and „Részletek" opens the meal's page on its own day.
@MainActor
@Suite(.serialized)
struct MealMomentPageTests {
    private let meal = BoopCore.Meal(id: UUID(), slot: "lunch", loggedAt: Date(timeIntervalSince1970: 1_794_000_000),
                                     mealDate: "2026-11-11", title: "Lencsefőzelék",
                                     macros: Macros(kcal: 512, p: 28, c: 60, f: 14), score: 0.83)
    private var moment: MealMoment { MealMoment(meal: meal, quiet: []) }

    private func wait(_ condition: () -> Bool) async {
        for _ in 0..<60 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
    }

    private func host<V: View>(_ view: V) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        return window
    }

    private func presentedDepth(_ window: UIWindow) -> Int {
        var n = 0, vc = window.rootViewController?.presentedViewController
        while let v = vc { n += 1; vc = v.presentedViewController }
        return n
    }

    @Test func theSheetOpensOnlyAfterTheComposerIsGone() async throws {
        let model = MealMomentModel()
        let state = ComposerStandIn()
        let window = try host(ComposerHost(model: model, state: state))
        defer { window.isHidden = true }
        state.open = true
        await wait { presentedDepth(window) == 1 }
        model.composerDone(.moment(moment, toast: "t"), current: true)
        #expect(model.presented == nil, "never over the composer")
        state.open = false                                     // the host clears its sheet
        await wait { model.presented != nil && presentedDepth(window) == 1 }
        #expect(model.presented == moment)
        await wait { (window.rootViewController?.presentedViewController as? UIHostingController<AnyView>) != nil || presentedDepth(window) == 1 }
        #expect(presentedDepth(window) == 1, "one sheet: the meal's, over the page")
    }

    @Test func theRecipePagePresentsItsOwnSheet() async throws {
        let model = MealMomentModel()
        let window = try host(CoverHost(model: model))
        defer { window.isHidden = true }
        await wait { presentedDepth(window) == 1 }             // the recipe page's full-screen cover
        model.arrive(.moment(moment, toast: "t"))
        await wait { presentedDepth(window) == 2 }
        #expect(presentedDepth(window) == 2, "the sheet over the cover, never inside it")
    }

    @Test func detailsOpenAfterTheSheetOnTheSavedMeal() async throws {
        let model = MealMomentModel()
        let window = try host(Color.black.mealMoment(model))
        defer { window.isHidden = true }
        model.arrive(.moment(moment, toast: "t"))
        await wait { presentedDepth(window) == 1 }
        model.openDetails()
        #expect(model.details == nil, "the sheet goes first")
        await wait { model.details != nil }
        #expect(model.details?.id == meal.id)
        await wait { presentedDepth(window) == 1 }
        model.details = nil                                    // back
        await wait { presentedDepth(window) == 0 }
        #expect(presentedDepth(window) == 0)
        model.arrive(.moment(moment, toast: "t"))
        #expect(model.presented == moment, "the page is clear again")
    }

    @Test func swipeAndBackDoTheSame() {
        for _ in 0..<2 {
            let model = MealMomentModel()
            model.arrive(.moment(moment, toast: "t"))
            model.dismissMoment(); model.momentGone()
            #expect(model.presented == nil && model.details == nil)
            model.arrive(.moment(moment, toast: "t"))
            #expect(model.presented == moment)
        }
    }

    @Test func detailsOnlyOpenFromItsButton() {
        let model = MealMomentModel()
        model.arrive(.moment(moment, toast: "t"))
        model.dismissMoment(); model.momentGone()
        #expect(model.details == nil)
    }

    @Test func detailsLoadTheMealsOwnDay() async throws {
        let noon = mealDayNoon("2026-11-11")
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour], from: noon)
        #expect(c.year == 2026 && c.month == 11 && c.day == 11 && c.hour == 12)

        let transport = ScriptedTransport()
        transport.on("getFuelDay", 200, #"{"date":"2026-11-11","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":0,"p":0,"c":0,"f":0,"water":0},"meals":[],"skippedKcal":0}"#)
        transport.on("getFuelPlan", 200, #"{"date":"2026-11-11","windows":[],"remaining":{"kcal":2400,"p":150,"c":260,"f":70}}"#)
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport))
        let window = try host(MealMomentDetail(meal: meal, undo: MealUndo(), onSaved: {}, onClose: {})
            .environment(\.foodClient, food))
        defer { window.isHidden = true }
        await wait { transport.count("getFuelDay") > 0 }
        #expect(transport.pathsOf("getFuelDay").first?.contains("2026-11-11") == true)
    }
}

@MainActor @Observable
private final class ComposerStandIn { var open = false }

/// The hosts' pattern: a composer sheet whose `onDismiss` tells the model, and the shared presenter.
private struct ComposerHost: View {
    let model: MealMomentModel
    @Bindable var state: ComposerStandIn
    var body: some View {
        Color.black
            .sheet(isPresented: $state.open, onDismiss: { model.surfaceClosed() }) { Color.gray.onAppear { model.opened() } }
            .mealMoment(model)
    }
}

/// The recipe page: a full-screen cover with its own presenter.
private struct CoverHost: View {
    let model: MealMomentModel
    @State private var cover = true
    var body: some View {
        Color.black.fullScreenCover(isPresented: $cover) { Color.gray.mealMoment(model) }
    }
}
