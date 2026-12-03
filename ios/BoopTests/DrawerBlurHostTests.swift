import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

extension EtelPreviewDefaultsSuite {
    /// mezo-r36n9.245: closing a drawer took the page's scroll view out of the blur's container and put it into another.
    /// When that happened during a drag, UIKit gave the scroll view a 62 pt top inset that SwiftUI's layout never followed,
    /// so a tap low in a tile opened the tile below. The scroll view must keep the same containers while the blur goes.
    /// The drag and the tap themselves need real touches: those were checked in the simulator.
    @MainActor
    @Suite(.serialized)
    struct DrawerBlurHostTests {
        private func wait(_ condition: () -> Bool) async {
            for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
        }

        @Test func testMealPage_scrollViewKeepsItsContainersWhenTheDrawerCloses() async throws {
            UserDefaults.standard.set("photo", forKey: "etelDay")
            UserDefaults.standard.set("context", forKey: "mealDim")
            defer { for key in ["etelDay", "mealDim"] { UserDefaults.standard.removeObject(forKey: key) } }
            let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: PreviewTransport()))
            let store = EtelStore.isolated()
            await store.load(food: food, now: Date())
            let mealId = try #require(UUID(uuidString: "0e0e0e0e-0000-4000-8000-000000000002"))
            let meal = try #require(store.day?.meals.first { $0.id == mealId })
            try await expectContainersKept(MealDetailPageTests.Host(cover: .init(), meal: meal, store: store))
        }

        @Test func testRecipePage_scrollViewKeepsItsContainersWhenTheDrawerCloses() async throws {
            UserDefaults.standard.set("who", forKey: "receptDim")
            defer { UserDefaults.standard.removeObject(forKey: "receptDim") }
            let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: PreviewTransport()))
            let store = EtelStore.isolated()
            await store.loadRecipes(food: food)
            let recipeId = try #require(UUID(uuidString: "7d2a0c74-3e5f-4a2a-9c74-9f1f6e3c2d03"))
            try await expectContainersKept(RecipeDetailPageTests.Host(cover: .init(), recipeId: recipeId, store: store))
        }

        /// The host's page opens its drawer by itself; this closes it and compares what holds the page's scroll view.
        private func expectContainersKept(_ host: some View) async throws {
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            let root = UIHostingController(rootView: host)
            window.rootViewController = root
            window.makeKeyAndVisible()
            defer { window.isHidden = true }

            await wait { root.presentedViewController?.presentedViewController?.isBeingPresented == false }
            let page = try #require(root.presentedViewController)
            let drawer = try #require(page.presentedViewController)
            let scroll = try #require(pageScroll(in: page.view))
            await wait { isBlurred(scroll) }
            try #require(isBlurred(scroll), "the page must be blurred behind its drawer, or this test proves nothing")
            let open = containers(of: scroll)

            await withCheckedContinuation { done in drawer.dismiss(animated: true) { done.resume() } }
            await wait { !isBlurred(scroll) }
            try #require(!isBlurred(scroll), "the blur must be gone once the drawer is closed")
            #expect(pageScroll(in: page.view) === scroll)
            #expect(containers(of: scroll).map(ObjectIdentifier.init) == open.map(ObjectIdentifier.init))
        }

        private func containers(of view: UIView) -> [UIView] {
            Array(sequence(first: view, next: { $0.superview }).dropFirst())
        }

        private func isBlurred(_ view: UIView) -> Bool {
            containers(of: view).contains { !($0.layer.filters ?? []).isEmpty }
        }

        /// The page's own scroll view: the one that fills the screen.
        private func pageScroll(in view: UIView) -> UIScrollView? {
            if let scroll = view as? UIScrollView, scroll.bounds.height >= view.window?.bounds.height ?? .infinity { return scroll }
            return view.subviews.lazy.compactMap { pageScroll(in: $0) }.first
        }
    }
}
