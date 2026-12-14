import SwiftUI

/// How a value stands against what it is compared with. Only the direction and the server's own words are shown —
/// the kit never computes a judgement.
struct MTDelta: Equatable {
    enum Way { case up, down, flat }
    let text: String
    var way: Way = .flat
    var ink: MTInk = .leaf

    var symbol: String? {
        switch way { case .up: "arrow.up.right"; case .down: "arrow.down.right"; case .flat: nil }
    }
}

/// **The price tag** — the reference's price block, turned into the way Menta shows any number: the value large in
/// ink, what it is compared with struck through beside it, and the difference as a chip. It answers „mennyi?” and
/// „mihez képest?” in one glance. `value == nil` means „nincs adat” (a dash) — never a zero.
struct MTPriceTag: View {
    let value: String?
    var unit: String? = nil
    /// The compared value (yesterday, the baseline, the plan), shown struck through.
    var was: String? = nil
    var delta: MTDelta? = nil
    var small: Bool = false
    var ink: Color = MT.ink

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MT.s2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value ?? "–").font(small ? MT.priceSmall : MT.price).foregroundStyle(value == nil ? MT.ink3 : ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let unit, value != nil {
                    Text(unit).font(small ? MT.label : MT.sub).foregroundStyle(MT.ink2)
                }
            }
            if let was {
                Text(was).font(small ? MT.caption : MT.body).foregroundStyle(MT.ink3).strikethrough(true, color: MT.ink3)
                    .lineLimit(1)
                    .accessibilityLabel("előtte \(was)")
            }
            if let delta { MTChip(text: delta.text, ink: delta.ink, symbol: delta.symbol) }
        }
        .animation(MTMotion.component, value: value)
        .accessibilityElement(children: .combine)
    }
}

/// A ring that fills: one value against its whole. Draws itself once when it appears, then follows the value.
/// `progress == nil` = no data: only the track. Values over 1 are drawn as a full ring (the text says the number).
struct MTRing<Center: View>: View {
    let progress: Double?
    var ink: MTInk = .leaf
    var width: CGFloat = 10
    @ViewBuilder var center: () -> Center

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        ZStack {
            Circle().stroke(MT.track, lineWidth: width)
            if let progress {
                Circle()
                    .trim(from: 0, to: drawn ? max(0.001, min(1, progress)) : 0.001)
                    .stroke(AngularGradient(colors: [ink.fill.opacity(0.75), ink.fill], center: .center,
                                            startAngle: .degrees(-90), endAngle: .degrees(270)),
                            style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(MTMotion.pick(MTMotion.draw, reduce: reduce), value: progress)
            }
            center()
        }
        .padding(width / 2)
        .onAppear {
            guard !drawn else { return }
            withAnimation(MTMotion.pick(MTMotion.draw, reduce: reduce).delay(0.12)) { drawn = true }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A capsule bar: label, value, and how full. For macros, budgets, muscle load.
struct MTBar: View {
    let label: String
    let value: String
    let fraction: Double?
    var ink: MTInk = .leaf
    /// A second line under the label (the target, the note).
    var line: String? = nil

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(MT.label).foregroundStyle(MT.ink2)
                Spacer(minLength: MT.s2)
                Text(value).font(MT.display(15, .semibold, relativeTo: .subheadline)).foregroundStyle(MT.ink)
                    .monospacedDigit().contentTransition(.numericText())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(MT.track)
                    if let fraction {
                        Capsule().fill(LinearGradient(colors: [ink.fill.opacity(0.78), ink.fill], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, geo.size.width * (drawn ? min(1, max(0, fraction)) : 0)))
                            .animation(MTMotion.pick(MTMotion.draw, reduce: reduce), value: fraction)
                    }
                }
            }
            .frame(height: 8)
            if let line { Text(line).font(MT.caption).foregroundStyle(MT.ink3) }
        }
        .onAppear {
            guard !drawn else { return }
            withAnimation(MTMotion.pick(MTMotion.draw, reduce: reduce).delay(0.1)) { drawn = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue([value, line].compactMap { $0 }.joined(separator: ", "))
    }
}

/// A small line with a soft floor under it: the shape of a trend, not a chart to read values from. Gaps (nil) stay
/// gaps. The last point carries a dot.
struct MTSpark: View {
    let values: [Double?]
    var ink: MTInk = .leaf
    var height: CGFloat = 44

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GeometryReader { geo in
            let points = Self.points(values, in: geo.size)
            ZStack {
                if points.count > 1 {
                    Self.area(points, height: geo.size.height)
                        .fill(LinearGradient(colors: [ink.fill.opacity(0.22), ink.fill.opacity(0)], startPoint: .top, endPoint: .bottom))
                        .opacity(drawn ? 1 : 0)
                    Self.line(points)
                        .trim(from: 0, to: drawn ? 1 : 0)
                        .stroke(ink.fill, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
                if let last = points.last {
                    Circle().fill(MT.milkSolid).frame(width: 10, height: 10)
                        .overlay { Circle().strokeBorder(ink.fill, lineWidth: 2.5) }
                        .position(last)
                        .opacity(drawn ? 1 : 0)
                }
            }
        }
        .frame(height: height)
        .onAppear {
            guard !drawn else { return }
            withAnimation(MTMotion.pick(MTMotion.draw, reduce: reduce).delay(0.15)) { drawn = true }
        }
        .accessibilityHidden(true)
    }

    private static func points(_ values: [Double?], in size: CGSize) -> [CGPoint] {
        let known = values.compactMap { $0 }
        guard let lo = known.min(), let hi = known.max(), values.count > 1 else { return [] }
        let span = max(hi - lo, 0.0001), inset: CGFloat = 6
        return values.enumerated().compactMap { i, v in
            guard let v else { return nil }
            let x = inset + (size.width - inset * 2) * CGFloat(i) / CGFloat(values.count - 1)
            let y = inset + (size.height - inset * 2) * (1 - CGFloat((v - lo) / span))
            return CGPoint(x: x, y: y)
        }
    }

    private static func line(_ p: [CGPoint]) -> Path {
        var path = Path()
        guard let first = p.first else { return path }
        path.move(to: first)
        for i in 1..<p.count {
            let a = p[i - 1], b = p[i], mid = (a.x + b.x) / 2
            path.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
        }
        return path
    }

    private static func area(_ p: [CGPoint], height: CGFloat) -> Path {
        var path = line(p)
        guard let first = p.first, let last = p.last else { return path }
        path.addLine(to: CGPoint(x: last.x, y: height))
        path.addLine(to: CGPoint(x: first.x, y: height))
        path.closeSubpath()
        return path
    }
}

/// A row of columns (a week, a fortnight): each one a capsule that grows from the floor, the picked one in full
/// colour. `fraction == nil` is a day without data (a short track only).
struct MTColumns: View {
    struct Column: Identifiable, Equatable {
        let id: String
        let label: String
        let fraction: Double?
        var on: Bool = false
        var ink: MTInk = .leaf
        /// Read by VoiceOver in place of the bar.
        var spoken: String? = nil
    }
    let columns: [Column]
    var height: CGFloat = 84
    var onPick: ((String) -> Void)? = nil

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(columns.enumerated()), id: \.element.id) { i, c in
                VStack(spacing: 6) {
                    ZStack(alignment: .bottom) {
                        Capsule().fill(MT.track).frame(height: height)
                        if let f = c.fraction {
                            Capsule().fill(c.on ? AnyShapeStyle(c.ink.fill) : AnyShapeStyle(c.ink.fill.opacity(0.38)))
                                .frame(height: max(8, height * (drawn ? min(1, max(0, f)) : 0)))
                                .animation(MTMotion.pick(MTMotion.draw, reduce: reduce).delay(Double(i) * 0.03), value: drawn)
                                .animation(MTMotion.component, value: c.on)
                        }
                    }
                    Text(c.label).font(MT.text(11, c.on ? .heavy : .semibold, relativeTo: .caption2))
                        .foregroundStyle(c.on ? MT.ink : MT.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
                .onTapGesture { if let onPick { MTHaptic.select(); onPick(c.id) } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c.spoken ?? c.label)
                .accessibilityAddTraits(onPick == nil ? [] : .isButton)
                .accessibilityAddTraits(c.on ? .isSelected : [])
            }
        }
        .onAppear { if !drawn { drawn = true } }
    }
}

/// **The ledger** — the reference's order summary: quiet rows, a rule, and one total that carries the weight.
/// For a day's energy balance, a week's volume, anything that adds up.
struct MTLedger: View {
    struct Row: Identifiable, Equatable {
        var id: String { label }
        let label: String
        let value: String
        var ink: MTInk? = nil
    }
    let rows: [Row]
    let total: Row

    var body: some View {
        VStack(spacing: MT.s3) {
            ForEach(rows) { r in
                HStack {
                    Text(r.label).font(MT.body).foregroundStyle(MT.ink2)
                    Spacer(minLength: MT.s2)
                    Text(r.value).font(MT.display(15, .semibold, relativeTo: .subheadline))
                        .foregroundStyle(r.ink?.text ?? MT.ink).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            MTRule()
            HStack(alignment: .firstTextBaseline) {
                Text(total.label).font(MT.sub).foregroundStyle(MT.ink)
                Spacer(minLength: MT.s2)
                Text(total.value).font(MT.display(24, .semibold, relativeTo: .title2))
                    .foregroundStyle(total.ink?.text ?? MT.ink).monospacedDigit()
                    .contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// **Atlas says** — the one shape in which the AI's own words appear outside the chat: the mark, an eyebrow that
/// names the kind of sentence, the sentence, and (optionally) the door to „miért?”. Nothing invented goes in here:
/// the text is the server's.
struct MTAtlasNote: View {
    var eyebrow: String = "ATLAS"
    let text: String
    var detail: String? = nil
    var moreTitle: String? = nil
    /// The symbol of the more button: a chat bubble when it opens the chat, a chevron when it opens a page.
    var moreSymbol: String = "bubble.left.fill"
    /// Show only this many lines until the text is tapped (nil = all). The screen reader always reads all of it.
    var collapsedLines: Int? = nil
    @State private var expanded = false
    var onMore: (() -> Void)? = nil
    /// `true` only in design previews of intelligence that the server does not send yet.
    var sample: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            HStack(spacing: MT.s2) {
                MTAtlasMark(size: 22)
                Text(eyebrow).font(MT.over).tracking(1.6).foregroundStyle(MT.leafText)
                if sample { MTChip(text: "például", ink: .sun) }
                Spacer(minLength: 0)
                // „Beszéljük meg” is a chat bubble, not a sentence (owner 2026-12-14: show, don't write)
                if let moreTitle, let onMore {
                    Button { MTHaptic.tick(); onMore() } label: {
                        Image(systemName: moreSymbol).font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(MT.leafText)
                            .frame(width: 38, height: 38)
                            .background(MT.leafSoft, in: .circle)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.circle)
                    }
                    .mtPressable()
                    .accessibilityLabel(moreTitle)
                }
            }
            Text(text).font(MT.display(18, .medium, relativeTo: .body)).foregroundStyle(MT.ink)
                .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                .lineLimit(expanded ? nil : collapsedLines)
                .contentShape(.rect)
                .onTapGesture { if collapsedLines != nil { withAnimation(MTMotion.component) { expanded.toggle() } } }
                .accessibilityAddTraits(collapsedLines == nil ? [] : .isButton)
                .accessibilityHint(collapsedLines == nil || expanded ? "" : "Kinyitja az egész üzenetet")
            if let detail {
                Text(detail).font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }
}
