import SwiftUI

/// What a ring draws. `value` 0…1 of the arc (nil = no data, never 0); `band` the hatched target band as a share of
/// the circle; `learning` N equal segments; `over` puts the over-100 marker on the track (spec §5.4, §11).
public struct VKRingSpec: Equatable {
    public var value: Double?
    public var hue: VKHue
    public var band: ClosedRange<Double>?
    public var learning: Learning?
    public var over: Bool
    public struct Learning: Equatable { public let done: Int; public let of: Int
        public init(done: Int, of: Int) { self.done = done; self.of = of } }
    public init(value: Double?, hue: VKHue, band: ClosedRange<Double>? = nil, learning: Learning? = nil, over: Bool = false) {
        self.value = value; self.hue = hue; self.band = band; self.learning = learning; self.over = over
    }
}

/// A band in percent as a trim of the circle, clamped to one full turn.
public func vkBandTrim(_ band: ClosedRange<Int>) -> ClosedRange<Double> {
    let lo = min(max(Double(band.lowerBound) / 100, 0), 1)
    let hi = min(max(Double(band.upperBound) / 100, lo), 1)
    return lo...hi
}

/// The one ring of every score: track, faint inner guide, hatched band, learning segments, the glowing arc and the
/// over-100 marker. Sweeps 1.0 s on appear and on a new value; no sweep under reduced motion.
public struct VKRing: View {
    let spec: VKRingSpec
    let size: CGFloat
    let stroke: CGFloat
    /// false = the arc follows a new value at once (a ring that is dragged as an answer, S6); the first sweep stays.
    var sweeps: Bool
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(spec: VKRingSpec, size: CGFloat, stroke: CGFloat, sweeps: Bool = true) {
        self.spec = spec; self.size = size; self.stroke = stroke; self.sweeps = sweeps
    }

    public var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [.white.opacity(0.07), .white.opacity(0)],
                                         center: .init(x: 0.35, y: 0.25), startRadius: 2, endRadius: size * 0.7))
                .frame(width: size + stroke * 2.6, height: size + stroke * 2.6)
            Circle().stroke(.white.opacity(0.05), lineWidth: 1).frame(width: size - stroke * 2.4, height: size - stroke * 2.4)
            Circle().stroke(VK.track, lineWidth: stroke)
            if let band = spec.band {
                Circle().trim(from: band.lowerBound, to: band.upperBound)
                    .stroke(spec.hue.strong.opacity(0.7), style: StrokeStyle(lineWidth: stroke, lineCap: .butt, dash: [1.4, 2.6]))
                    .rotationEffect(.degrees(-90))
            }
            if let learning = spec.learning, spec.value == nil, learning.of > 0 {
                ForEach(0..<learning.of, id: \.self) { i in
                    let step = 1.0 / Double(learning.of)
                    Circle().trim(from: Double(i) * step + 0.01, to: Double(i + 1) * step - 0.01)
                        .stroke(i < learning.done ? spec.hue.strong.opacity(0.85) : .clear,
                                style: StrokeStyle(lineWidth: stroke, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
            }
            if spec.value != nil {
                let end = max(min(shown, 1), 0.001)
                Circle().trim(from: 0, to: end)
                    .stroke(AngularGradient(colors: [spec.hue.light.opacity(0.35), spec.hue.light, spec.hue.strong],
                                            center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * end)),
                            style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: spec.hue.strong.opacity(0.75), radius: 10)
            }
            if spec.over {
                // past a full turn: a bright tick across the track at 12 o'clock
                Capsule().fill(.white.opacity(0.9))
                    .frame(width: 3, height: stroke + 6)
                    .offset(y: -size / 2)
                    .shadow(color: spec.hue.strong, radius: 4)
            }
        }
        .frame(width: size, height: size)
        .onAppear { sweep(to: spec.value ?? 0) }
        .onChange(of: spec.value) { _, v in
            if sweeps { sweep(to: v ?? 0) } else { withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { shown = v ?? 0 } }
        }
        .accessibilityHidden(true)
    }

    private func sweep(to target: Double) {
        if reduceMotion { shown = target } else { withAnimation(.easeOut(duration: 1.0)) { shown = target } }
    }
}

/// The ring with its number in the middle and its name + caption under it — the Ma page's gauge (86 pt / stroke 9).
public struct VKScoreRing: View {
    let title: String
    let spec: VKRingSpec
    let percent: Int?
    let caption: String
    let accessibility: String
    var size: CGFloat

    public init(title: String, spec: VKRingSpec, percent: Int?, caption: String, accessibility: String, size: CGFloat = 86) {
        self.title = title; self.spec = spec; self.percent = percent; self.caption = caption
        self.accessibility = accessibility; self.size = size
    }

    public var body: some View {
        VStack(spacing: 12) {
            ZStack {
                VKRing(spec: spec, size: size, stroke: 9)
                VKRingCenter(percent: percent, learning: spec.learning, size: size)
            }
            .padding(.vertical, 6)
            VStack(spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(caption).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }
}

/// What sits inside a ring: „34%", the learning count „5/14 · tanul", or a grey capsule for no data.
public struct VKRingCenter: View {
    let percent: Int?
    let learning: VKRingSpec.Learning?
    let size: CGFloat
    var hero: Bool
    public init(percent: Int?, learning: VKRingSpec.Learning?, size: CGFloat, hero: Bool = false) {
        self.percent = percent; self.learning = learning; self.size = size; self.hero = hero
    }
    public var body: some View {
        Group {
            if let percent {
                (Text("\(percent)").font(.system(size: hero ? 64 : size * 0.29, weight: .light))
                 + Text("%").font(.system(size: hero ? 32 : size * 0.15, weight: .medium, design: .rounded)).foregroundStyle(VK.ink2))
                    .monospacedDigit().foregroundStyle(VK.ink)
            } else if let learning {
                VStack(spacing: 0) {
                    Text("\(learning.done)/\(learning.of)").font(.system(size: hero ? 44 : size * 0.2, weight: .semibold, design: .rounded))
                        .monospacedDigit().foregroundStyle(VK.ink2)
                    Text("tanul").font(.system(size: hero ? 18 : size * 0.12, weight: .medium)).foregroundStyle(VK.ink3)
                }
            } else if hero {
                Text("–%").font(.system(size: 64, weight: .light)).foregroundStyle(VK.ink3)
            } else {
                Capsule().fill(VK.ink3.opacity(0.6)).frame(width: size * 0.26, height: size * 0.09)
            }
        }
        .minimumScaleFactor(0.6).lineLimit(1)
    }
}
