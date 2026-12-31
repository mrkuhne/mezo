import Testing
import SwiftUI
import UIKit
import BoopDesign

/// Filling a ring must not paint its bands again on every frame: several rings at once stuttered (`mezo-r36n9.586`).
@MainActor @Suite(.serialized) struct PCWovenPaintTests {
    /// Line widths no other ring of the app has: the count is this test's own.
    private static let dialLine: CGFloat = 97 * 0.145
    private static let shareLine: CGFloat = 13.3
    private func lights(_ line: CGFloat) -> Int { PCWoven.glowPaintings[line] ?? 0 }

    /// Waits for the paintings themselves: on a busy machine a fixed pause ends before the first one.
    private func untilLit(_ count: Int, _ line: CGFloat) async throws {
        let end = ContinuousClock.now + .seconds(20)
        while lights(line) < count, ContinuousClock.now < end { try await Task.sleep(for: .milliseconds(50)) }
    }

    private struct Rings: View {
        let value: Double
        var body: some View {
            VStack {
                ForEach(0..<2, id: \.self) { _ in
                    HStack { ForEach([PCHue.recovery, .load, .food], id: \.strong) { PCDial(value: value, hue: $0, size: 97) } }
                }
            }
        }
    }

    @Test func fillingPaintsTheBandsOnce() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        PCWoven.glowPaintings = [:]
        let host = UIHostingController(rootView: Rings(value: 10))
        window.rootViewController = host
        window.windowLevel = .alert + 1
        window.isHidden = false
        defer { window.isHidden = true }
        try await untilLit(6, Self.dialLine)
        try await Task.sleep(for: .seconds(2.5))
        PCWoven.paintings = [:]
        PCWoven.glowPaintings = [:]
        host.rootView = Rings(value: 90)
        try await untilLit(6, Self.dialLine)
        try await Task.sleep(for: .seconds(1.5))
        let bands = PCWoven.paintings[Self.dialLine] ?? 0
        #expect(bands <= 6, "six rings, painted \(bands) times")
        // the old light may be painted once more as it fades out
        #expect((6...12).contains(lights(Self.dialLine)), "six lights, painted \(lights(Self.dialLine)) times")
    }

    private struct Shares: View {
        let first: Double
        var body: some View {
            PCShareRing(first: first, second: 0.3, colors: [.red, .blue, .green], line: PCWovenPaintTests.shareLine)
                .frame(width: 120, height: 120).animation(.linear(duration: 0.5), value: first)
        }
    }

    /// The cuts glide, the light around them is painted for where they end up.
    @Test func glidingSharesPaintTheLightOnce() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        PCWoven.glowPaintings = [:]
        let host = UIHostingController(rootView: Shares(first: 0.2))
        window.rootViewController = host
        window.windowLevel = .alert + 1
        window.isHidden = false
        defer { window.isHidden = true }
        try await untilLit(1, Self.shareLine)
        try await Task.sleep(for: .seconds(1))
        PCWoven.glowPaintings = [:]
        host.rootView = Shares(first: 0.5)
        try await untilLit(1, Self.shareLine)
        try await Task.sleep(for: .seconds(1))
        #expect((1...2).contains(lights(Self.shareLine)), "one light, painted \(lights(Self.shareLine)) times")
    }
}
