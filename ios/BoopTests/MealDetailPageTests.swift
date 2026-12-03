import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

extension EtelPreviewDefaultsSuite {
    /// mezo-r36n9.227: the meal page's drawers (a dimension, the blood-sugar response) are sheets of their own over the
    /// meal's full-screen page. Closing one leaves the meal open.
    @MainActor
    @Suite(.serialized)
    struct MealDetailPageTests {
        @MainActor final class Cover: ObservableObject { @Published var open = true }

        struct Host: View {
            @ObservedObject var cover: Cover
            let meal: BoopCore.Meal
            let store: EtelStore
            var body: some View {
                Color.black.fullScreenCover(isPresented: $cover.open) {
                    MealDetailPage(store: store, initial: meal, label: "Vacsora", onSaved: {}, onDelete: { _, _ in },
                                   onClose: { cover.open = false })
                }
            }
        }

        private func wait(_ condition: () -> Bool) async {
            for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
        }

        @Test func testDimensionDrawer_closesWithoutClosingTheMeal() async throws {
            try await expectDrawerClosesAlone("context")
        }

        @Test func testGlucoseDrawer_closesWithoutClosingTheMeal() async throws {
            try await expectDrawerClosesAlone("glucose")
        }

        /// Opens the drawer `mealDim` names, dismisses it, and checks that only the drawer went.
        private func expectDrawerClosesAlone(_ drawerId: String) async throws {
            UserDefaults.standard.set("photo", forKey: "etelDay")
            UserDefaults.standard.set(drawerId, forKey: "mealDim")
            defer { for key in ["etelDay", "mealDim"] { UserDefaults.standard.removeObject(forKey: key) } }
            let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: PreviewTransport()))
            let store = EtelStore.isolated()
            await store.load(food: food, now: Date())
            let mealId = try #require(UUID(uuidString: "0e0e0e0e-0000-4000-8000-000000000002"))
            let meal = try #require(store.day?.meals.first { $0.id == mealId })

            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            let cover = Cover()
            let root = UIHostingController(rootView: Host(cover: cover, meal: meal, store: store))
            window.rootViewController = root
            window.makeKeyAndVisible()
            defer { window.isHidden = true }

            await wait { root.presentedViewController != nil }
            let page = try #require(root.presentedViewController)
            #expect(page.modalPresentationStyle == .fullScreen || page.modalPresentationStyle == .overFullScreen)
            await wait { page.presentedViewController?.isBeingPresented == false }
            let drawer = try #require(page.presentedViewController, "the drawer must be a presentation of its own")
            #expect(drawer.sheetPresentationController != nil)

            await withCheckedContinuation { done in drawer.dismiss(animated: false) { done.resume() } }
            await wait { page.presentedViewController == nil }
            #expect(page.presentedViewController == nil)
            #expect(cover.open && root.presentedViewController === page)
        }
    }
}
