import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

extension EtelPreviewDefaultsSuite {
    /// mezo-r36n9.226: a dimension of Boop's evaluation was only drawn over the recipe's drawer, so dragging it down closed
    /// the recipe. It must be a drawer of its own over the recipe's full-screen page: closing it leaves the recipe open.
    @MainActor
    @Suite(.serialized)
    struct RecipeDetailPageTests {
        @MainActor final class Cover: ObservableObject { @Published var open = true }

        struct Host: View {
            @ObservedObject var cover: Cover
            let recipeId: UUID
            let store: EtelStore
            var body: some View {
                Color.black.fullScreenCover(isPresented: $cover.open) {
                    RecipeDetailPage(recipeId: recipeId, store: store, onLogged: {}, onClose: { cover.open = false })
                }
            }
        }

        private func wait(_ condition: () -> Bool) async {
            for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
        }

        @Test func testDimensionDrawer_closesWithoutClosingTheRecipe() async throws {
            let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: PreviewTransport()))
            let store = EtelStore.isolated()
            await store.loadRecipes(food: food)
            let recipeId = try #require(UUID(uuidString: "7d2a0c74-3e5f-4a2a-9c74-9f1f6e3c2d03"))
            try #require(store.recipes.contains { $0.id == recipeId })
            UserDefaults.standard.set("who", forKey: "receptDim")   // opens that dimension once the evaluation is in
            defer { UserDefaults.standard.removeObject(forKey: "receptDim") }

            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            let cover = Cover()
            let root = UIHostingController(rootView: Host(cover: cover, recipeId: recipeId, store: store))
            window.rootViewController = root
            window.makeKeyAndVisible()
            defer { window.isHidden = true }

            await wait { root.presentedViewController != nil }
            let page = try #require(root.presentedViewController)
            #expect(page.modalPresentationStyle == .fullScreen || page.modalPresentationStyle == .overFullScreen)   // a page, not a drawer
            await wait { page.presentedViewController?.isBeingPresented == false }
            let drawer = try #require(page.presentedViewController, "the dimension must be a presentation of its own")
            #expect(drawer.sheetPresentationController != nil)

            await withCheckedContinuation { done in drawer.dismiss(animated: false) { done.resume() } }
            await wait { page.presentedViewController == nil }
            #expect(page.presentedViewController == nil)
            #expect(cover.open && root.presentedViewController === page)
        }
    }
}
