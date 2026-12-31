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

    /// Is the ring uncovered at this fraction of the turn?
    private func open(_ at: Double, shown: Double, part: PCWovenReach.Part = .bands) -> Bool {
        let a = at * 2 * .pi - .pi / 2, r = 43.0
        return PCWovenReach(shown: shown, line: 14, part: part).path(in: CGRect(x: 0, y: 0, width: 100, height: 100))
            .contains(CGPoint(x: 50 + cos(a) * r, y: 50 + sin(a) * r))
    }

    /// Three of five done = three whole bands uncovered, not a fourth begun.
    @Test func aCountUncoversWholeBands() {
        for of in 1...10 {
            for n in 0...of {
                for i in 0..<of {
                    #expect(open((Double(i) + 0.5) / Double(of), shown: Double(n) / Double(of)) == (i < n), "\(n)/\(of), band \(i)")
                }
            }
        }
    }

    @Test func aShareEndsWhereItIs() {
        #expect(open(0.49, shown: 0.5))
        #expect(!open(0.56, shown: 0.5))
        #expect(!open(0.01, shown: 0))
        #expect(!open(0, shown: 0, part: .tail))
        #expect(open(0, shown: 0.02, part: .tail))
    }

    /// Only a full measure lays the last head over the first band.
    @Test func onlyAFullRingCloses() {
        #expect(open(0.02, shown: 1, part: .seam))
        #expect(!open(0.02, shown: 0.99, part: .seam))
        #expect(open(0.98, shown: 1.02))
    }

    /// 99 % never looks full: its two round ends (a line's width together) leave a sliver of the groove.
    @Test(arguments: [(8.0, 16.0), (11.0, 34.0), (16.0, 52.0)])
    func anUnfinishedRingStaysOpen(_ line: Double, _ radius: Double) {
        let open = (1 - PCWoven.mostOpen(line: line, radius: radius)) * 2 * .pi * radius
        #expect(open > line)
        #expect(open < line * 1.5)
        #expect(PCWoven.mostOpen(line: line, radius: 0) == 1)
    }

    /// Only the filled part gives off light, each stretch in its own band's colour.
    @MainActor @Test func theLightEndsWithTheValue() {
        let b = PCWoven.bands(5, colors: two)
        #expect(PCWovenGlow.lit(b, shown: 0).isEmpty)
        let half = PCWovenGlow.lit(b, shown: 0.5)
        #expect(half.map(\.to) == [0.2, 0.4, 0.5])
        #expect(half.map(\.color) == [.red, .blue, .red])
        #expect(PCWovenGlow.lit(b, shown: 1) == b)
        #expect(PCWovenGlow.lit(b, shown: 0.9995).last?.to == 1)
    }

    @Test func theMacroCutsGlide() {
        var ring = PCShareBands(first: 0.2, second: 0.3, colors: [.red, .blue, .green], line: 10)
        ring.animatableData = AnimatablePair(0.4, 0.1)
        #expect(ring.first == 0.4)
        #expect(ring.second == 0.1)
    }

    /// One hue steps from light to dark, band by band, so the bands part (owner, 2026-12-28).
    @Test(arguments: [PCHue.recovery, .load, .food, .sky, .lavender])
    func everyBandIsDarkerThanTheOneBefore(_ hue: PCHue) {
        var dark = EnvironmentValues()
        dark.colorScheme = .dark
        func light(_ c: Color) -> Double {
            let r = c.resolve(in: dark)
            return 0.2126 * Double(r.linearRed) + 0.7152 * Double(r.linearGreen) + 0.0722 * Double(r.linearBlue)
        }
        for n in 1...PCWoven.mostCounted {
            let l = PCWoven.tones(hue, n).map(light)
            #expect(l.count == n)
            // neighbours of the mark's cut are clearly apart; ten thin ones still step the same way
            for (a, b) in zip(l, l.dropFirst()) { #expect((a + 0.05) / (b + 0.05) > (n <= 5 ? 1.25 : 1.1), "\(n) bands") }
            // the darkest still stands out of the dark card
            #expect(((l.last ?? 0) + 0.05) / (light(PC.tile) + 0.05) > 2.5, "\(n) bands")
        }
        #expect(PCWoven.share(hue).map(\.color) == PCWoven.tones(hue, 5))
    }
}
