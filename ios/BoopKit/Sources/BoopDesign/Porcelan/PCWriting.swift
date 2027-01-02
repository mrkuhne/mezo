import SwiftUI

/// Atlas is writing (`mezo-r36n9.634`): the one sign for every text the model has not finished yet. The mark draws
/// itself band by band, stands whole for a moment and leaves the way it came; under it lines write themselves where
/// the words will stand. `says` tells what is being written („Atlas írja az értékelésedet"), and is all VoiceOver reads.
///
/// `.block` stands in the place of paragraphs that are not there yet. `.line` is one row: beside words that stay
/// while newer ones are made, or where there is no room for lines (a bubble, a card's one sentence).
/// Still under Reduce Motion, in Low Power Mode and for stills (`-pcStill YES`): the whole mark and the full lines.
public struct PCWriting: View {
    public enum Shape: Sendable { case block, line }

    var says: String
    var shape: Shape
    var hue: PCHue?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var mark: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 12
    @ScaledMetric(relativeTo: .body) private var lineGap: CGFloat = 11

    /// `hue`: the page's own colour for the words; without it they are quiet ink.
    public init(_ says: String, shape: Shape = .block, hue: PCHue? = nil) {
        self.says = says; self.shape = shape; self.hue = hue
    }

    /// One turn: the mark is written, stands, and leaves.
    static let turn: Double = 3.4
    /// How much of the last line is written, the way a paragraph ends before the edge.
    static let lastLine: CGFloat = 0.58

    private var still: Bool {
        reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled || UserDefaults.standard.bool(forKey: "pcStill")
    }

    public var body: some View {
        let still = still   // read once a draw, not sixty times a second
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still)) { time in
            let at = still ? nil : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.turn) / Self.turn
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    PCWritingMark.drawn(at, size: mark)
                    Text(says).font(PCCalm.state).foregroundStyle(hue?.text ?? PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if shape == .block {
                    VStack(alignment: .leading, spacing: lineGap) {
                        ForEach(0..<3, id: \.self) { i in line(i, at) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(says)
    }

    private func line(_ i: Int, _ at: Double?) -> some View {
        let l = Self.linePlace(i, at)
        return Capsule().fill(PC.well)
            .frame(height: lineHeight)
            .scaleEffect(x: (i == 2 ? Self.lastLine : 1) * l.written, y: 1, anchor: .leading)
            .opacity(l.shown)
    }

    // MARK: - Where the turn stands (pure, tested)

    /// The mark's drawn part in bands (0 ... 5) at `at` of the turn (0 ..< 1); nil = standing still, the whole mark.
    static func markPlace(_ at: Double?) -> (tail: Double, lead: Double) {
        guard let at else { return (0, 5) }
        return (5 * ease(at, from: 0.60, to: 0.94), 5 * ease(at, from: 0.0, to: 0.44))
    }

    /// How much of line `i` (0 ... 2) is written and how strongly it shows at `at`; nil = standing still.
    static func linePlace(_ i: Int, _ at: Double?) -> (written: CGFloat, shown: Double) {
        guard let at else { return (1, 1) }
        let start = 0.06 + 0.17 * Double(i)
        return (CGFloat(ease(at, from: start, to: start + 0.26)), 1 - ease(at, from: 0.78, to: 0.94))
    }

    /// 0 before `from`, 1 after `to`, a soft start and arrival between them.
    static func ease(_ at: Double, from: Double, to: Double) -> Double {
        let x = min(1, max(0, (at - from) / (to - from)))
        return x * x * (3 - 2 * x)
    }
}

/// The mark of `PCWriting` alone, for a place that has its own words beside it (the chat's head and its waiting row).
/// Not writing, it is the plain mark. Still under Reduce Motion, in Low Power Mode and for stills.
public struct PCWritingMark: View {
    var size: CGFloat
    var writing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(size: CGFloat = 22, writing: Bool = true) { self.size = size; self.writing = writing }

    public var body: some View {
        let still = !writing || reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
            || UserDefaults.standard.bool(forKey: "pcStill")
        if still {
            PCAtlasMark(size: size)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { time in
                Self.drawn(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: PCWriting.turn) / PCWriting.turn,
                           size: size)
            }
            .accessibilityHidden(true)
        }
    }

    /// The mark at `at` of the turn; nil = the whole mark.
    static func drawn(_ at: Double?, size: CGFloat) -> some View {
        Canvas { ctx, canvas in
            let m = PCWriting.markPlace(at)
            PCAtlasMark.draw(&ctx, side: canvas.width, from: m.tail, to: m.lead)
        }
        .frame(width: size, height: size)
    }
}
