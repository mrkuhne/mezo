import SwiftUI

// **Show, don't write** (owner, 2026-12-14): on the five main pages a value and its direction are said by a gauge,
// a bar, a colour or an arrow — not by a sentence. Obvious actions are icons (a check instead of „Mentés”). Every
// piece here takes the words it replaces as its accessibility text, so the screen reader still hears them.

/// **The band gauge** — a value on its scale, with the usual (or target) zone marked on the track. The fill's colour
/// says where the value stands: under the zone sky, inside it leaf, over it peach. `value == nil` = only the track.
struct MTGauge: View {
    let value: Double?
    var scale: ClosedRange<Double> = 0...100
    /// The usual or target zone, in scale units; nil = no zone (the fill alone).
    var band: ClosedRange<Double>? = nil
    /// A fixed colour; nil = from the value's position against the band.
    var ink: MTInk? = nil
    /// What the removed words said („Mai cél 20–40 %, a sávban”).
    let a11y: String
    var height: CGFloat = 8

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private func frac(_ v: Double) -> CGFloat {
        let span = scale.upperBound - scale.lowerBound
        return span <= 0 ? 0 : CGFloat(min(1, max(0, (v - scale.lowerBound) / span)))
    }

    /// Where the value stands against the zone, for the colour.
    static func ink(for value: Double?, band: ClosedRange<Double>?) -> MTInk {
        guard let value, let band else { return .leaf }
        if value < band.lowerBound { return .sky }
        if value > band.upperBound { return .peach }
        return .leaf
    }

    var body: some View {
        let tone = ink ?? Self.ink(for: value, band: band)
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(MT.track)
                if let band {
                    // the zone on the track: a soft strip, visible where the fill has not reached
                    Capsule().fill(MT.leafSoft)
                        .frame(width: max(height, w * (frac(band.upperBound) - frac(band.lowerBound))))
                        .offset(x: w * frac(band.lowerBound))
                }
                if let value {
                    Capsule().fill(LinearGradient(colors: [tone.fill.opacity(0.78), tone.fill], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(height, w * (drawn ? frac(value) : 0)))
                        .animation(MTMotion.pick(MTMotion.draw, reduce: reduce), value: value)
                }
                if let band {
                    // the zone's two edges stand out of the track, so the zone reads even under the fill
                    ForEach([band.lowerBound, band.upperBound], id: \.self) { edge in
                        Capsule().fill(MT.ink2.opacity(0.55))
                            .frame(width: 2, height: height + 8)
                            .offset(x: w * frac(edge) - 1)
                    }
                }
            }
            .frame(height: height)
            .frame(maxHeight: .infinity, alignment: .center)
        }
        .frame(height: height + 8)
        .onAppear {
            guard !drawn else { return }
            withAnimation(MTMotion.pick(MTMotion.draw, reduce: reduce).delay(0.1)) { drawn = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }
}

/// **Two shares of one whole** in one bar (gym and sport, carbs and fat …). The legend is said once by the page,
/// not under every bar.
struct MTSplitBar: View {
    struct Part: Identifiable { let id = UUID(); let fraction: Double; let ink: MTInk }
    let parts: [Part]
    let a11y: String
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(parts) { p in
                    if p.fraction > 0 {
                        Capsule().fill(p.ink.fill).frame(width: max(height, (geo.size.width - 2) * CGFloat(min(1, max(0, p.fraction)))))
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: height)
        .background(Capsule().fill(MT.track))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }
}

/// **The icon pill** — an action whose meaning is obvious from its symbol (check, pencil, plus, calendar, play): the
/// pill's fills without the words. 54 pt, the screen reader reads `label`.
struct MTIconPill: View {
    enum Kind { case primary, soft, quiet }
    let symbol: String
    let label: String
    var kind: Kind = .soft
    var busy: Bool = false
    let action: () -> Void

    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            ZStack {
                switch kind {
                case .primary:
                    Circle().fill(LinearGradient(colors: [MT.leafHi, MT.leaf], startPoint: .top, endPoint: .bottom))
                        .shadow(color: MT.leaf.opacity(0.30), radius: 12, y: 6)
                case .soft: Circle().fill(MT.leafSoft)
                case .quiet: Circle().fill(MT.milkStrong).overlay { Circle().strokeBorder(MT.hairline, lineWidth: 1) }
                }
                if busy {
                    ProgressView().tint(kind == .primary ? MT.onLeaf : MT.leafText)
                } else {
                    Image(systemName: symbol).font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(kind == .primary ? MT.onLeaf : MT.leafText)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .frame(width: 54, height: 54)
            .contentShape(.circle)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(MTPressStyle(dip: 0.92))
        .disabled(busy)
        .accessibilityLabel(label)
    }
}

/// **A state as a mark** — done, waiting, missed, over the line: a small symbol in its tone's soft circle instead of
/// the word („kimaradt”, „Kész”, „tervben”).
struct MTStateMark: View {
    enum State {
        case done, waiting, missed, warn, none
        var symbol: String {
            switch self { case .done: "checkmark"; case .waiting: "clock"; case .missed: "xmark"; case .warn: "exclamationmark"; case .none: "minus" }
        }
        var ink: MTInk {
            switch self { case .done: .leaf; case .waiting: .sky; case .missed: .berry; case .warn: .peach; case .none: .neutral }
        }
    }
    let state: State
    let label: String
    var size: CGFloat = 26

    var body: some View {
        Image(systemName: state.symbol).font(.system(size: size * 0.46, weight: .bold))
            .foregroundStyle(state.ink.text)
            .frame(width: size, height: size)
            .background(state.ink.soft, in: .circle)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }
}
