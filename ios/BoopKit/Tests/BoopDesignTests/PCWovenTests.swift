import Testing
import SwiftUI
@testable import BoopDesign

/// The woven ring's arithmetic (mezo-r36n9.565): how many bands a measure has and how far they are filled.
struct PCWovenTests {
    private let two = [Color.red, Color.blue]

    @Test func aFewThingsGetABandEach() {
        for n in 1...10 { #expect(PCWoven.count(parts: n) == n) }
    }

    /// A share has no parts; nothing to count and too many to tell apart are cut like the mark.
    @Test(arguments: [nil, 0, -1, 11, 40] as [Int?])
    func otherwiseTheMarksFive(_ parts: Int?) {
        #expect(PCWoven.count(parts: parts) == 5)
    }

    @Test func bandsCoverTheTurnWithoutAGap() {
        let b = PCWoven.bands(7, colors: two)
        #expect(b.count == 7)
        #expect(b.first?.from == 0)
        #expect(b.last?.to == 1)
        for (a, c) in zip(b, b.dropFirst()) { #expect(a.to == c.from) }
        #expect(b.map(\.color) == [.red, .blue, .red, .blue, .red, .blue, .red])
    }

    /// Three of five done = three whole bands, not a fourth begun.
    @Test func aCountFillsWholeBands() {
        for of in 1...10 {
            for n in 0...of {
                let r = PCWoven.reached(PCWoven.bands(of, colors: two), Double(n) / Double(of))
                #expect(r.count == n, "\(n)/\(of)")
                if n > 0 { #expect(abs((r.last?.to ?? 0) - Double(n) / Double(of)) < 0.0001) }
            }
        }
    }

    @Test func aShareEndsInsideItsBand() {
        let r = PCWoven.reached(PCWoven.bands(5, colors: two), 0.5)
        #expect(r.count == 3)
        #expect(r.last?.from == 0.4)
        #expect(r.last?.to == 0.5)
    }

    @Test func anEmptyShareDrawsNothing() {
        let shares = [PCWovenBand(from: 0, to: 0.6, color: .red), PCWovenBand(from: 0.6, to: 0.6, color: .blue), PCWovenBand(from: 0.6, to: 1, color: .green)]
        #expect(PCWoven.reached(shares, 1).map(\.color) == [.red, .green])
        #expect(PCWoven.reached(PCWoven.bands(5, colors: two), 0).isEmpty)
    }

    /// 99 % never looks full: its two round ends (a line's width together) leave a sliver of the groove.
    @Test(arguments: [(8.0, 16.0), (11.0, 34.0), (16.0, 52.0)])
    func anUnfinishedRingStaysOpen(_ line: Double, _ radius: Double) {
        let open = (1 - PCWoven.mostOpen(line: line, radius: radius)) * 2 * .pi * radius
        #expect(open > line)
        #expect(open < line * 1.5)
        #expect(PCWoven.mostOpen(line: line, radius: 0) == 1)
    }

    @Test func theMacroCutsGlide() {
        var ring = PCShareRing(first: 0.2, second: 0.3, colors: [.red, .blue, .green], line: 10)
        ring.animatableData = AnimatablePair(0.4, 0.1)
        #expect(ring.first == 0.4)
        #expect(ring.second == 0.1)
    }
}
