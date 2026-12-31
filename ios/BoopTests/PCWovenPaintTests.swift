import Testing
import SwiftUI
import UIKit
import BoopDesign

/// Filling a ring must not paint its bands again on every frame: several rings at once stuttered (`mezo-r36n9.586`).
@MainActor @Suite(.serialized) struct PCWovenPaintTests {
    private struct Rings: View {
        let value: Double
        var body: some View {
            VStack {
                ForEach(0..<2, id: \.self) { _ in
                    HStack { ForEach([PCHue.recovery, .load, .food], id: \.strong) { PCDial(value: value, hue: $0, size: 100) } }
                }
            }
        }
    }

    @Test func fillingPaintsTheBandsOnce() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: Rings(value: 10))
        window.rootViewController = host
        window.windowLevel = .alert + 1
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(2.5))
        PCWoven.paintings = 0
        PCWoven.glowPaintings = 0
        host.rootView = Rings(value: 90)
        try await Task.sleep(for: .seconds(1.5))
        #expect(PCWoven.paintings <= 6, "six rings, painted \(PCWoven.paintings) times")
        // the old light may be painted once more as it fades out
        #expect((6...12).contains(PCWoven.glowPaintings), "six lights, painted \(PCWoven.glowPaintings) times")
    }

    private struct Shares: View {
        let first: Double
        var body: some View {
            PCShareRing(first: first, second: 0.3, colors: [.red, .blue, .green], line: 13)
                .frame(width: 120, height: 120).animation(.linear(duration: 0.5), value: first)
        }
    }

    /// The cuts glide, the light around them is painted for where they end up.
    @Test func glidingSharesPaintTheLightOnce() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: Shares(first: 0.2))
        window.rootViewController = host
        window.windowLevel = .alert + 1
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(1))
        PCWoven.glowPaintings = 0
        host.rootView = Shares(first: 0.5)
        try await Task.sleep(for: .seconds(1))
        #expect((1...2).contains(PCWoven.glowPaintings), "one light, painted \(PCWoven.glowPaintings) times")
    }
}
