import SwiftUI
import Charts

// Throwaway S0 spike (mezo-r36n9.288.1): the light "Világos" kit — tokens, ring, card, sparkline.
// Launch: -vilagos YES [-vilagosScreen ma|regen] [-vilagosVariant learning|nodata] [-vilagosScroll top|mid|bottom]

enum VTok {
    // Ground and ink
    static let ground = Color(red: 0.965, green: 0.957, blue: 0.941)      // #F6F4F0 warm off-white
    static let card = Color.white
    static let ink = Color(red: 0.11, green: 0.106, blue: 0.122)          // #1C1B1F
    static let ink2 = Color(red: 0.43, green: 0.416, blue: 0.447)         // #6E6A72
    static let ink3 = Color(red: 0.65, green: 0.635, blue: 0.667)         // #A6A2AA
    static let hairline = Color.black.opacity(0.06)
    // Score hues (our own values)
    static let terheles = Color(red: 0.95, green: 0.55, blue: 0.16)       // #F28C29 warm orange
    static let terheles2 = Color(red: 0.98, green: 0.74, blue: 0.27)      // #FABD45
    static let regen = Color(red: 0.16, green: 0.68, blue: 0.45)          // #29AD73 green
    static let regen2 = Color(red: 0.47, green: 0.82, blue: 0.56)         // #78D18F
    static let alvas = Color(red: 0.40, green: 0.35, blue: 0.85)          // #6659D9 indigo
    static let alvas2 = Color(red: 0.62, green: 0.55, blue: 0.95)         // #9E8CF2
    // Baseline-relative semantics
    static let better = Color(red: 0.16, green: 0.60, blue: 0.38)         // #29995F
    static let worse = Color(red: 0.86, green: 0.33, blue: 0.24)          // #DB543D
    static let neutral = Color(red: 0.55, green: 0.54, blue: 0.57)
    // Shape
    static let radius: CGFloat = 24
    static let radiusSmall: CGFloat = 18
    static let pad: CGFloat = 18
    static let gap: CGFloat = 12
}

enum VTrend { case better, worse, same }
extension VTrend {
    var color: Color { switch self { case .better: VTok.better; case .worse: VTok.worse; case .same: VTok.neutral } }
}

// MARK: Card

struct VCard<Content: View>: View {
    var padding: CGFloat = VTok.pad
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(VTok.card, in: .rect(cornerRadius: VTok.radius, style: .continuous))
            .shadow(color: .black.opacity(0.045), radius: 14, x: 0, y: 6)
    }
}

/// Card head: title on the left, optional trailing text and the chevron.
struct VCardHead: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.headline).foregroundStyle(VTok.ink)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.footnote).foregroundStyle(VTok.ink3) }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VTok.ink3)
        }
    }
}

struct VSectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.title3.weight(.semibold)).foregroundStyle(VTok.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10).padding(.horizontal, 4)
    }
}

// MARK: Ring

struct VRingSpec {
    var value: Double?            // 0…1 (may exceed 1 for Terhelés); nil = no data
    var hue: Color
    var hue2: Color
    var band: ClosedRange<Double>? = nil   // target band on the track
    var learning: (done: Int, of: Int)? = nil
}

struct VRing: View {
    let spec: VRingSpec
    var size: CGFloat
    var stroke: CGFloat
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // track
            Circle().stroke(spec.hue.opacity(0.13), lineWidth: stroke)
            if spec.value == nil && spec.learning == nil {
                Circle().stroke(VTok.ink3.opacity(0.55),
                                style: StrokeStyle(lineWidth: stroke * 0.35, lineCap: .round, dash: [2, stroke * 0.55]))
                    .padding(stroke * 0.32)
            }
            if let band = spec.band {
                // target band: a thin arc just outside the ring, with round ends
                Circle().trim(from: band.lowerBound, to: min(band.upperBound, 1))
                    .stroke(spec.hue.opacity(0.85), style: StrokeStyle(lineWidth: max(3, stroke * 0.3), lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(-(stroke * 0.5 + max(3, stroke * 0.3) * 0.5 + 3))
            }
            if let learning = spec.learning, spec.value == nil {
                // one segment per night needed; the learnt ones filled
                ForEach(0..<learning.of, id: \.self) { i in
                    let step = 1.0 / Double(learning.of)
                    Circle().trim(from: Double(i) * step + 0.012, to: Double(i + 1) * step - 0.012)
                        .stroke(i < learning.done ? spec.hue : spec.hue.opacity(0.0),
                                style: StrokeStyle(lineWidth: stroke, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
            }
            if spec.value != nil {
                Circle().trim(from: 0, to: min(shown, 1))
                    .stroke(AngularGradient(colors: [spec.hue2, spec.hue], center: .center,
                                            startAngle: .degrees(0), endAngle: .degrees(360 * max(min(shown, 1), 0.01))),
                            style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if shown > 1 { // over-100 marker
                    Circle().fill(.white).frame(width: stroke * 0.5, height: stroke * 0.5)
                        .overlay(Circle().stroke(spec.hue, lineWidth: 2))
                        .offset(y: -size / 2)
                        .rotationEffect(.degrees((shown - 1) * 360))
                }
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            let target = spec.value ?? 0
            if reduceMotion { shown = target } else { withAnimation(.easeOut(duration: 0.9)) { shown = target } }
        }
    }
}

/// The ring + the number inside, used on Ma.
struct VScoreRing: View {
    let title: String
    let spec: VRingSpec
    let caption: String
    var size: CGFloat = 88
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                VRing(spec: spec, size: size, stroke: 10)
                VStack(spacing: 0) {
                    if let v = spec.value {
                        Text("\(Int((v * 100).rounded()))")
                            .font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(VTok.ink)
                        + Text("%").font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(VTok.ink2)
                    } else if let l = spec.learning {
                        Text("\(l.done)/\(l.of)").font(.system(.title3, design: .rounded).weight(.semibold))
                            .monospacedDigit().foregroundStyle(VTok.ink2)
                    } else {
                        Text("–").font(.system(.title, design: .rounded)).foregroundStyle(VTok.ink3)
                    }
                }
                .minimumScaleFactor(0.6).lineLimit(1).padding(.horizontal, 14)
            }
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VTok.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.caption).foregroundStyle(VTok.ink2).multilineTextAlignment(.center)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // compact gauge: VoiceOver reads the full text
        .accessibilityElement(children: .combine)
    }
}

// MARK: Boop face

struct VBoopDot: View {
    var size: CGFloat = 28
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(red: 1, green: 0.86, blue: 0.62), VTok.terheles],
                                 center: .init(x: 0.35, y: 0.3), startRadius: 1, endRadius: size * 0.7))
            .frame(width: size, height: size)
            .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

// MARK: Pills, chips

struct VChip: View {
    let text: String
    var color: Color = VTok.neutral
    var body: some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(color)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(color.opacity(0.12), in: .capsule)
    }
}

// MARK: Sparkline with baseline band

struct VSpark: View {
    let values: [Double?]        // nil = no data that day
    let band: ClosedRange<Double>
    let hue: Color
    var body: some View {
        Chart {
            RectangleMark(xStart: .value("s", 0), xEnd: .value("e", values.count - 1),
                          yStart: .value("lo", band.lowerBound), yEnd: .value("hi", band.upperBound))
                .foregroundStyle(hue.opacity(0.10))
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                if let v {
                    LineMark(x: .value("nap", i), y: .value("érték", v))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(hue)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
            }
            if let last = values.last, let l = last {
                PointMark(x: .value("nap", values.count - 1), y: .value("érték", l))
                    .foregroundStyle(hue).symbolSize(40)
            }
        }
        .chartXAxis(.hidden).chartYAxis(.hidden)
        .chartYScale(domain: yDomain)
        .chartLegend(.hidden)
        .accessibilityHidden(true)
    }
    private var yDomain: ClosedRange<Double> {
        // the band sits in the middle third; outliers widen the scale
        let w = band.upperBound - band.lowerBound
        let vs = values.compactMap { $0 }
        let lo = min(band.lowerBound - w, (vs.min() ?? band.lowerBound) - w * 0.15)
        let hi = max(band.upperBound + w, (vs.max() ?? band.upperBound) + w * 0.15)
        return lo...hi
    }
}

// MARK: Header wash — our own header treatment: a soft dawn tint of the hue(s), no picture.

struct VHeaderWash: View {
    let colors: [Color]
    var height: CGFloat = 340
    var body: some View {
        ZStack {
            ForEach(Array(colors.enumerated()), id: \.offset) { i, c in
                Circle().fill(c.opacity(0.22))
                    .frame(width: 280, height: 280)
                    .blur(radius: 70)
                    .offset(x: CGFloat(i - (colors.count - 1) / 2) * 120 - (colors.count == 1 ? 0 : 0), y: -60)
            }
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .mask(LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: Bottom: Kérdezd Boopot bar + tab bar + separate "+"

struct VBottomChrome: View {
    @Binding var tab: Int
    let tabs = [("Ma", "sun.max"), ("Napló", "book.closed"), ("Edzés", "figure.strengthtraining.traditional"), ("Test", "heart.text.square")]
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                VBoopDot(size: 24)
                Text("Kérdezd Boopot").font(.body).foregroundStyle(VTok.ink2)
                Spacer()
                Image(systemName: "mic").font(.body.weight(.medium)).foregroundStyle(VTok.ink2)
                    .accessibilityLabel("Diktálás")
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .background(.white, in: .capsule)
            .shadow(color: .black.opacity(0.07), radius: 12, y: 4)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Kérdezd Boopot")
            .accessibilityAddTraits(.isButton)

            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(Array(tabs.enumerated()), id: \.offset) { i, t in
                        Button { tab = i } label: {
                            VStack(spacing: 3) {
                                Image(systemName: t.1).font(.system(size: 19, weight: i == tab ? .semibold : .regular))
                                Text(t.0).font(.caption2.weight(i == tab ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .foregroundStyle(i == tab ? VTok.ink : VTok.ink3)
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(i == tab ? VTok.ground : .clear, in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t.0)
                        .accessibilityAddTraits(i == tab ? .isSelected : [])
                    }
                }
                .padding(5)
                .background(.white, in: .capsule)
                .shadow(color: .black.opacity(0.07), radius: 12, y: 4)

                Button {} label: {
                    Image(systemName: "plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(VTok.ink, in: .circle)
                        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rögzítés")
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 4).padding(.top, 8)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // like the system tab bar
        .background(
            LinearGradient(colors: [VTok.ground.opacity(0), VTok.ground.opacity(0.95), VTok.ground],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.35))
                .ignoresSafeArea(edges: .bottom)
        )
    }
}
