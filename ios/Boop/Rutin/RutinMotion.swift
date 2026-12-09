import SwiftUI
import BoopDesign

// The Rutin wizard's motion kit (mezo-r36n9.317, spec §5a): a living hero, staggered entrances, count-up numbers,
// self-drawing charts, the info interstitials, the plan-building loader and the calibration finale.

#if DEBUG
/// Review launch: `-previewRutin wizard [-rutinStep N]` · `ma` · `oldal` — fixtures only, nothing is sent.
struct RutinPreviewRoot: View {
    let mode = UserDefaults.standard.string(forKey: "previewRutin") ?? "wizard"
    var body: some View {
        switch mode {
        case "ma": RTMaPreview()
        case "oldal": RTRutinPage()
        default:
            RTWizard(model: RTModel(client: nil, body: nil, weights: nil, store: nil), plan: PlanPreview.client,
                     videos: PlanPreview.videos, startAt: UserDefaults.standard.integer(forKey: "rutinStep"))
        }
    }
}
#endif

// MARK: - Pages

// MARK: - The wizard

// MARK: - Motion kit

/// A staggered entrance: rises and fades in, `order` × 70 ms after the page appears.
struct RTIn: ViewModifier {
    let order: Int
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduceMotion ? 0 : 22)
            .scaleEffect(on || reduceMotion ? 1 : 0.97)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.25).delay(0.12 + Double(order) * 0.07)) { on = true }
            }
    }
}
extension View { func rtIn(_ order: Int) -> some View { modifier(RTIn(order: order)) } }

/// A number that counts up from zero when it appears and rolls when it changes.
struct RTCount: View {
    let value: Double
    var format: (Double) -> String = { rtNum($0) }
    var font: Font = .system(size: 52, weight: .semibold, design: .rounded)
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Text(format(shown)).font(font).monospacedDigit()
            .contentTransition(.numericText(value: shown))
            .onAppear {
                if reduceMotion { shown = value } else { withAnimation(.spring(duration: 1.2, bounce: 0.1).delay(0.25)) { shown = value } }
            }
            .onChange(of: value) { _, v in withAnimation(.spring(duration: 0.6)) { shown = v } }
    }
}

func rtNum(_ v: Double) -> String {
    let f = NumberFormatter(); f.numberStyle = .decimal; f.groupingSeparator = " "; f.maximumFractionDigits = 0
    return f.string(from: NSNumber(value: v.rounded())) ?? "\(Int(v))"
}

/// Our own drawn tick (no SF Symbols).
struct RTTick: View {
    var color: Color = VK.regen
    var size: CGFloat = 18
    var filled = true
    var body: some View {
        ZStack {
            if filled { Circle().fill(color) } else { Circle().strokeBorder(color, lineWidth: 1.5) }
            Path { p in
                p.move(to: CGPoint(x: size * 0.28, y: size * 0.52))
                p.addLine(to: CGPoint(x: size * 0.44, y: size * 0.68))
                p.addLine(to: CGPoint(x: size * 0.73, y: size * 0.36))
            }
            .stroke(filled ? Color.white : color, style: StrokeStyle(lineWidth: max(1.6, size * 0.11), lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The living hero: the tone's mesh, its middle point drifting slowly, a few soft lights floating.
struct RTLivingHero: View {
    let tone: VKHeroTone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let x = Float(0.55 + 0.12 * sin(t * 0.45)), y = Float(0.45 + 0.10 * cos(t * 0.38))
            let r = Float(0.5 + 0.08 * sin(t * 0.3))
            let shape = UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
            shape.fill(MeshGradient(width: 3, height: 3, points: [
                SIMD2<Float>(0, 0), SIMD2<Float>(0.5, 0), SIMD2<Float>(1, 0),
                SIMD2<Float>(0, 0.5), SIMD2<Float>(x, y), SIMD2<Float>(1, r),
                SIMD2<Float>(0, 1), SIMD2<Float>(0.5, 1), SIMD2<Float>(1, 1),
            ], colors: tone.colors))
            .overlay {
                GeometryReader { g in
                    ForEach(0..<6, id: \.self) { i in
                        let p = Double(i)
                        Circle().fill(Color.white.opacity(0.10 + 0.04 * sin(t + p)))
                            .frame(width: 6 + p * 3, height: 6 + p * 3).blur(radius: 1.5)
                            .position(x: g.size.width * (0.1 + 0.15 * p + 0.03 * sin(t * 0.6 + p)),
                                      y: g.size.height * (0.55 + 0.25 * sin(t * 0.35 + p * 1.7)))
                    }
                }
            }
            .clipShape(shape)
        }
        .padding(.top, -400)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Boop's orb breathing, with a slow halo and orbiting sparks.
struct RTOrb: View {
    var size: CGFloat = 90
    var sparks = true
    var hue: Color = VK.terheles2
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                Circle().fill(RadialGradient(colors: [hue.opacity(0.45), .clear], center: .center, startRadius: 0, endRadius: size))
                    .frame(width: size * 2.2, height: size * 2.2).scaleEffect(1 + 0.06 * sin(t * 1.4))
                if sparks {
                    ForEach(0..<8, id: \.self) { i in
                        let a = t * (0.6 + Double(i % 3) * 0.15) + Double(i) * .pi / 4
                        Circle().fill(Color.white.opacity(0.75)).frame(width: i % 2 == 0 ? 5 : 3)
                            .offset(x: CGFloat(cos(a)) * size * 0.85, y: CGFloat(sin(a)) * size * 0.85 * 0.45)
                    }
                }
                VKBoopDot(size: size).scaleEffect(1 + 0.035 * sin(t * 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The progress bar fills from the previous step to this one when the page appears.
struct RTProgress: View {
    let step: Int
    @State private var fill = 0.0
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track)
                Capsule().fill(LinearGradient(colors: [VK.regen, VK.regen2], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, g.size.width * fill))
                    .shadow(color: VK.regen.opacity(0.6), radius: 6)
            }
        }
        .frame(height: 6)
        .onAppear {
            fill = Double(max(step - 1, 0)) / 20
            withAnimation(.spring(duration: 0.9).delay(0.2)) { fill = Double(step) / 20 }
        }
        .accessibilityElement().accessibilityLabel("\(step). lépés a 18-ból")
    }
}

// MARK: Shared bits

struct RTCard<C: View>: View {
    var tint: Color = VK.regen
    @ViewBuilder var content: C
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }.vkTint(tint, strength: 0.14)
    }
}

struct RTPills: View {
    let items: [String]
    @Binding var on: Int
    var hue: Color = VK.regen
    @Namespace private var ns
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, t in
                Button { withAnimation(.spring(duration: 0.4, bounce: 0.3)) { on = i } } label: {
                    Text(t).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 9)
                        .foregroundStyle(i == on ? VK.onHue : VK.ink)
                        .background {
                            if i == on { Capsule().fill(hue).matchedGeometryEffect(id: "pill", in: ns).shadow(color: hue.opacity(0.5), radius: 8) }
                            else { Capsule().fill(VK.track) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(i == on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: on)
    }
}

// MARK: - Intro

struct RTIntro: View {
    let next: () -> Void
    var body: some View {
        ZStack {
            VK.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                ZStack {
                    RTLivingHero(tone: .regeneracio).frame(height: 400)
                    RTOrb(size: 96).offset(y: 40).rtIn(0)
                }
                .frame(height: 340)
                VStack(spacing: 10) {
                    Text("Rutin").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).rtIn(1)
                    Text("Építsük fel együtt").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).rtIn(2)
                    Text("4–8 hét, egy cél, egy edzésblokk.\nEbből áll be az egész app.").font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center).rtIn(3)
                }
                .padding(.top, 8)
                HStack(spacing: 10) {
                    chip("ikon-body-fat", VK.regen2, "Rólad", 4)
                    chip("ikon-target", VK.terheles2, "Cél", 5)
                    chip("ikon-load", VK.terheles, "Edzés", 6)
                    chip("ikon-facts", VKHue.kaja.strong, "Étel", 7)
                    chip("ikon-sleep-time", VK.alvas, "Alvás", 8)
                }
                .padding(.top, 28)
                Spacer()
                Text("Kb. 8–10 perc · bármikor félbehagyhatod").font(.footnote).foregroundStyle(VK.ink2).rtIn(9)
                VKButton("Kezdjük", action: next).padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 30).rtIn(10)
            }
        }
    }
    func chip(_ art: String, _ hue: Color, _ t: String, _ o: Int) -> some View {
        VStack(spacing: 6) {
            VKGlossIcon(symbol: "circle", hue: hue, size: 18, art: art).frame(width: 48, height: 48)
                .background { Circle().fill(hue.opacity(0.14)) }
            Text(t).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
        }
        .rtIn(o)
    }
}

// MARK: - Interstitials (info only)

struct RTInterstitial: View {
    enum Kind { case ismerlek, etel, alvas }
    let kind: Kind
    let next: () -> Void
    @Environment(RTModel.self) private var d

    var tone: VKHeroTone { switch kind { case .ismerlek: .regeneracio; case .etel: .kaja; case .alvas: .alvas } }
    var body: some View {
        ZStack(alignment: .top) {
            VK.ground.ignoresSafeArea()
            RTLivingHero(tone: tone).frame(height: 760)
            VStack(spacing: 18) {
                Spacer()
                graphic.frame(height: 260).rtIn(0)
                Text(eyebrow).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).rtIn(1)
                Text(title).font(.title.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center).rtIn(2)
                Text(line).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 28).rtIn(3)
                facts.padding(.horizontal, 16).rtIn(4)
                Spacer()
                VKButton("Tovább", action: next).padding(.horizontal, 16).padding(.bottom, 30).rtIn(6)
            }
        }
    }
    var eyebrow: String { switch kind { case .ismerlek: "1. rész kész · Rólad"; case .etel: "Jöhet az étel"; case .alvas: "Utolsó rész · Alvás" } }
    var title: String {
        switch kind { case .ismerlek: "Már ismerlek egy kicsit"; case .etel: "Az izom a konyhában épül"; case .alvas: "Az izom alvás közben nő" }
    }
    var line: String {
        switch kind {
        case .ismerlek: "Ezekből számolom, mennyit éget a tested. Most nézzük, hova akarsz eljutni."
        case .etel: "Az edzés adja az ingert, a fehérje és az energia az építőanyagot. Most beosztjuk a napjaidat."
        case .alvas: "A mély alvásban szabadul fel a legtöbb növekedési hormon. Az edzéseidből kiszámolom, mennyi kell."
        }
    }
    @ViewBuilder var graphic: some View {
        switch kind {
        case .ismerlek: RTBodyScan()
        case .etel: RTPlate()
        case .alvas: RTNightArc()
        }
    }
    @ViewBuilder var facts: some View {
        HStack(spacing: 10) {
            switch kind {
            case .ismerlek:
                fact("Sovány tömeg", 67.6, " kg", VK.regen, decimal: true); fact("Alapégetés", d.bmr, " kcal", VK.alvas); fact("Testzsír", 17, " %", VK.terheles)
            case .etel:
                fact("Fehérje / nap", d.protein, " g", VK.protein); fact("Étkezés", Double(d.meals), "×", VKHue.kaja.strong); fact("Edzésnap", d.trainDay, "", VK.carbs)
            case .alvas:
                fact("Heti terhelés", Double(d.gym + d.volley), "", VK.terheles); fact("Alapigény", 450, " p", VK.alvas); fact("Plusz", Double(d.sleepMin - 450), " p", VK.alvas2)
            }
        }
    }
    func fact(_ l: String, _ v: Double, _ u: String, _ c: Color, decimal: Bool = false) -> some View {
        VStack(spacing: 4) {
            RTCount(value: v, format: { (decimal ? String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") : rtNum($0)) + u },
                    font: .system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(l).font(.caption).foregroundStyle(VK.ink2)
            Capsule().fill(c).frame(width: 24, height: 4)
        }
        .padding(.vertical, 12).frame(maxWidth: .infinity).background { VKGlass(radius: 18) }
    }
}

/// A body outline being scanned by a light bar.
struct RTBodyScan: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let y = (sin(t * 1.3) + 1) / 2
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle().strokeBorder(VK.regen.opacity(0.25 - Double(i) * 0.07), lineWidth: 1.5)
                        .frame(width: 150 + CGFloat(i) * 50).scaleEffect(1 + 0.04 * sin(t * 1.2 + Double(i)))
                }
                RTFigure().stroke(VK.ink.opacity(0.85), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: 90, height: 210)
                GeometryReader { g in
                    Rectangle().fill(LinearGradient(colors: [.clear, VK.regen2.opacity(0.9), .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 3).shadow(color: VK.regen, radius: 8)
                        .position(x: g.size.width / 2, y: 25 + (g.size.height - 50) * y)
                }.frame(width: 160)
            }
        }
        .accessibilityHidden(true)
    }
}

struct RTFigure: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.addEllipse(in: CGRect(x: w * 0.36, y: 0, width: w * 0.28, height: h * 0.14))
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.15)); p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.55))
        p.move(to: CGPoint(x: w * 0.1, y: h * 0.42)); p.addQuadCurve(to: CGPoint(x: w * 0.9, y: h * 0.42), control: CGPoint(x: w * 0.5, y: h * 0.12))
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.55)); p.addLine(to: CGPoint(x: w * 0.25, y: h))
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.55)); p.addLine(to: CGPoint(x: w * 0.75, y: h))
        return p
    }
}

/// A plate whose three macro sectors fill in turn.
struct RTPlate: View {
    @State private var on = false
    var body: some View {
        ZStack {
            Circle().fill(VK.track).frame(width: 220)
            Circle().strokeBorder(Color.white.opacity(0.15), lineWidth: 10).frame(width: 220)
            sector(0, 0.32, VK.protein, 0.2)
            sector(0.33, 0.78, VK.carbs, 0.55)
            sector(0.79, 0.99, VK.fat, 0.9)
            VKGlossIcon(symbol: "circle", hue: VKHue.kaja.strong, size: 26, art: "ikon-facts").frame(width: 64, height: 64)
                .scaleEffect(on ? 1 : 0.3).animation(.spring(duration: 0.7, bounce: 0.5).delay(1.2), value: on)
        }
        .onAppear { on = true }
        .accessibilityHidden(true)
    }
    func sector(_ a: Double, _ b: Double, _ c: Color, _ delay: Double) -> some View {
        Circle().trim(from: a, to: on ? b : a).stroke(c, style: StrokeStyle(lineWidth: 40, lineCap: .butt))
            .frame(width: 150).rotationEffect(.degrees(-90))
            .animation(.easeOut(duration: 0.7).delay(delay), value: on)
    }
}

/// The night sky arc: a moon travels from bedtime to wake time over twinkling stars.
struct RTNightArc: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let p = (t.truncatingRemainder(dividingBy: 6)) / 6
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                ZStack {
                    ForEach(0..<18, id: \.self) { i in
                        let x = Double((i * 73) % 100) / 100, y = Double((i * 37) % 60) / 100
                        Circle().fill(Color.white.opacity(0.3 + 0.5 * (sin(t * 2 + Double(i)) + 1) / 2)).frame(width: i % 3 == 0 ? 3 : 2)
                            .position(x: w * x, y: h * y)
                    }
                    Path { pa in pa.move(to: CGPoint(x: 20, y: h - 30)); pa.addQuadCurve(to: CGPoint(x: w - 20, y: h - 30), control: CGPoint(x: w / 2, y: -40)) }
                        .stroke(VK.alvas2.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [5, 6]))
                    Circle().fill(LinearGradient(colors: [.white, VK.alvas2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 34).shadow(color: VK.alvas2, radius: 16)
                        .position(x: 20 + (w - 40) * p, y: (h - 30) - 4 * (h - 10) * p * (1 - p) * 0.62)
                    Text("22:09").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).position(x: 30, y: h - 10)
                    Text("6:30").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2).position(x: w - 28, y: h - 10)
                }
            }
            .padding(.horizontal, 20)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Steps

/// The weight course drawing itself, redrawn when the goal changes.
struct RTCurveChart: View {
    let weekKg: Double, weeks: Int, hue: Color
    var body: some View {
        RTCurveDraw(weekKg: weekKg, weeks: weeks, hue: hue).id("\(weekKg)-\(weeks)")
    }
}

struct RTCurveDraw: View {
    let weekKg: Double, weeks: Int, hue: Color
    @State private var draw = 0.0
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let pts = (0...weeks).map { i -> CGPoint in
                let v = weekKg * Double(i) + sin(Double(i) * 1.7) * 0.12
                return CGPoint(x: w * Double(i) / Double(weeks), y: h / 2 - v * h / 4.5)
            }
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    Path { p in p.move(to: CGPoint(x: 0, y: h * Double(i) / 3)); p.addLine(to: CGPoint(x: w, y: h * Double(i) / 3)) }
                        .stroke(VK.hairline, lineWidth: 1)
                }
                Path { p in p.move(to: pts[0]); pts.dropFirst().forEach { p.addLine(to: $0) }; p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)) }
                    .fill(LinearGradient(colors: [hue.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                    .mask(alignment: .leading) { Rectangle().frame(width: w * draw) }
                Path { p in p.move(to: pts[0]); pts.dropFirst().forEach { p.addLine(to: $0) } }
                    .trim(from: 0, to: draw)
                    .stroke(hue, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .shadow(color: hue.opacity(0.6), radius: 6)
                if let last = pts.last {
                    Circle().fill(hue).frame(width: 12).shadow(color: hue, radius: 8).position(last).opacity(draw > 0.95 ? 1 : 0)
                }
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.1).delay(0.2)) { draw = 1 } }
        .accessibilityHidden(true)
    }
}

/// Little footprints walking.
struct RTWalker: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.35)) { ctx in
            let k = Int(ctx.date.timeIntervalSinceReferenceDate / 0.35) % 4
            HStack(spacing: 3) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(VK.regen.opacity(reduceMotion || i <= k ? 0.9 : 0.2)).frame(width: 6, height: 10).offset(y: i % 2 == 0 ? -3 : 3)
                }
            }
        }.accessibilityHidden(true)
    }
}

/// A stacked bar whose parts grow in, one after the other.
struct RTGrowBar: View {
    let parts: [(String, Double, Color)]
    @State private var grown = false
    var body: some View {
        let total = max(parts.map(\.1).reduce(0, +), 1)
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                HStack(spacing: 3) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { i, p in
                        RoundedRectangle(cornerRadius: 6).fill(p.2)
                            .frame(width: grown ? max(6, g.size.width * p.1 / total - 3) : 0)
                            .animation(.spring(duration: 0.7).delay(0.3 + Double(i) * 0.25), value: grown)
                            .animation(.spring(duration: 0.5), value: p.1)
                    }
                }
            }.frame(height: 14)
            HStack(spacing: 12) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
                    HStack(spacing: 4) { Circle().fill(p.2).frame(width: 8, height: 8)
                        Text("\(p.0) \(rtNum(p.1))").font(.caption).foregroundStyle(VK.ink2).contentTransition(.numericText(value: p.1)) }
                }
            }
        }
        .onAppear { grown = true }
    }
}

struct RTFillLine: View {
    let fraction: Double, color: Color, delay: Double
    @State private var on = false
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track)
                Capsule().fill(color).frame(width: on ? g.size.width * fraction : 0)
            }
        }
        .frame(height: 6)
        .onAppear { withAnimation(.spring(duration: 0.9).delay(delay)) { on = true } }
    }
}

struct RTHopChip: View {
    let text: String, hopping: Bool, delay: Double
    @State private var up = false
    var body: some View {
        Text(text).font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 6).foregroundStyle(VK.onHue)
            .background(Capsule().fill(VKHue.kaja.strong))
            .offset(y: up ? -6 : 0)
            .onChange(of: hopping) { _, h in
                if h { withAnimation(.easeInOut(duration: 0.35).repeatForever().delay(delay)) { up = true } }
                else { withAnimation(.spring) { up = false } }
            }
    }
}

struct RTMuscleBars: View {
    let split: Int
    let names = ["Mell", "Hát", "Váll", "Kar", "Comb", "Far", "Vádli"]
    var values: [Double] { [[2, 2, 2, 2, 2, 2, 2], [2, 2, 2, 2, 1, 1, 1], [4, 4, 3, 3, 4, 4, 3]][split] }
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(0..<7, id: \.self) { i in
                VStack(spacing: 4) {
                    Text("\(Int(values[i]))×").font(.caption2.weight(.bold)).foregroundStyle(VK.ink).contentTransition(.numericText(value: values[i]))
                    RoundedRectangle(cornerRadius: 6).fill(LinearGradient(colors: [VK.terheles2, VK.terheles], startPoint: .top, endPoint: .bottom))
                        .frame(height: values[i] * 20)
                    Text(names[i]).font(.caption2).foregroundStyle(VK.ink2)
                }
                .frame(maxWidth: .infinity)
                .animation(.spring(duration: 0.6, bounce: 0.35).delay(Double(i) * 0.04), value: split)
            }
        }
    }
}

/// A row of bars that light up to the intensity, a wave running through them.
struct RTIntensity: View {
    let level: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<24, id: \.self) { i in
                    let lit = level == 3 ? (i % 3 != 0) : Double(i) < Double(level + 1) * 8
                    Capsule().fill(lit ? VK.regen : VK.track)
                        .frame(height: 8 + (lit ? 14 * (0.5 + 0.5 * sin(t * 4 + Double(i) * 0.5)) : 0))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Boop "types" its recommendation.
struct RTTyping: View {
    let text: String
    @State private var n = 0
    var body: some View {
        RTCard(tint: VK.alvas) {
            HStack(alignment: .top, spacing: 10) {
                RTOrb(size: 22, sparks: n < text.count).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Boop ajánlása").font(.caption.weight(.semibold)).foregroundStyle(VK.alvas2)
                    Text(String(text.prefix(n))).font(.footnote).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("A ciklus a teljesítményt és a kitartást segíti — nem fogyaszt jobban, mint az egyenletes.").font(.caption).foregroundStyle(VK.ink2).opacity(n == text.count ? 1 : 0)
        }
        .task { try? await Task.sleep(for: .milliseconds(900)); for i in 1...text.count { try? await Task.sleep(for: .milliseconds(16)); n = i } }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The plan-building loader

struct RTBuilding: View {
    let next: () -> Void
    @State private var pct = 0.0
    let phases: [(String, String, String, Color)] = [("Kalóriacél és makrók", "4 féle nap, a tempódhoz", "ikon-trend", VK.terheles),
                                                    ("Edzésblokk", "Felső–alsó, 8 hét, 32 edzés", "ikon-load", VK.terheles2),
                                                    ("A heted", "edzés, sport, pihenő a helyén", "ikon-steps", VK.regen),
                                                    ("Heti menü", "28 étkezés a kedvenceidből", "ikon-facts", VKHue.kaja.strong),
                                                    ("Bevásárlólista", "polcok szerint rendezve", "ikon-gallery", VKHue.kaja.strong),
                                                    ("Alvás és emlékeztetők", "lefekvés, kiegészítők", "ikon-sleep-time", VK.alvas)]
    var body: some View {
        ZStack(alignment: .top) {
            VK.ground.ignoresSafeArea()
            RTLivingHero(tone: .regeneracio).frame(height: 900)
            VStack(spacing: 18) {
                Spacer().frame(height: 50)
                ZStack {
                    Circle().stroke(VK.track, lineWidth: 10).frame(width: 190)
                    Circle().trim(from: 0, to: pct).stroke(AngularGradient(colors: [VK.regen, VK.regen2, VK.terheles2, VK.regen], center: .center),
                                                           style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .frame(width: 190).rotationEffect(.degrees(-90)).shadow(color: VK.regen.opacity(0.7), radius: 10)
                    RTOrb(size: 70)
                }
                .frame(height: 220)
                Text("\(Int(pct * 100)) %").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(VK.ink).contentTransition(.numericText(value: pct))
                Text("Építem a Rutinod").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(phases.enumerated()), id: \.offset) { i, p in
                        let done = pct >= Double(i + 1) / Double(phases.count)
                        let active = !done && pct >= Double(i) / Double(phases.count)
                        HStack(spacing: 12) {
                            ZStack(alignment: .bottomTrailing) {
                                VKGlossIcon(symbol: "circle", hue: p.3, size: 13, art: p.2).frame(width: 32, height: 32).opacity(done || active ? 1 : 0.3)
                                    .scaleEffect(active ? 1.15 : 1)
                                if done { RTTick(size: 14).offset(x: 4, y: 4).transition(.scale) }
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(p.0).font(.subheadline.weight(.semibold)).foregroundStyle(done || active ? VK.ink : VK.ink3)
                                Text(p.1).font(.caption).foregroundStyle(VK.ink2).opacity(done || active ? 1 : 0)
                            }
                            Spacer()
                            if active { ProgressView().controlSize(.small).tint(VK.regen) }
                        }
                        .animation(.spring(duration: 0.4), value: done)
                    }
                }
                .padding(18).background { VKGlass() }.padding(.horizontal, 16)
                Spacer()
            }
        }
        .task {
            for i in 1...100 { try? await Task.sleep(for: .milliseconds(i % 17 == 0 ? 180 : 38)); withAnimation(.linear(duration: 0.05)) { pct = Double(i) / 100 } }
            try? await Task.sleep(for: .milliseconds(500)); next()
        }
        .sensoryFeedback(.success, trigger: pct >= 1)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The finale

struct RTKesz: View {
    var done: () -> Void = {}
    @Environment(RTModel.self) private var d
    @State private var burst = false
    @State private var show = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var start: Date { d.draft.startDate(today: d.clock(), calendar: .current) }
    var startText: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "EEEE, MMM d."
        return f.string(from: start)
    }
    var lines: [String] {
        var l = ["Kalóriacél beállítva"]
        if d.blockBuilt { l.append(d.draft.startToday ? "Edzésblokk kész, ma indul" : "Edzésblokk kész, a Rutinnal indul") }
        if !d.draft.allowedRecipeIds.isEmpty { l.append("Receptek kiválasztva a heti menühöz") }
        l.append("Alvásigény beállítva: \(d.sleepText)")
        if d.draft.supplements.contains(where: \.on) { l.append("Kiegészítők a napi listádon") }
        return l
    }
    var body: some View {
        ZStack(alignment: .top) {
            VK.ground.ignoresSafeArea()
            RTLivingHero(tone: .regeneracio).frame(height: 900)
            if !reduceMotion {
                ZStack {
                    ForEach(0..<36, id: \.self) { i in
                        let a = Double(i) / 36 * 2 * .pi
                        let r: CGFloat = burst ? CGFloat(140 + (i % 5) * 30) : 10
                        RoundedRectangle(cornerRadius: 2).fill([VK.regen, VK.terheles2, VK.alvas2, VK.protein, VK.carbs][i % 5])
                            .frame(width: 6, height: i % 2 == 0 ? 14 : 8)
                            .rotationEffect(.degrees(Double(i) * 37 + (burst ? 200 : 0)))
                            .offset(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r + (burst ? 60 : 0))
                            .opacity(burst ? 0 : 1)
                            .animation(.easeOut(duration: 1.6).delay(Double(i % 6) * 0.03), value: burst)
                    }
                }
                .offset(y: 180)
                .allowsHitTesting(false)
            }
            VStack(spacing: 18) {
                Spacer().frame(height: 70)
                RTOrb(size: 110).scaleEffect(show ? 1 : 0.4).animation(.spring(duration: 0.8, bounce: 0.55), value: show)
                Text("Kész a Rutinod").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).rtIn(2)
                Text(d.draft.seasonId != nil ? "A változás él: a mai naptól ezzel számolok."
                     : d.draft.startToday ? "Ma indulunk." : "\(startText.prefix(1).uppercased() + startText.dropFirst()) indulunk.\nAddig minden marad a régiben.").font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center).rtIn(3)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                        HStack(spacing: 10) { RTTick(size: 20); Text(l).foregroundStyle(VK.ink) }.rtIn(4 + i)
                    }
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }.padding(.horizontal, 16)
                Spacer()
                VKButton("Irány a Ma", action: done).padding(.horizontal, 16).padding(.bottom, 30).rtIn(11)
            }
        }
        .onAppear { show = true; burst = true }
        .sensoryFeedback(.success, trigger: show)
    }
}

// MARK: - Ma card

struct RTMaPreview: View {
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kedd, dec. 15.").font(.subheadline).foregroundStyle(VK.ink2)
                    Text("Jó reggelt").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 20)
                RTMaCard(state: 3).rtIn(0)
                Text("A kártya többi állapota").font(.headline).foregroundStyle(VK.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
                RTMaCard(state: 0).rtIn(1); RTMaCard(state: 1).rtIn(2); RTMaCard(state: 2).rtIn(3); RTMaCard(state: 4).rtIn(4)
            }.padding(.horizontal, 16).padding(.bottom, 60)
        }
        .background(VK.ground.ignoresSafeArea()).vkScheme()
    }
}

struct RTMaCard: View {
    let state: Int   // 0 none, 1 half-done, 2 planned, 3 active, 4 ended
    @State private var ring = 0.0
    var target: Double { [0, 5.0 / 20, 0, 2.0 / 8, 1][state] }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(VK.track, lineWidth: 6)
                    Circle().trim(from: 0, to: ring).stroke(VK.regen, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                        .shadow(color: VK.regen.opacity(0.6), radius: 4)
                    if state == 3 || state == 1 { Text(state == 3 ? "2" : "5").font(.headline.weight(.bold)).foregroundStyle(VK.ink) }
                    if state == 0 || state == 2 { RTOrb(size: 22, sparks: state == 0) }
                    if state == 4 { RTTick(size: 24) }
                }.frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(["Rutin", "Rutin · félbehagyva", "Rutin · 5 nap múlva", "Rutin · 2. hét / 8", "Rutin · véget ért"][state]).font(.caption.weight(.semibold)).foregroundStyle(VK.regen2)
                    Text(["Építsük fel a Rutinod", "Folytasd, ahol abbahagytad", "Hétfőn indul a Rutinod", "Lean bulk · edzésnap", "Jöhet a következő Rutin"][state]).font(.headline).foregroundStyle(VK.ink)
                    Text(["Kb. 10 perc, és mindent beállítok: kalóriát, edzést, menüt, alvást.", "5 / 20 lépés kész — a cél és az életmód megvan.",
                          "Lean bulk, 8 hét · Felső–alsó blokk · dec. 14.", "Ma alsótest-edzés 17:30-kor, enyhe szénhidrát-többlet.", "8 hét alatt +0,9 kg. Az előzőből kitöltöm az újat."][state])
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
            }
            if state == 3 {
                HStack(spacing: 8) {
                    chip("ikon-load", VK.terheles, "Alsó · 17:30"); chip("ikon-trend", VKHue.kaja.strong, "3 100 kcal"); chip("ikon-sleep-time", VK.alvas, "22:09")
                }
                RTFillLine(fraction: 0.62, color: VKHue.kaja.strong, delay: 0.6)
                Text("Ma eddig 1 920 / 3 100 kcal").font(.caption).foregroundStyle(VK.ink2)
            }
        }
        .padding(16).background { VKGlass() }.vkTint(VK.regen, strength: 0.16)
        .onAppear { withAnimation(.spring(duration: 1.1).delay(0.3)) { ring = target } }
    }
    func chip(_ art: String, _ hue: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            VKGlossIcon(symbol: "circle", hue: hue, size: 10, art: art).frame(width: 20, height: 20)
            Text(t).font(.caption.weight(.semibold)).foregroundStyle(VK.ink)
        }
        .padding(.horizontal, 10).padding(.vertical, 6).background(Capsule().fill(VK.track))
    }
}

// MARK: - Rutin page

struct RTRutinPage: View {
    @State private var ring = 0.0
    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 10) {
                    HStack { VKCloseButton(symbol: "chevron.left", label: "Vissza") {}; Spacer() }.padding(.top, 50)
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.18), lineWidth: 12)
                        Circle().trim(from: 0, to: ring).stroke(Color.white, style: StrokeStyle(lineWidth: 12, lineCap: .round)).rotationEffect(.degrees(-90))
                            .shadow(color: .white.opacity(0.6), radius: 8)
                        VStack(spacing: 0) { Text("2.").font(.system(size: 40, weight: .bold, design: .rounded)); Text("hét / 8").font(.subheadline) }.foregroundStyle(.white)
                    }.frame(width: 140, height: 140).rtIn(0)
                    Text("Lean bulk").font(.largeTitle.weight(.bold)).foregroundStyle(.white).rtIn(1)
                    Text("dec. 14. – febr. 7. · 81,4 → 82,4 kg").font(.subheadline).foregroundStyle(.white.opacity(0.85)).rtIn(2)
                    Text("Tempóban vagy: heti +0,11 kg").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 7).background(Capsule().fill(Color.white.opacity(0.2))).rtIn(3)
                }
                .padding(.horizontal, 16).padding(.bottom, 26).frame(maxWidth: .infinity)
                .background { RTLivingHero(tone: .regeneracio) }
                VStack(spacing: VK.gap) {
                    RTCard {
                        HStack {
                            Text("Súlyod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2); Spacer()
                            Text("81,6 kg").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                        }
                        RTCurveChart(weekKg: 0.12, weeks: 8, hue: VK.regen).frame(height: 90)
                    }.rtIn(4)
                    VKSectionTitle("Ez a heted").rtIn(5)
                    RTCard {
                        HStack(spacing: 6) {
                            ForEach(0..<7, id: \.self) { i in
                                VStack(spacing: 6) {
                                    Text(["H", "K", "Sze", "Cs", "P", "Szo", "V"][i]).font(.caption.weight(.semibold)).foregroundStyle(i == 1 ? VK.ink : VK.ink2)
                                    ZStack {
                                        Circle().fill([VK.terheles, VK.regen, VK.terheles, VK.regen, VK.terheles, VK.terheles, VK.alvas][i].opacity(i < 1 ? 0.45 : 1))
                                            .frame(width: 26, height: 26)
                                        if i < 1 { RTTick(color: .white, size: 16, filled: false) }
                                        if i == 1 { Circle().strokeBorder(Color.white, lineWidth: 2).frame(width: 34, height: 34) }
                                    }
                                    Text(["3 100", "3 240", "3 100", "3 240", "3 100", "3 100", "2 700"][i]).font(.system(size: 9).monospacedDigit()).foregroundStyle(VK.ink2)
                                }.frame(maxWidth: .infinity).rtIn(6 + i)
                            }
                        }
                    }
                    VKSectionTitle("A Rutinod")
                    tile("ikon-load", VK.terheles, "Edzésblokk", "Felső–alsó · 2. hét · 4 nap + 2 röplabda", 0.25)
                    tile("ikon-facts", VKHue.kaja.strong, "Étel", "4 étkezés · enyhe ciklus · heti menü kész", 0.8)
                    tile("ikon-supplements", VKHue.kaja.strong, "Étrend és kiegészítők", "laktózérzékeny · 3 kiegészítő", 0.6)
                    tile("ikon-sleep-time", VK.alvas, "Alvás", "8 ó 06 · 22:09 – 6:30 · 5 / 7 éjjel elég", 0.71)
                    VKButton("Rutin módosítása") {}
                    VKButton("Rutin lezárása", primary: false) {}
                }.padding(.horizontal, 16)
            }.padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).ignoresSafeArea(edges: .top).vkScheme()
        .onAppear { withAnimation(.spring(duration: 1.2).delay(0.3)) { ring = 2.0 / 8 } }
    }
    func tile(_ art: String, _ hue: Color, _ t: String, _ l: String, _ f: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 16, art: art).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline).foregroundStyle(VK.ink); Text(l).font(.footnote).foregroundStyle(VK.ink2) }
                Spacer(); Image(systemName: "chevron.right").font(.caption).foregroundStyle(VK.ink3)
            }
            RTFillLine(fraction: f, color: hue, delay: 0.5)
        }
        .padding(16).background { VKGlass() }.vkTint(hue, strength: 0.12)
    }
}
