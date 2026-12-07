import SwiftUI

// Throwaway S0 spike (mezo-r36n9.288.1), round 2: the premium kit — light (raised "bevel" discs, soft light)
// and dark (glowing panels, highlighted curves). Our own values; no third-party assets.
// Launch: -vilagos YES [-vilagosTheme dark] [-vilagosScreen ma|regen] [-vilagosVariant learning|nodata]
//         [-vilagosScroll top|mid|bottom]

enum VTok {
    static let terheles = Color(red: 0.98, green: 0.52, blue: 0.13)       // #FA8521
    static let terheles2 = Color(red: 1.00, green: 0.78, blue: 0.30)      // #FFC74D
    static let regen = Color(red: 0.13, green: 0.72, blue: 0.50)          // #21B880
    static let regen2 = Color(red: 0.55, green: 0.90, blue: 0.66)         // #8CE6A8
    static let alvas = Color(red: 0.43, green: 0.36, blue: 0.95)          // #6E5CF2
    static let alvas2 = Color(red: 0.70, green: 0.62, blue: 1.00)         // #B39EFF
    static let better = Color(red: 0.13, green: 0.66, blue: 0.42)
    static let worse = Color(red: 0.93, green: 0.36, blue: 0.27)
    static let gap: CGFloat = 14
}

struct VTheme {
    let dark: Bool
    var ground: Color { dark ? Color(red: 0.05, green: 0.047, blue: 0.06) : Color(red: 0.949, green: 0.949, blue: 0.965) }
    var ink: Color { dark ? .white : Color(red: 0.09, green: 0.086, blue: 0.10) }
    var ink2: Color { dark ? .white.opacity(0.64) : Color(red: 0.42, green: 0.41, blue: 0.46) }
    var ink3: Color { dark ? .white.opacity(0.36) : Color(red: 0.67, green: 0.66, blue: 0.71) }
    var track: Color { dark ? .white.opacity(0.08) : Color(red: 0.905, green: 0.905, blue: 0.925) }
    var hairline: Color { dark ? .white.opacity(0.08) : .black.opacity(0.06) }
    static let light = VTheme(dark: false)
    static let darkTheme = VTheme(dark: true)
}

extension EnvironmentValues { @Entry var vt: VTheme = .light }

// MARK: Card

struct VCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content
    @Environment(\.vt) private var t
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background {
                let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
                if t.dark {
                    shape.fill(LinearGradient(colors: [.white.opacity(0.085), .white.opacity(0.035)],
                                              startPoint: .top, endPoint: .bottom))
                        .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.03)],
                                                                   startPoint: .top, endPoint: .bottom), lineWidth: 1))
                } else {
                    shape.fill(.white)
                        .shadow(color: .black.opacity(0.035), radius: 1, y: 1)
                        .shadow(color: Color(red: 0.25, green: 0.25, blue: 0.4).opacity(0.07), radius: 18, y: 8)
                }
            }
    }
}

/// Card head: small glyph + quiet title, the arrow on the right.
struct VCardHead: View {
    let icon: String
    let title: String
    var trailing: String? = nil
    @Environment(\.vt) private var t
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.subheadline.weight(.medium)).foregroundStyle(t.ink3).accessibilityHidden(true)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(t.ink2)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(t.ink3) }
            Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(t.ink3)
                .accessibilityHidden(true)
        }
    }
}

struct VSectionTitle: View {
    let text: String
    @Environment(\.vt) private var t
    var body: some View {
        Text(text).font(.title3.weight(.bold)).foregroundStyle(t.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14).padding(.horizontal, 4)
    }
}

/// "● Normál tartomány" status line.
struct VStatus: View {
    let text: String
    var color: Color = VTok.better
    var icon = "checkmark.circle.fill"
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.subheadline)
            Text(text).font(.subheadline.weight(.semibold))
        }.foregroundStyle(color)
    }
}

/// Big number with a small, lighter unit.
struct VNumber: View {
    let value: String
    let unit: String
    var size: Font = .system(.largeTitle, design: .rounded).weight(.semibold)
    var muted = false
    @Environment(\.vt) private var t
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(size).monospacedDigit().foregroundStyle(muted ? t.ink3 : t.ink)
            Text(unit).font(.title3.weight(.medium)).foregroundStyle(t.ink3)
        }
    }
}

// MARK: Raised disc (light) — the lit "bevel" plate every gauge sits on

struct VRaisedDisc: View {
    @Environment(\.vt) private var t
    var body: some View {
        if t.dark {
            Circle().fill(RadialGradient(colors: [.white.opacity(0.07), .white.opacity(0.0)],
                                         center: .init(x: 0.35, y: 0.25), startRadius: 2, endRadius: 120))
        } else {
            Circle()
                .fill(LinearGradient(colors: [.white, Color(red: 0.955, green: 0.955, blue: 0.97)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: Color(red: 0.3, green: 0.3, blue: 0.45).opacity(0.16), radius: 14, x: 5, y: 9)
                .shadow(color: .white.opacity(0.95), radius: 9, x: -5, y: -5)
        }
    }
}

// MARK: Ring

struct VRingSpec {
    var value: Double?                     // 0…1 (Terhelés may exceed 1); nil = no data
    var hue: Color
    var hue2: Color
    var band: ClosedRange<Double>? = nil   // hatched target band
    var learning: (done: Int, of: Int)? = nil
}

struct VRing: View {
    let spec: VRingSpec
    var size: CGFloat
    var stroke: CGFloat
    var disc = true
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vt) private var t

    var body: some View {
        ZStack {
            if disc { VRaisedDisc().frame(width: size + stroke * 2.6, height: size + stroke * 2.6) }
            if !t.dark {
                // recessed well
                Circle()
                    .fill(Color(red: 0.94, green: 0.94, blue: 0.955))
                    .overlay(Circle().stroke(LinearGradient(colors: [.black.opacity(0.07), .white.opacity(0.9)],
                                                            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
                    .frame(width: size + stroke * 1.1, height: size + stroke * 1.1)
            } else {
                Circle().stroke(.white.opacity(0.05), lineWidth: 1).frame(width: size - stroke * 2.4, height: size - stroke * 2.4)
            }
            Circle().stroke(t.track, lineWidth: stroke)
            if let band = spec.band {
                Circle().trim(from: band.lowerBound, to: min(band.upperBound, 1))
                    .stroke(spec.hue.opacity(t.dark ? 0.7 : 0.55),
                            style: StrokeStyle(lineWidth: stroke, lineCap: .butt, dash: [1.4, 2.6]))
                    .rotationEffect(.degrees(-90))
            }
            if let learning = spec.learning, spec.value == nil {
                ForEach(0..<learning.of, id: \.self) { i in
                    let step = 1.0 / Double(learning.of)
                    Circle().trim(from: Double(i) * step + 0.01, to: Double(i + 1) * step - 0.01)
                        .stroke(i < learning.done ? spec.hue.opacity(0.85) : .clear,
                                style: StrokeStyle(lineWidth: stroke, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
            }
            if spec.value != nil {
                let end = max(min(shown, 1), 0.001)
                Circle().trim(from: 0, to: end)
                    .stroke(AngularGradient(colors: t.dark ? [spec.hue2.opacity(0.35), spec.hue2, spec.hue]
                                                           : [spec.hue2, spec.hue],
                                            center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * end)),
                            style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: spec.hue.opacity(t.dark ? 0.75 : 0.35), radius: t.dark ? 10 : 5)
            }
            if !t.dark {
                // white raised face in the middle
                Circle().fill(.white)
                    .shadow(color: .black.opacity(0.07), radius: 5, y: 3)
                    .frame(width: size - stroke * 1.5, height: size - stroke * 1.5)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            let target = spec.value ?? 0
            if reduceMotion { shown = target } else { withAnimation(.easeOut(duration: 1.0)) { shown = target } }
        }
    }
}

/// The ring + its number, used on Ma.
struct VScoreRing: View {
    let title: String
    let spec: VRingSpec
    let caption: String
    var size: CGFloat = 86
    @Environment(\.vt) private var t
    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                VRing(spec: spec, size: size, stroke: 9)
                Group {
                    if let v = spec.value {
                        (Text("\(Int((v * 100).rounded()))")
                            .font(.system(size: size * 0.29, weight: t.dark ? .light : .semibold, design: t.dark ? .default : .rounded))
                         + Text("%").font(.system(size: size * 0.15, weight: .medium, design: .rounded)).foregroundStyle(t.ink2))
                            .monospacedDigit().foregroundStyle(t.ink)
                    } else if let l = spec.learning {
                        VStack(spacing: 0) {
                            Text("\(l.done)/\(l.of)").font(.system(size: size * 0.2, weight: .semibold, design: .rounded))
                                .monospacedDigit().foregroundStyle(t.ink2)
                            Text("tanul").font(.system(size: size * 0.12, weight: .medium)).foregroundStyle(t.ink3)
                        }
                    } else {
                        Capsule().fill(t.ink3.opacity(0.6)).frame(width: size * 0.26, height: size * 0.09)
                    }
                }
                .minimumScaleFactor(0.6).lineLimit(1)
            }
            .padding(.vertical, 6)
            VStack(spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(t.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(caption).font(.caption).foregroundStyle(t.ink2).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // compact gauge; VoiceOver reads the full text
        .accessibilityElement(children: .combine)
    }
}

// MARK: Boop face

struct VBoopDot: View {
    var size: CGFloat = 28
    var body: some View {
        ZStack {
            Circle().fill(VTok.terheles.opacity(0.35)).blur(radius: size * 0.25).frame(width: size * 1.3, height: size * 1.3)
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1, green: 0.93, blue: 0.76), VTok.terheles2, VTok.terheles],
                                     center: .init(x: 0.32, y: 0.28), startRadius: 1, endRadius: size * 0.75))
                .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Glowing curve — base line quiet, the parts outside the normal band lit in the hue

enum VHighlight { case above, below, outside }

struct VGlowLine: View {
    let values: [Double?]
    let band: ClosedRange<Double>
    let hue: Color
    var highlight: VHighlight = .outside
    var lineWidth: CGFloat = 2.2
    var showBand = true
    var endDot = true
    @Environment(\.vt) private var t

    var body: some View {
        Canvas { ctx, size in
            let vs = values.compactMap { $0 }
            guard vs.count > 1 else { return }
            let w = band.upperBound - band.lowerBound
            let lo = min(band.lowerBound - w * 0.9, (vs.min() ?? 0) - w * 0.1)
            let hi = max(band.upperBound + w * 0.9, (vs.max() ?? 1) + w * 0.1)
            let inset: CGFloat = 6
            func y(_ v: Double) -> CGFloat { inset + (size.height - inset * 2) * CGFloat(1 - (v - lo) / (hi - lo)) }
            func x(_ i: Int) -> CGFloat { inset + (size.width - inset * 2) * CGFloat(i) / CGFloat(max(values.count - 1, 1)) }
            let top = y(band.upperBound), bottom = y(band.lowerBound)
            if showBand {
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: bottom - top), cornerRadius: 5),
                         with: .color(hue.opacity(t.dark ? 0.13 : 0.10)))
            }
            var segs: [[CGPoint]] = [[]]
            for (i, v) in values.enumerated() {
                if let v { segs[segs.count - 1].append(CGPoint(x: x(i), y: y(v))) }
                else if !segs[segs.count - 1].isEmpty { segs.append([]) }
            }
            let paths = segs.filter { $0.count > 1 }.map(smoothPath)
            let base = t.dark ? Color(red: 0.62, green: 0.74, blue: 0.78).opacity(0.85) : hue.opacity(0.45)
            let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            for p in paths { ctx.stroke(p, with: .color(base), style: style) }
            var region = Path()
            if highlight != .below { region.addRect(CGRect(x: 0, y: 0, width: size.width, height: top)) }
            if highlight != .above { region.addRect(CGRect(x: 0, y: bottom, width: size.width, height: size.height - bottom)) }
            var glow = ctx
            glow.clip(to: region)
            glow.addFilter(.blur(radius: t.dark ? 6 : 4))
            for p in paths {
                glow.stroke(p, with: .color(hue.opacity(t.dark ? 0.9 : 0.55)), style: StrokeStyle(lineWidth: lineWidth * 3, lineCap: .round))
            }
            var crisp = ctx
            crisp.clip(to: region)
            for p in paths { crisp.stroke(p, with: .color(hue), style: style) }
            if endDot, values.last != nil, let last = segs.last(where: { !$0.isEmpty })?.last {
                var halo = ctx
                halo.addFilter(.blur(radius: 5))
                halo.fill(Path(ellipseIn: CGRect(x: last.x - 9, y: last.y - 9, width: 18, height: 18)), with: .color(hue.opacity(0.7)))
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(hue))
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 2.2, y: last.y - 2.2, width: 4.4, height: 4.4)), with: .color(.white))
            }
        }
        .accessibilityHidden(true)
    }
}

func smoothPath(_ pts: [CGPoint]) -> Path {
    var p = Path()
    guard pts.count > 1 else { return p }
    p.move(to: pts[0])
    for i in 1..<pts.count {
        let a = pts[i - 1], b = pts[i]
        p.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
    }
    p.addLine(to: pts[pts.count - 1])
    return p
}

// MARK: Tick bar (steps) and tick dial (health watch)

struct VTickBar: View {
    let fraction: Double
    let hue: Color
    var count = 44
    @Environment(\.vt) private var t
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                let on = Double(i) / Double(count) < fraction
                Capsule().fill(on ? hue : t.track)
                    .frame(width: 2.6)
                    .frame(maxWidth: .infinity)
                    .shadow(color: on ? hue.opacity(t.dark ? 0.8 : 0.3) : .clear, radius: 3)
            }
        }
        .accessibilityHidden(true)
    }
}

struct VTickDial: View {
    let fraction: Double
    let center: String
    let sub: String
    var size: CGFloat = 92
    @Environment(\.vt) private var t
    var body: some View {
        ZStack {
            VRaisedDisc().frame(width: size, height: size)
            ForEach(0..<40, id: \.self) { i in
                let a = Double(i) / 40
                Capsule()
                    .fill(a <= fraction ? Color(hue: 0.40 - a * 0.06, saturation: 0.62, brightness: t.dark ? 0.85 : 0.72) : t.track)
                    .frame(width: 2, height: 7)
                    .offset(y: -size * 0.38)
                    .rotationEffect(.degrees(a * 360))
            }
            VStack(spacing: 0) {
                Text(center).font(.system(size: size * 0.22, weight: .semibold, design: .rounded)).foregroundStyle(t.ink)
                Text(sub).font(.system(size: size * 0.11, weight: .medium)).foregroundStyle(t.ink3)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Macro dot matrix: filled dots = eaten share of the target.
struct VDots: View {
    let fraction: Double
    let hue: Color
    var cols = 9
    var rows = 2
    @Environment(\.vt) private var t
    var body: some View {
        let on = Int((Double(cols * rows) * fraction).rounded())
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<rows, id: \.self) { r in
                GridRow {
                    ForEach(0..<cols, id: \.self) { c in
                        Circle().fill(c * rows + r < on ? hue : hue.opacity(t.dark ? 0.18 : 0.16)).frame(width: 7, height: 7)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Light field — our own header: a lit mesh of the page's hues, no picture

struct VLightField: View {
    let colors: [Color]          // three hues for the top row
    var height: CGFloat = 420
    @Environment(\.vt) private var t
    var body: some View {
        let g = t.ground
        let d = t.dark
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.45], [0.55, 0.5], [1, 0.4],
            [0, 1], [0.5, 1], [1, 1],
        ], colors: [
            colors[0].opacity(d ? 0.55 : 0.32), colors[1].opacity(d ? 0.45 : 0.26), colors[2].opacity(d ? 0.55 : 0.32),
            colors[0].opacity(d ? 0.18 : 0.10), d ? Color.white.opacity(0.03) : Color.white.opacity(0.7), colors[2].opacity(d ? 0.15 : 0.10),
            g, g, g,
        ])
        .overlay(alignment: .topLeading) {
            Circle().fill(.white.opacity(d ? 0.06 : 0.55)).frame(width: 260, height: 260).blur(radius: 60)
                .offset(x: -60, y: -110)
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: Bottom: Kérdezd Boopot bar + glass tab bar + separate "+"

struct VBottomChrome: View {
    @Binding var tab: Int
    @Environment(\.vt) private var t
    let tabs = [("Ma", "sun.max.fill"), ("Napló", "book.closed.fill"), ("Edzés", "figure.run"), ("Test", "heart.fill")]
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                VBoopDot(size: 26)
                Text("Kérdezd Boopot").font(.body).foregroundStyle(t.ink2)
                Spacer()
                Image(systemName: "mic").font(.body.weight(.medium)).foregroundStyle(t.ink3)
                    .accessibilityLabel("Diktálás")
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .glassEffect(.regular, in: .capsule)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Kérdezd Boopot")
            .accessibilityAddTraits(.isButton)

            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(Array(tabs.enumerated()), id: \.offset) { i, item in
                        Button { tab = i } label: {
                            VStack(spacing: 3) {
                                Image(systemName: item.1).font(.system(size: 19, weight: .semibold))
                                Text(item.0).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .foregroundStyle(i == tab ? t.ink : t.ink2)
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(i == tab ? t.ink.opacity(t.dark ? 0.14 : 0.08) : .clear, in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.0)
                        .accessibilityAddTraits(i == tab ? .isSelected : [])
                    }
                }
                .padding(5)
                .glassEffect(.regular, in: .capsule)

                Button {} label: {
                    Image(systemName: "plus").font(.system(size: 22, weight: .medium)).foregroundStyle(t.ink)
                        .frame(width: 60, height: 60)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rögzítés")
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 2).padding(.top, 8)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // like the system tab bar
        .background {
            LinearGradient(colors: [t.ground.opacity(0), t.ground.opacity(0.9), t.ground.opacity(0.97)],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.45))
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
        .background(alignment: .bottom) {
            Ellipse().fill(LinearGradient(colors: [VTok.regen2.opacity(t.dark ? 0.22 : 0.35), VTok.terheles2.opacity(t.dark ? 0.18 : 0.3)],
                                          startPoint: .leading, endPoint: .trailing))
                .frame(height: 90).blur(radius: 40).offset(y: 50)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }
}
