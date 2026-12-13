import SwiftUI

// The dial ring (owner decision 2026-12-07, mezo-r36n9.288.8): every score ring of the dark kit is this — a knurled
// bezel, 64 tick marks on a 270° arc from the lower left, the lit ticks running light → strong with a soft glow,
// the number and one word in the middle, the scale's ends at the bottom. Colour comes from the hue; the build is
// the same everywhere. An optional band (S4) lights a thin arc on the outer edge — the healthy range — with a tick
// at the value.

public enum VKDialState: Equatable, Sendable {
    case normal
    /// The score exists but is not open yet (e.g. Kaja under 40 % of the day's kcal).
    case locked
    /// Still learning the baseline: `done` of `of` days collected.
    case learning(done: Int, of: Int)
    case nodata
}

/// Lit ticks for a value on a scale of `max` — rounded, clamped to 0…ticks; nil or a non-positive max lights none.
public func vkDialLitTicks(value: Double?, max: Double, ticks: Int) -> Int {
    guard let value, max > 0, ticks > 0 else { return 0 }
    let share = Swift.max(0, Swift.min(1, value / max))
    return Int((share * Double(ticks)).rounded())
}

/// The tick indices a band covers (clamped to the scale).
public func vkDialTickRange(band: ClosedRange<Double>, max: Double, ticks: Int) -> ClosedRange<Int> {
    func index(_ v: Double) -> Int {
        let share = Swift.max(0, Swift.min(1, v / Swift.max(max, 0.0001)))
        return Int((share * Double(ticks - 1)).rounded())
    }
    return index(band.lowerBound)...index(band.upperBound)
}

/// The raised plate under the dial (§13.4, both looks): a white disc lifted by a wide lavender shadow and a
/// bright top-left edge, the face set into it — the Bevel-like embossed gauge.
struct VKDialPlate: View {
    let size: CGFloat
    var dark = false
    var body: some View {
        let top = dark ? Color(red: 0.23, green: 0.235, blue: 0.26) : .white
        let bottom = dark ? Color(red: 0.135, green: 0.14, blue: 0.155) : Color(red: 0.95, green: 0.95, blue: 0.97)
        Circle().fill(LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Circle().strokeBorder(LinearGradient(colors: dark ? [.white.opacity(0.28), .black.opacity(0.4)]
                                                                  : [.white, Color(red: 0.30, green: 0.28, blue: 0.45).opacity(0.10)],
                                                          startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
            .shadow(color: dark ? .black.opacity(0.6) : Color(red: 0.36, green: 0.33, blue: 0.55).opacity(0.22),
                    radius: size * 0.11, x: 0, y: size * 0.06)
            .shadow(color: dark ? .white.opacity(0.05) : .white, radius: size * 0.05, x: -size * 0.03, y: -size * 0.03)
            .accessibilityHidden(true)
    }
}

/// A soft glossy swoosh across the dial's face (§13).
struct VKDialGloss: View {
    let size: CGFloat
    var dark = false
    var body: some View {
        let peak = dark ? 0.13 : 0.95
        Ellipse()
            .fill(LinearGradient(colors: [.white.opacity(0.0), .white.opacity(peak), .white.opacity(0.0)], startPoint: .leading, endPoint: .trailing))
            .frame(width: size * 0.95, height: size * 0.26)
            .rotationEffect(.degrees(-18))
            .offset(y: size * 0.02)
            .blur(radius: size * 0.02)
            .mask(Circle().frame(width: size * 1.68 / 2, height: size * 1.68 / 2))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

public struct VKDialRing: View {
    let value: Double?
    let max: Double
    let word: String?
    let hue: VKHue
    let band: ClosedRange<Double>?
    let state: VKDialState
    let size: CGFloat
    let endLabels: Bool
    let valueText: String?
    let accessibilityName: String
    /// The value is past the scale's top (Terhelés over 100 %): a bright marker past the arc's end (S7, `.288.15`).
    let over: Bool
    /// The dial is an answer being dragged (the check-in): after the first fill-in, changes follow the finger with a
    /// quick spring instead of the 1 s score fill (`mezo-r36n9.365`).
    let followsTouch: Bool

    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    static let ticks = 64
    static let start = 135.0
    static let sweep = 270.0

    public init(value: Double?, max: Double = 100, word: String?, hue: VKHue, band: ClosedRange<Double>? = nil,
                state: VKDialState = .normal, size: CGFloat, endLabels: Bool = true, valueText: String? = nil,
                accessibilityName: String = "Pontszám", over: Bool = false, followsTouch: Bool = false) {
        self.value = value
        self.max = max
        self.word = word
        self.hue = hue
        self.band = band
        self.state = state
        self.size = size
        self.endLabels = endLabels
        self.valueText = valueText
        self.accessibilityName = accessibilityName
        self.over = over
        self.followsTouch = followsTouch
    }

    private var target: Double { state == .normal ? (value ?? 0) : 0 }

    public var body: some View {
        if TSLook.on { tarn } else { dial }
    }

    /// A stable small number from the name (never `hashValue`, which changes per launch).
    private var tarnSeed: Double {
        Double(accessibilityName.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 }) / 100
    }

    /// Tengerszem: the tarn gauge, the same centre, frame and accessibility label.
    private var tarn: some View {
        let share: Double? = state == .normal ? value.map { Swift.max(0, Swift.min(1, $0 / Swift.max(max, 0.0001))) } : nil
        return ZStack {
            TSDepthGauge(value: share, tint: hue.strong, seed: tarnSeed, size: size, quick: followsTouch) { centre }
            if let band {
                // the healthy range: a soft ring of mist at the band's middle inset
                let lo = Swift.max(0, Swift.min(1, band.lowerBound / Swift.max(max, 0.0001)))
                let hi = Swift.max(0, Swift.min(1, band.upperBound / Swift.max(max, 0.0001)))
                let mid = CGFloat(1 - (lo + hi) / 2)
                TSContour(inset: mid, seed: tarnSeed)
                    .stroke(hue.strong.opacity(0.16), lineWidth: Swift.max(3, size * Double(hi - lo) * 0.5))
                    .accessibilityHidden(true)
            }
            if over && state == .normal && value != nil {
                // past the top: one thin ring just outside the shore
                Circle().stroke(hue.strong, lineWidth: 1.5).frame(width: size + 6, height: size + 6)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size, height: size)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var dial: some View {
        ZStack {
            VKDialPlate(size: size, dark: scheme == .dark)
            Circle().fill(RadialGradient(colors: [Color.vk(.white.opacity(0.10), light: .white), Color.vk(.white.opacity(0.03), light: .white.opacity(0.75))],
                                         center: .init(x: 0.4, y: 0.3), startRadius: 4, endRadius: size * 0.7))
            Circle().strokeBorder(LinearGradient(colors: [Color.vk(.white.opacity(0.22), light: .white), Color.vk(.white.opacity(0.04), light: .black.opacity(0.08))],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
            VKDialTicks(shown: shown, max: max, hue: hue, band: band, lit: state == .normal,
                        over: over && state == .normal && value != nil)
            VKDialGloss(size: size, dark: scheme == .dark)
            centre
            if endLabels {
                Text("0").font(.system(size: Swift.max(9, size * 0.06))).foregroundStyle(VK.ink3)
                    .offset(x: -size * 0.22, y: size * 0.30)
                Text(VKDialRing.format(max)).font(.system(size: Swift.max(9, size * 0.06))).foregroundStyle(VK.ink3)
                    .offset(x: size * 0.23, y: size * 0.30)
            }
        }
        .frame(width: size, height: size)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear { animate(to: target) }
        .onChange(of: target) { _, new in animate(to: new, quick: followsTouch) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder private var centre: some View {
        switch state {
        case .locked:
            VStack(spacing: 4) {
                Image(systemName: "lock.fill").font(.system(size: size * 0.16, weight: .semibold)).foregroundStyle(VK.ink)
                Text("zárva").font(.system(size: Swift.max(10, size * 0.075), weight: .medium)).foregroundStyle(VK.ink3)
            }
        case .learning(let done, let of):
            VStack(spacing: 2) {
                Text("\(done)/\(of)").font(.system(size: size * 0.18, weight: .light)).monospacedDigit()
                    .foregroundStyle(VK.ink)
                Text("Tanulom").font(.system(size: Swift.max(10, size * 0.075), weight: .medium)).foregroundStyle(hue.text)
            }
        case .nodata:
            Text("–").font(.system(size: size * 0.24, weight: .light)).foregroundStyle(VK.ink3)
        case .normal:
            if let value {
                VStack(spacing: 0) {
                    Text(valueText ?? VKDialRing.format(value)).font(.system(size: size * 0.27, weight: .light))
                        .monospacedDigit().foregroundStyle(VK.ink).minimumScaleFactor(0.6).lineLimit(1)
                    if let word {
                        Text(word).font(.system(size: Swift.max(10, size * 0.08), weight: .medium))
                            .foregroundStyle(hue.text).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .padding(.horizontal, size * 0.18)
            } else {
                Text("–").font(.system(size: size * 0.24, weight: .light)).foregroundStyle(VK.ink3)
            }
        }
    }

    private var accessibilityText: String {
        switch state {
        case .locked: return "\(accessibilityName): zárva"
        case .learning(let done, let of): return "\(accessibilityName): tanulom, \(done) nap a \(of)-ból"
        case .nodata: return "\(accessibilityName): nincs adat"
        case .normal:
            guard let value else { return "\(accessibilityName): nincs adat" }
            let words = [word].compactMap { $0 }.joined()
            return "\(accessibilityName): \(valueText ?? VKDialRing.format(value)) a \(VKDialRing.format(max))-ból"
                + (words.isEmpty ? "" : ", \(words)")
        }
    }

    private func animate(to v: Double, quick: Bool = false) {
        if reduceMotion { shown = v }
        else if quick { withAnimation(.spring(response: 0.15, dampingFraction: 0.95)) { shown = v } }
        else { withAnimation(.easeOut(duration: 1.0)) { shown = v } }
    }

    static func format(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
}

/// The face + ticks, animatable on `shown` so the lit arc sweeps (and redraws on every page, the spike's sub-page bug).
private struct VKDialTicks: View, @preconcurrency Animatable {
    var shown: Double
    let max: Double
    let hue: VKHue
    let band: ClosedRange<Double>?
    let lit: Bool
    var over: Bool = false

    var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    var body: some View {
        Canvas { ctx, sz in
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let r = sz.width / 2
            for i in 0..<144 {
                let a = Double(i) / 144 * 2 * .pi
                var p = Path()
                p.move(to: CGPoint(x: c.x + cos(a) * (r - 2), y: c.y + sin(a) * (r - 2)))
                p.addLine(to: CGPoint(x: c.x + cos(a) * (r - 8), y: c.y + sin(a) * (r - 8)))
                ctx.stroke(p, with: .color(VK.fg.opacity(0.09)), lineWidth: 1)
            }
            let face = Path(ellipseIn: CGRect(x: c.x - r * 0.84, y: c.y - r * 0.84, width: r * 1.68, height: r * 1.68))
            ctx.fill(face, with: .color(Color.vk(Color(red: 0.13, green: 0.14, blue: 0.16), light: Color(red: 0.93, green: 0.93, blue: 0.948))))
            ctx.stroke(face, with: .color(Color.vk(.black.opacity(0.35), light: Color(red: 0.30, green: 0.28, blue: 0.45).opacity(0.14))), lineWidth: 2)

            let ticks = VKDialRing.ticks
            let litCount = lit ? vkDialLitTicks(value: shown, max: max, ticks: ticks) : 0
            var glow = ctx
            glow.addFilter(.shadow(color: Color.vk(hue.strong.opacity(0.9), light: hue.strong.opacity(0.45)), radius: 5))
            for i in 0..<ticks {
                let t = Double(i) / Double(ticks - 1)
                let a = (VKDialRing.start + VKDialRing.sweep * t) * .pi / 180
                let long = i % 8 == 0
                let r0 = r * (long ? 0.62 : 0.65), r1 = r * 0.76
                var p = Path()
                p.move(to: CGPoint(x: c.x + cos(a) * r0, y: c.y + sin(a) * r0))
                p.addLine(to: CGPoint(x: c.x + cos(a) * r1, y: c.y + sin(a) * r1))
                if i < litCount {
                    glow.stroke(p, with: .color(hue.light.mix(with: hue.strong, by: t)),
                                style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                } else {
                    ctx.stroke(p, with: .color(VK.fg.opacity(0.14)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
            if let band {
                let range = vkDialTickRange(band: band, max: max, ticks: ticks)
                let a0 = (VKDialRing.start + VKDialRing.sweep * Double(range.lowerBound) / Double(ticks - 1)) * .pi / 180
                let a1 = (VKDialRing.start + VKDialRing.sweep * Double(range.upperBound) / Double(ticks - 1)) * .pi / 180
                var arc = Path()
                arc.addArc(center: c, radius: r * 0.80, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
                ctx.stroke(arc, with: .color(hue.light.opacity(0.75)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                if lit {
                    let share = Swift.max(0, Swift.min(1, shown / Swift.max(max, 0.0001)))
                    let av = (VKDialRing.start + VKDialRing.sweep * share) * .pi / 180
                    var tick = Path()
                    tick.move(to: CGPoint(x: c.x + cos(av) * r * 0.77, y: c.y + sin(av) * r * 0.77))
                    tick.addLine(to: CGPoint(x: c.x + cos(av) * r * 0.86, y: c.y + sin(av) * r * 0.86))
                    ctx.stroke(tick, with: .color(VK.fg), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                }
            }
            if over {
                // past the top: a bright bar across the arc's end, glowing in the hue
                let a = (VKDialRing.start + VKDialRing.sweep) * .pi / 180
                var bar = Path()
                bar.move(to: CGPoint(x: c.x + cos(a) * r * 0.58, y: c.y + sin(a) * r * 0.58))
                bar.addLine(to: CGPoint(x: c.x + cos(a) * r * 0.88, y: c.y + sin(a) * r * 0.88))
                glow.stroke(bar, with: .color(VK.fg), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
            }
        }
    }
}
