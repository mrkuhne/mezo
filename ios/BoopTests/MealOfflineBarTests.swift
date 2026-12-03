import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

extension EtelPreviewDefaultsSuite {
    /// Decision #175 (mezo-r36n9.227): offline, nothing of the page shows through the meal page's bottom bar. Online the
    /// page still shows through, as before. Each render is compared with one of the same page scrolled elsewhere.
    @MainActor
    @Suite(.serialized)
    struct MealOfflineBarTests {
        @Test func testBottomBar_coversThePageOnlyOffline() async throws {
            let offline = try await renders(online: false)
            try #require(offline.differs(offline.above), "the page behind the bar must have moved, or this test proves nothing")
            #expect(!offline.differs(offline.bar), "offline, the page shows through the line or the buttons")

            let online = try await renders(online: true)
            #expect(online.differs(online.bar), "online, the page must still show through the bar")
        }

        private struct Renders {
            let a: CGImage, b: CGImage
            /// In pixels: from the offline line's top to the screen's bottom, and the same height well above the bar.
            let bar: CGRect, above: CGRect

            func differs(_ rect: CGRect) -> Bool {
                let x = Renders.bytes(a, rect), y = Renders.bytes(b, rect)
                return zip(x, y).contains { abs(Int($0) - Int($1)) > 2 }
            }

            private static func bytes(_ image: CGImage, _ rect: CGRect) -> [UInt8] {
                guard let part = image.cropping(to: rect) else { return [] }
                var out = [UInt8](repeating: 0, count: part.width * part.height * 4)
                out.withUnsafeMutableBytes { buffer in
                    let context = CGContext(data: buffer.baseAddress, width: part.width, height: part.height, bitsPerComponent: 8,
                                            bytesPerRow: part.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                    context?.draw(part, in: CGRect(x: 0, y: 0, width: part.width, height: part.height))
                }
                return out
            }
        }

        private func renders(online: Bool) async throws -> Renders {
            UserDefaults.standard.set("photo", forKey: "etelDay")
            defer { UserDefaults.standard.removeObject(forKey: "etelDay") }
            let client = makeClient(tokens: MemoryTokenStore("t"), transport: PreviewTransport())
            let store = EtelStore.isolated()
            await store.load(food: FoodClient(client: client), now: Date())
            let mealId = try #require(UUID(uuidString: "0e0e0e0e-0000-4000-8000-000000000002"))
            let meal = try #require(store.day?.meals.first { $0.id == mealId })
            let ritmus = RitmusEnvironment.preview(client: client)
            ritmus.online = online

            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            let root = UIHostingController(rootView: MealDetailPage(store: store, initial: meal, label: "Vacsora", onSaved: {},
                                                                    onDelete: { _, _ in }, onClose: {}).environment(ritmus))
            window.rootViewController = root
            window.makeKeyAndVisible()
            defer { window.isHidden = true }
            for _ in 0..<50 where pageScroll(in: root.view) == nil { try await Task.sleep(for: .milliseconds(100)) }
            let scroll = try #require(pageScroll(in: root.view))
            try await Task.sleep(for: .milliseconds(1000))

            let a = try await picture(of: window, scroll: scroll, y: 300)
            let b = try await picture(of: window, scroll: scroll, y: 420)
            try #require(abs(scroll.contentOffset.y - 420) < 1)

            // The bar ends 8 pt above the safe area: 50 pt buttons, 8 pt gap, then the line (at least 15 pt tall).
            let scale = window.screen.scale, size = window.bounds.size
            let top = size.height - window.safeAreaInsets.bottom - 8 - 50 - 8 - 15
            let bar = CGRect(x: 0, y: top * scale, width: size.width * scale, height: (size.height - top) * scale)
            return Renders(a: a, b: b, bar: bar, above: bar.offsetBy(dx: 0, dy: -(bar.height + 60 * scale)))
        }

        private func picture(of window: UIWindow, scroll: UIScrollView, y: CGFloat) async throws -> CGImage {
            scroll.setContentOffset(CGPoint(x: 0, y: y), animated: false)
            try await Task.sleep(for: .milliseconds(500))
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            return try #require(image.cgImage)
        }

        /// The page's own scroll view: the one that fills the screen.
        private func pageScroll(in view: UIView) -> UIScrollView? {
            if let scroll = view as? UIScrollView, scroll.bounds.height >= view.window?.bounds.height ?? .infinity { return scroll }
            return view.subviews.lazy.compactMap { pageScroll(in: $0) }.first
        }
    }
}
